"""TEMPORARY: sums up the beats one start of an app has printed: how many, the last one, and the longest silence."""
import re
import sys

seen, words = {}, []
for line in open(sys.argv[2], errors="replace"):
    m = re.search(r"BEAT (\S+) (\d+)", line)
    if not m:
        continue
    kind, ms = m.group(1), int(m.group(2))
    if kind[0].isupper():
        words.append(f"{kind.lower()} {ms}")
    else:
        seen.setdefault(kind, []).append(ms)
print(f"{sys.argv[1]}: {', '.join(words)}")
for kind, at in seen.items():
    gap, where = max(((b - a, a) for a, b in zip(at, at[1:])), default=(0, 0))
    print(f"    {kind:15} {len(at):3} beats, last {at[-1]:6}, longest silence {gap:5} from {where}")
