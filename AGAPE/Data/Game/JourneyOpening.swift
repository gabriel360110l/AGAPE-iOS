import Foundation

/**
 * The short opening of the Bible Journey (JourneyOpening.kt): every time the game is opened, clouds part over a warm
 * sky before the play page shows. It lasts no more than `durationMs`, and a tap ends it at once. With Reduce Motion
 * there are no moving clouds: the page only fades in, in `fadeMs`.
 */
enum JourneyOpening {
    /** The whole opening, from closed clouds to the play page. */
    static let durationMs = 1_800

    /** The quiet fade that takes its place when Reduce Motion is on. */
    static let fadeMs = 300

    /** How long the opening lasts: the clouds, or only the fade when `reducedMotion`. */
    static func durationMs(reducedMotion: Bool) -> Int { reducedMotion ? fadeMs : durationMs }

    /** How far the clouds have parted at `ms` into the opening, 0 (closed) to 1 (gone). */
    static func parted(_ ms: Int) -> Double { ease(Double(ms) / Double(durationMs), 0.12, 0.88) }

    /** How far the plain fade has gone at `ms`, 0 (covered) to 1 (gone). */
    static func faded(_ ms: Int) -> Double { min(max(Double(ms) / Double(fadeMs), 0), 1) }

    /** True once the opening has run its course at `ms`. */
    static func finished(_ ms: Int, reducedMotion: Bool = false) -> Bool { ms >= durationMs(reducedMotion: reducedMotion) }

    private static func ease(_ x: Double, _ a: Double, _ b: Double) -> Double {
        let k = min(max((x - a) / (b - a), 0), 1)
        return k * k * (3 - 2 * k)
    }
}
