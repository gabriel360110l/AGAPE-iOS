#!/usr/bin/env python3
"""Copies the shared content from AGAPE-Android3 into this app, unchanged.

    python3 tools/sync_content.py ../AGAPE-Android3

- app/src/main/assets/*            -> Content/  (bible.db, JSON content, icons, backgrounds, legal texts)
- app/src/main/res/font/*.ttf      -> AGAPE/Fonts/
- res/drawable-nodpi/card_*.webp   -> Content/cards/ (the Journey's card pictures)
- res/values{,-nl}/strings*.xml    -> Content/strings/{en,nl}.json  (Android format specifiers become iOS ones)

The JSON and the database are never edited here: the Android repository stays the single source of truth.
"""
import json
import re
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def convert(text: str) -> str:
    # A value wrapped in plain double quotes keeps its spaces on Android (" and "); the quotes themselves are not text.
    if len(text) >= 2 and text.startswith('"') and text.endswith('"') and not text.endswith('\\"'):
        text = text[1:-1]
    # Android escapes and positional specifiers -> Foundation's String(format:).
    text = text.replace("\\'", "'").replace('\\"', '"').replace("\\n", "\n").replace("\\@", "@").replace("\\?", "?")
    text = re.sub(r"%(\d+)\$s", r"%\1$@", text)
    text = re.sub(r"%s", "%@", text)
    return text


def strings(res: Path, folder: str) -> dict:
    out = {}
    for f in sorted((res / folder).glob("strings*.xml")):
        for el in ET.parse(f).getroot():
            name = el.get("name")
            if el.tag == "string":
                out[name] = convert("".join(el.itertext()))
            elif el.tag == "plurals":
                for item in el:
                    out[f"{name}#{item.get('quantity')}"] = convert("".join(item.itertext()))
            elif el.tag == "string-array":
                out[name] = [convert("".join(i.itertext())) for i in el]
    return out


def main():
    android = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT.parent / "AGAPE-Android3").resolve()
    main_dir = android / "app/src/main"
    assets = main_dir / "assets"
    if not assets.is_dir():
        sys.exit(f"Not an AGAPE Android checkout: {android}")

    content = ROOT / "Content"
    for sub in ["bible", "content", "icons", "backgrounds", "legal"]:
        if not (assets / sub).is_dir():
            # google-studio-bijbel2.0 builds bible.db at Gradle time; keep the copy already here.
            print(f"{sub}/: not in this checkout, kept as it is")
            continue
        shutil.rmtree(content / sub, ignore_errors=True)
        shutil.copytree(assets / sub, content / sub)

    # Notification sounds (the church bell) go in the bundle root, where UNNotificationSound looks for them.
    sounds = ROOT / "AGAPE/Sounds"
    for wav in (main_dir / "res/raw").glob("*.wav"):
        sounds.mkdir(parents=True, exist_ok=True)
        shutil.copy2(wav, sounds / wav.name)

    # The painted card pictures of the Bible Journey (the 14 figure cards and the collection's card_x_*).
    cards = content / "cards"
    cards.mkdir(exist_ok=True)
    for webp in (main_dir / "res/drawable-nodpi").glob("card_*.webp"):
        shutil.copy2(webp, cards / webp.name)

    fonts = ROOT / "AGAPE/Fonts"
    fonts.mkdir(parents=True, exist_ok=True)
    for ttf in (main_dir / "res/font").glob("*.ttf"):
        shutil.copy2(ttf, fonts / ttf.name)

    (content / "strings").mkdir(exist_ok=True)
    for lang, folder in [("en", "values"), ("nl", "values-nl")]:
        data = strings(main_dir / "res", folder)
        (content / "strings" / f"{lang}.json").write_text(json.dumps(data, ensure_ascii=False, indent=1, sort_keys=True) + "\n")
        print(f"strings/{lang}.json: {len(data)} strings")
    print("Content synced from", android)


if __name__ == "__main__":
    main()
