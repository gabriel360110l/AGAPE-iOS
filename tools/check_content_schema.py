#!/usr/bin/env python3
"""Checks that the bundled JSON in Content/ still decodes into the Swift models, without Xcode.

    python3 tools/check_content_schema.py

It reads the `struct`s and `String` enums in AGAPE/**/*.swift, then walks each content file the app loads and reports
every missing required field, wrong type or unknown enum value. Run it after tools/sync_content.py: a new field in
the Android JSON is fine, but a renamed field, a new enum case or a moved file would make a Swift decode fail.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
CONTENT = ROOT / "Content"

# Types with a hand-written, lenient init(from:) or a primitive meaning.
LENIENT = {"L10n": "l10n", "L10nLines": "lines"}
PRIMITIVE = {"String": str, "Int": int, "Double": (int, float), "Bool": bool}

# Which file decodes into which type (ContentRepository.swift).
FILES = {
    "content/books.json": "[Book]",
    "content/prayers_eo.json": "PrayerBook",
    "content/prayers_oo.json": "PrayerBook",
    "content/prayers_ca.json": "PrayerBook",
    "content/short_hours/oo_short.json": "ShortHoursFile",
    "content/prayers_extra.json": "[Prayer]",
    "content/plans.json": "[PlanDefinition]",
    "content/quizzes/index.json": "QuizFile",
    "content/councils.json": "[Council]",
    "content/council_texts.json": "[String: CouncilTexts]",
    "content/church.json": "ChurchFile",
    "content/verse_of_day.json": "VerseOfDayFile",
    "content/icons.json": "[IconEntry]",
    "content/saints_unified.json": "UnifiedSaints",
    "backgrounds/backgrounds.json": "[BackgroundEntry]",
    "content/saints.json": "SaintsFile",
    "content/struggles.json": "[Struggle]",
    "content/tradition_filters.json": "TraditionFilters",
}
GLOBS = {"content/commentary/*.json": "BookCommentary", "content/quizzes/[A-Z0-9]*.json": "[String: [QuizQuestion]]"}


def parse_swift():
    structs, enums = {}, {}
    for f in (ROOT / "AGAPE").rglob("*.swift"):
        src = f.read_text()
        for m in re.finditer(r"\n([ \t]*)(?:struct|final class) (\w+)[^{\n]*\{", src):
            indent, name = m.group(1), m.group(2)
            body_start = m.end()
            end = re.compile(r"\n" + indent + r"\}").search(src, body_start)
            body = src[body_start:end.start() if end else len(src)]
            if "Codable" not in m.group(0) and "Decodable" not in m.group(0):
                continue
            fields, keys = {}, {}
            for line in body.split("\n"):
                # Only direct members (one indent deeper than the struct).
                fm = re.match(r"^" + indent + r"    (?:let|var) (\w+): ([^=/{]+?)\s*(?:=.*)?$", line)
                if fm and "{" not in line:
                    fields[fm.group(1)] = fm.group(2).strip()
            ck = re.search(r"enum CodingKeys[^{]*\{(.*?)\n\s*\}", body, re.S)
            if ck:
                for case in re.finditer(r"case ([^\n]+)", ck.group(1)):
                    for part in case.group(1).split(","):
                        part = part.strip()
                        km = re.match(r'(\w+)\s*=\s*"([^"]+)"', part)
                        if km:
                            keys[km.group(1)] = km.group(2)
            for nm in re.finditer(r"enum (\w+): String, Codable[^{]*\{([^}]*)\}", body):
                vals = set()
                for part in re.sub(r"\bcase\b", ",", nm.group(2)).split(","):
                    vm = re.match(r'\s*(\w+)(?:\s*=\s*"([^"]+)")?', part)
                    if vm and vm.group(1):
                        vals.add(vm.group(2) or vm.group(1))
                enums[f"{name}.{nm.group(1)}"] = vals
            fields = {k: (f"{name}.{v}" if v.rstrip("?") in {n.split(".")[-1] for n in enums if n.startswith(name + ".")} else v)
                      for k, v in fields.items()}
            structs[name] = (fields, keys)
        for m in re.finditer(r"\nenum (\w+): String, Codable[^{]*\{(.*?)(?:\n\}|\}\n)", src, re.S):
            values = set()
            for case in re.finditer(r"\bcase ([^\n{]+)", m.group(2).split("var ")[0].split("func ")[0]):
                for part in case.group(1).split(","):
                    part = part.strip().rstrip("}").strip()
                    vm = re.match(r'(\w+)(?:\s*=\s*"([^"]+)")?', part)
                    if vm and not part.startswith("."):
                        values.add(vm.group(2) or vm.group(1))
            enums[m.group(1)] = values
    return structs, enums


def check(value, type_, path, structs, enums, errors):
    type_ = type_.strip()
    if type_.endswith("?"):
        if value is None:
            return
        type_ = type_[:-1]
    if value is None:
        errors.append(f"{path}: null for {type_}")
        return
    dm = re.fullmatch(r"\[(\w+):\s*(.+)\]", type_)
    if dm:
        if not isinstance(value, dict):
            errors.append(f"{path}: expected object for {type_}")
            return
        for k, v in value.items():
            check(v, dm.group(2), f"{path}.{k}", structs, enums, errors)
        return
    am = re.fullmatch(r"\[(.+)\]", type_)
    if am:
        if not isinstance(value, list):
            errors.append(f"{path}: expected array for {type_}")
            return
        for i, v in enumerate(value):
            check(v, am.group(1), f"{path}[{i}]", structs, enums, errors)
        return
    if type_ in PRIMITIVE:
        ok = isinstance(value, PRIMITIVE[type_]) and not (type_ != "Bool" and isinstance(value, bool))
        if not ok:
            errors.append(f"{path}: {value!r:.40} is not {type_}")
        return
    if type_ in LENIENT:
        if not isinstance(value, dict):
            errors.append(f"{path}: expected {type_} object")
        return
    if type_ in enums:
        if value not in enums[type_]:
            errors.append(f"{path}: unknown {type_} value {value!r}")
        return
    if type_ in structs:
        if not isinstance(value, dict):
            errors.append(f"{path}: expected {type_} object")
            return
        fields, keys = structs[type_]
        for name, ftype in fields.items():
            key = keys.get(name, name)
            if key not in value:
                if not ftype.endswith("?") and "=" not in ftype:
                    errors.append(f"{path}: missing required '{key}' ({type_})")
                continue
            check(value[key], ftype, f"{path}.{key}", structs, enums, errors)
        return
    errors.append(f"{path}: unknown Swift type {type_}")


def main():
    structs, enums = parse_swift()
    # Nested enums named Kind exist more than once; check them against the union.
    files = dict(FILES)
    for pattern, t in GLOBS.items():
        for f in sorted(CONTENT.glob(pattern)):
            files[str(f.relative_to(CONTENT))] = t
    failed = 0
    for rel, t in files.items():
        f = CONTENT / rel
        if not f.exists():
            print(f"MISSING  {rel}")
            failed += 1
            continue
        errors = []
        check(json.loads(f.read_text()), t, rel, structs, enums, errors)
        if errors:
            failed += 1
            print(f"FAIL     {rel} ({len(errors)} problems)")
            for e in errors[:8]:
                print("         ", e)
    print(f"{len(files) - failed} of {len(files)} files decode")

    # Every text key the Swift code asks for must exist in the shared table or in the iOS-only one.
    known = set()
    for name in ["en", "ios_en"]:
        f = CONTENT / "strings" / f"{name}.json"
        if f.exists():
            known |= {k.split("#")[0] for k in json.loads(f.read_text())}
    missing = set()
    for f in (ROOT / "AGAPE").rglob("*.swift"):
        for m in re.finditer(r'(?:\bt|\bL)\(\s*"([a-z][a-z0-9]*_[a-z0-9_]+)"', f.read_text()):
            if m.group(1) not in known:
                missing.add(f"{m.group(1)} ({f.name})")
    # Some reach it by way of a list or a variable: in the screens, whatever looks like a key is one, except in a
    # comment, as the name under which something is kept, and as a word of the lectionary (`case "first_reading"`).
    for f in (ROOT / "AGAPE" / "UI").rglob("*.swift"):
        for line in f.read_text().splitlines():
            if re.search(r'^\s*(\*|//|/\*|case ")|forKey: "|Key = "|\b(read|write)\(', line):
                continue
            for key in re.findall(r'"([a-z][a-z0-9]*(?:_[a-z0-9]+)+)"', line):
                if key not in known:
                    missing.add(f"{key} ({f.name})")
    for k in sorted(missing):
        print("NO TEXT ", k)
    if missing:
        failed += 1
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
