import Foundation

/**
 * The timing of the AGAPE opening (AgapeOpening.kt), which plays on the very first launch and when asked for again in
 * Settings: on the parchment the gold border and the Church's cross come up, its name and the logo with AGAPE follow,
 * and it all fades into the app, or at once on a tap. Pure, so it is unit-tested. Times in ms.
 */
enum EmblemTimeline {
    static let skipMs = 220.0

    static func playMs(still: Bool) -> Double { still ? 800 : 2200 }
    static func leaveMs(still: Bool) -> Double { still ? 280 : 400 }

    /** How far the picture has been drawn, 0 to 1; with Reduce Motion it is finished from the start. */
    static func progress(_ ms: Double, still: Bool) -> Double {
        still ? 1 : min(max(ms / playMs(still: false), 0), 1)
    }

    static func overlayAlpha(_ ms: Double, leaveAt: Double?, leaveMs: Double) -> Double {
        guard let leaveAt else { return 1 }
        return 1 - smoothstep(0, 1, (ms - leaveAt) / leaveMs)
    }

    /** How far the logo has come up, and how far AGAPE has slid out from behind it, at `progress`. */
    static func logo(_ progress: Double) -> Double { smoothstep(0.16, 0.42, progress) }
    static func word(_ progress: Double) -> Double { smoothstep(0.28, 0.72, progress) }

    /** "Tap to skip". */
    static func hint(_ ms: Double, leaving: Bool, still: Bool) -> Double {
        guard !still, !leaving else { return 0 }
        let played = playMs(still: false)
        return smoothstep(500, 800, ms) * (1 - smoothstep(played - 400, played, ms))
    }

    static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(max((x - e0) / (e1 - e0), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
