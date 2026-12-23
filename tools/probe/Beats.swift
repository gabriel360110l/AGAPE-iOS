// TEMPORARY: shows how long the main thread is silent while the app starts, and what it waits for then.
import Foundation
import UIKit

enum Beats {
    static let born: Double = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        sysctl(&mib, 4, &info, &size, nil, 0)
        let t = info.kp_proc.p_un.__p_starttime
        return Double(t.tv_sec) + Double(t.tv_usec) / 1_000_000
    }()
    static let frames = UnsafeMutablePointer<UnsafeMutableRawPointer?>.allocate(capacity: 96)
    static var lastMain = 0

    static func now() -> Int { Int((Date().timeIntervalSince1970 - born) * 1000) }

    static func mark(_ what: String) {
        FileHandle.standardError.write(Data("BEAT \(what) \(now())\n".utf8))
    }

    static func onMain() {
        lastMain = now()
        mark("mainqueue")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { onMain() }
    }

    /** Called on the main thread. The main thread writes down where it is itself, as its answer to a signal. */
    static func start() {
        mark("INIT")
        lastMain = now()
        let main = pthread_self()
        frames[0] = nil
        signal(SIGUSR2) { _ in backtrace_symbols_fd(Beats.frames, backtrace(Beats.frames, 96), 2) }
        DispatchQueue.main.async { onMain() }
        Thread.detachNewThread {
            var told = 0
            while true {
                mark("thread")
                Thread.sleep(forTimeInterval: 0.25)
                guard now() - lastMain > 1500, told < 4 else { continue }
                told += 1
                mark("STUCK")
                pthread_kill(main, SIGUSR2)
                Thread.sleep(forTimeInterval: 1)
                mark("TOLD")
                Thread.sleep(forTimeInterval: 1.5)
            }
        }
        let names: [(Notification.Name, String)] = [
            (UIApplication.didFinishLaunchingNotification, "LAUNCHED"), (UIApplication.didBecomeActiveNotification, "ACTIVE"),
            (UIApplication.willResignActiveNotification, "RESIGN"), (UIApplication.didEnterBackgroundNotification, "BACKGROUND"),
        ]
        for (name, word) in names {
            _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in mark(word) }
        }
    }
}
