import Darwin
import Foundation

/**
 * The last time reading the game trusts: `trusted` is the game's own clock (milliseconds since 1970, the timeline
 * `GameState.heartsSince` lives on), taken when the wall clock read `wall`, the time since boot read `elapsed` and the
 * phone was in boot session `boot`. `maxWall` is the latest wall-clock time ever seen. (TrustedClock.kt)
 */
struct ClockMark: Codable, Equatable {
    let trusted: Int64
    let wall: Int64
    let elapsed: Int64
    /** The boot session's id, or nil when the phone does not say; a reboot is then seen from `elapsed` going back. */
    let boot: String?
    let maxWall: Int64
}

/** The raw readings, from the phone or from a test. */
protocol ClockSource {
    func wall() -> Int64
    /** Milliseconds since boot, counting sleep, that setting the clock cannot change. */
    func elapsed() -> Int64
    func boot() -> String?
}

struct DeviceClock: ClockSource {
    func wall() -> Int64 { Int64((Date().timeIntervalSince1970 * 1000).rounded()) }

    // CLOCK_MONOTONIC_RAW on Darwin counts from boot and keeps counting while the phone sleeps (unlike
    // ProcessInfo.systemUptime), and moving the clock in Settings does not touch it.
    func elapsed() -> Int64 { Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1_000_000) }

    /**
     * kern.bootsessionuuid: a new id after every boot that, unlike kern.boottime, does not move when the clock is set.
     * Read once: it cannot change while the app runs.
     */
    private static let bootSession: String? = {
        var size = 0
        guard sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0) == 0, size > 1 else { return nil }
        var bytes = [CChar](repeating: 0, count: size)
        guard sysctlbyname("kern.bootsessionuuid", &bytes, &size, nil, 0) == 0 else { return nil }
        let id = String(cString: bytes)
        return id.isEmpty ? nil : id
    }()

    func boot() -> String? { Self.bootSession }
}

/**
 * Time that moving the phone's clock cannot fake, for the hearts. Within one boot the time since boot cannot be
 * changed by the user, so the game moves on by the smaller of the wall-clock and the since-boot step: a clock set
 * forward gives nothing extra. A clock set back is not punished either: the since-boot step still counts. After a
 * reboot the since-boot clock starts again at zero, so the wall clock is all there is; it only counts from the latest
 * wall-clock time ever seen, and one step is capped at the time it takes to fill all hearts (`Hearts.max` ×
 * `Hearts.regenMs`). So a clock set forward by a day and then a reboot gives at most one full set of hearts.
 *
 * Android caps that step at a single heart when the phone's clock is not set from the network (Settings AUTO_TIME);
 * iOS has no API that says so, so here the full-set cap always applies. The cap makes the game's clock fall behind
 * the wall clock after a long gap (a phone that was off for days); that only matters for hearts, full by then anyway.
 */
enum TrustedClock {
    static let dayMs: Int64 = 24 * 60 * 60 * 1000

    static func advance(_ mark: ClockMark?, wall: Int64, elapsed: Int64, boot: String?) -> ClockMark {
        guard let mark else { return ClockMark(trusted: wall, wall: wall, elapsed: elapsed, boot: boot, maxWall: wall) }
        let sameBoot = elapsed >= mark.elapsed && (boot == nil || mark.boot == nil || boot == mark.boot)
        let step: Int64
        if sameBoot {
            let byElapsed = elapsed - mark.elapsed
            let byWall = wall - mark.wall
            step = byWall < 0 ? byElapsed : min(byWall, byElapsed)
        } else {
            let cap = Int64(Hearts.max) * Hearts.regenMs
            step = min(max(wall - max(mark.wall, mark.maxWall), 0), cap)
        }
        return ClockMark(trusted: mark.trusted + max(step, 0), wall: wall, elapsed: elapsed, boot: boot,
                         maxWall: max(mark.maxWall, wall))
    }

    static func read(_ mark: ClockMark?, _ source: ClockSource) -> ClockMark {
        advance(mark, wall: source.wall(), elapsed: source.elapsed(), boot: source.boot())
    }

    /**
     * The shop's day: whole days of trusted time in UTC, not in the phone's time zone, so flying to another zone (or
     * changing the zone by hand) cannot start a new day of purchases. It turns over at 00:00 UTC (1 or 2 a.m. in the
     * Netherlands).
     */
    static func day(_ trusted: Int64) -> Int {
        Int(trusted >= 0 ? trusted / dayMs : (trusted - dayMs + 1) / dayMs)
    }
}
