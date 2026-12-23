"""TEMPORARY: sums up what one start of the app has printed: its steps, the longest silence, and where it waited."""
import re
import sys

seen, words, stacks, stack = {}, [], [], None
for line in open(sys.argv[2], errors="replace"):
    m = re.search(r"BEAT (\S+) (\d+)", line)
    if m:
        kind, ms = m.group(1), int(m.group(2))
        if kind == "STUCK":
            stack = [ms]
            stacks.append(stack)
        elif kind == "TOLD":
            stack = None
        elif kind[0].isupper():
            words.append(f"{kind.lower()} {ms}")
        else:
            seen.setdefault(kind, []).append(ms)
    elif stack is not None and re.match(r"\s*\d+\s+\S+\s+0x", line):
        stack.append(re.sub(r"0x[0-9a-f]{12,}\s*", "", line.rstrip())[:230])
print(f"{sys.argv[1]}: {', '.join(words)}")
for kind, at in seen.items():
    gap, where = max(((b - a, a) for a, b in zip(at, at[1:])), default=(0, 0))
    print(f"    {kind:10} {len(at):3} beats, last {at[-1]:6}, longest silence {gap:5} from {where}")
for n, (ms, *lines) in enumerate(stacks):
    print(f"    the main thread waits at {ms}:")
    for at in lines if n == 0 or lines != stacks[n - 1][1:] else ["the same place"]:
        print("       ", at)
