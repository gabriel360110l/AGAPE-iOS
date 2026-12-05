import Foundation

/**
 * The short opening of the Bible Journey: clouds part over the landscape where the reader stands. It plays at most
 * once a day, lasts no more than `durationMs`, and a tap ends it at once. With Reduce Motion on it is not played at
 * all: the reader goes straight to the play page. (JourneyOpening.kt)
 */
enum JourneyOpening {
    /** The whole opening, from closed clouds to the play page. */
    static let durationMs = 1_800

    /** Whether the opening plays today: not yet seen today (or never) and motion is on. */
    static func due(_ lastShownDay: Int?, _ today: Int, reducedMotion: Bool) -> Bool {
        !reducedMotion && lastShownDay != today
    }

    /** How far the clouds have parted at `ms` into the opening, 0 (closed) to 1 (gone). */
    static func parted(_ ms: Int) -> Double { ease(Double(ms) / Double(durationMs), 0.12, 0.88) }

    /** True once the opening has run its course at `ms`. */
    static func finished(_ ms: Int) -> Bool { ms >= durationMs }

    private static func ease(_ x: Double, _ a: Double, _ b: Double) -> Double {
        let k = min(max((x - a) / (b - a), 0), 1)
        return k * k * (3 - 2 * k)
    }
}
