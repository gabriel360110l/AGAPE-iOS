"""TEMPORARY: `patch` adds time marks to the start of the app, `sample <file>` sums up what `sample` saw of the main thread."""
import re
import sys

TIMING = '''

import Darwin

enum Timing {
    static let born: Double = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        sysctl(&mib, 4, &info, &size, nil, 0)
        let t = info.kp_proc.p_un.__p_starttime
        return Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000
    }()

    static func mark(_ what: String) {
        let ms = Int((Date().timeIntervalSince1970 - born) * 1000)
        FileHandle.standardError.write(Data("TIMING \\(what) \\(ms)\\n".utf8))
    }

    /** Says when the main thread did not answer for a while. */
    static func watch() {
        mark("init")
        Thread.detachNewThread {
            while true {
                let sent = Date()
                let answered = DispatchSemaphore(value: 0)
                DispatchQueue.main.async { answered.signal() }
                answered.wait()
                let took = Int(Date().timeIntervalSince(sent) * 1000)
                if took > 250 { mark("busy \\(took) until") }
                Thread.sleep(forTimeInterval: 0.02)
            }
        }
    }
}
'''


def swap(text, old, new):
    assert text.count(old) == 1, (text.count(old), old)
    return text.replace(old, new)


def patch():
    path = "AGAPE/App/RootView.swift"
    s = open(path).read()
    s = swap(s, "    private func reveal() async {\n", "    private func reveal() async {\n        Timing.mark(\"task\")\n")
    s = swap(s, "        revealed = true\n", "        revealed = true\n        Timing.mark(\"revealed ready=\\(firstScreenReady)\")\n")
    s = swap(s, "        splash = false\n", "        splash = false\n        Timing.mark(\"gone\")\n")
    s = swap(s, "        await model.content.readTheRest()\n", "        await model.content.readTheRest()\n        Timing.mark(\"rest read\")\n")
    open(path, "w").write(s + TIMING)
    path = "AGAPE/App/AgapeApp.swift"
    s = open(path).read()
    s = swap(s, "        Fonts.registerRestInBackground()\n", "        Timing.watch()\n        Fonts.registerRestInBackground()\n")
    open(path, "w").write(s)


def sample(path):
    text = open(path, errors="replace").read()
    graph = text.split("Call graph:", 1)[-1].split("Total number in stack", 1)[0].splitlines()
    stack, inside, whole, own, inclusive = [], False, 0, {}, {}
    for line in graph:
        m = re.match(r"^([ +!:|]*)(\d+) (.*)$", line)
        if not m:
            continue
        depth, count, name = len(m.group(1)), int(m.group(2)), m.group(3)
        if re.match(r"Thread_", name):
            inside = "main-thread" in name or "Main Thread" in name
            stack = []
            if inside:
                whole = count
            continue
        if not inside:
            continue
        name = re.sub(r"\s+\+ [\d,.]+.*$", "", name)
        name = re.sub(r"\s+\[0x.*$", "", name)
        while stack and stack[-1][0] >= depth:
            stack.pop()
        if name not in [n for _, n in stack]:
            inclusive[name] = inclusive.get(name, 0) + count
        stack.append((depth, name))
    print(f"samples of the main thread: {whole}")
    ours = [(c, n) for n, c in inclusive.items() if "(in AGAPE" in n]
    others = [(c, n) for n, c in inclusive.items() if "(in AGAPE" not in n]
    for title, rows, most in (("ours", ours, 70), ("system", others, 110)):
        print(f"-- {title}")
        for c, n in sorted(rows, reverse=True)[:most]:
            print(f"{c:6} {n[:190]}")
    print("-- top of stack")
    print("\n".join(text.split("Sort by top of stack", 1)[-1].splitlines()[:45]))


{"patch": patch, "sample": lambda: sample(sys.argv[2])}[sys.argv[1]]()
