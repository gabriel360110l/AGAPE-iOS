// TEMPORARY: shows which clocks go on ticking after the app has started.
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

    static func mark(_ what: String) {
        let ms = Int((Date().timeIntervalSince1970 - born) * 1000)
        FileHandle.standardError.write(Data("BEAT \(what) \(ms)\n".utf8))
    }

    static func onMain() {
        mark("mainqueue")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { onMain() }
    }

    static func onGlobal() {
        mark("globalqueue")
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.25) { onGlobal() }
    }

    static func onWall() {
        mark("wallqueue")
        DispatchQueue.global().asyncAfter(wallDeadline: .now() + 0.25) { onWall() }
    }

    static func start() {
        mark("INIT")
        Thread.detachNewThread { while true { mark("thread"); Thread.sleep(forTimeInterval: 0.25) } }
        DispatchQueue.main.async { onMain() }
        onGlobal()
        onWall()
        Task { @MainActor in while true { mark("maintask"); try? await Task.sleep(for: .milliseconds(250)) } }
        Task.detached { while true { mark("pooltask"); try? await Task.sleep(for: .milliseconds(250)) } }
        Task.detached { while true { mark("suspendingtask"); try? await Task.sleep(for: .milliseconds(250), clock: SuspendingClock()) } }
        Task.detached { while true { mark("nanotask"); try? await Task.sleep(nanoseconds: 250_000_000) } }
        let names: [(Notification.Name, String)] = [
            (UIApplication.didFinishLaunchingNotification, "LAUNCHED"), (UIApplication.didBecomeActiveNotification, "ACTIVE"),
            (UIApplication.willResignActiveNotification, "RESIGN"), (UIApplication.didEnterBackgroundNotification, "BACKGROUND"),
            (UIApplication.willEnterForegroundNotification, "FOREGROUND"),
        ]
        for (name, word) in names {
            _ = NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in mark(word) }
        }
    }
}
