import Foundation

/** Which opening plays: the full one, or the calm shorter one. See `OpeningChoice`. */
enum OpeningVersion: Equatable { case long, short }

/**
 * Which version of the opening plays (OpeningChoice.kt). The long one on the very first launch, when asked for again in
 * Settings, and on the first start of a Sunday or a great or major feast of the reader's own Church; once per day, so
 * opening the app again that day gives the short one. Every other start: the short one.
 */
enum OpeningChoice {
    /** A Sunday, or a feast of rank great or major in the Church's own calendar (fasts and seasons do not count). */
    static func isHolyDay(_ tradition: Tradition?, _ date: CivilDate) -> Bool {
        if date.isoWeekday == 7 { return true }
        guard let tradition else { return false }
        return LiturgicalCalendar.feasts(tradition, date).contains { $0.rank == .great || $0.rank == .major }
    }

    /** `lastLongDay` is the Julian day the long version last played (nil: never). */
    static func version(firstOrReplay: Bool, tradition: Tradition?, date: CivilDate, lastLongDay: Int?) -> OpeningVersion {
        if firstOrReplay { return .long }
        return isHolyDay(tradition, date) && lastLongDay != date.julianDay ? .long : .short
    }
}

/**
 * The timing of the AGAPE opening (AgapeOpening.kt): the parchment of the launch screen stays, the gold
 * border and the Church's cross come up on it, its name and the logo with AGAPE follow, and it all fades to Home once
 * Home is ready (at most `maxWaitMs` later), or at once on a tap. Pure, so it is unit-tested. Times in ms.
 */
enum EmblemTimeline {
    static let maxWaitMs = 1200.0
    static let skipMs = 220.0

    static func playMs(_ version: OpeningVersion, still: Bool) -> Double {
        switch (version, still) {
        case (.long, true): 800
        case (.short, true): 500
        case (.long, false): 3000
        case (.short, false): 2200
        }
    }

    static func leaveMs(_ version: OpeningVersion, still: Bool) -> Double {
        if still { return 280 }
        return version == .long ? 600 : 550
    }

    /** Whether the fade to Home may begin: the animation has played, and Home is ready or has been waited for. */
    static func mayLeave(_ version: OpeningVersion, _ ms: Double, homeReady: Bool, still: Bool) -> Bool {
        let played = playMs(version, still: still)
        return ms >= played && (homeReady || ms >= played + maxWaitMs)
    }

    /** How far the picture has been drawn, 0 to 1; with Reduce Motion it is finished from the start. */
    static func progress(_ version: OpeningVersion, _ ms: Double, still: Bool) -> Double {
        still ? 1 : min(max(ms / playMs(version, still: false), 0), 1)
    }

    static func overlayAlpha(_ ms: Double, leaveAt: Double?, leaveMs: Double) -> Double {
        guard let leaveAt else { return 1 }
        return 1 - smoothstep(0, 1, (ms - leaveAt) / leaveMs)
    }

    /** How far the logo has come up, and how far AGAPE has slid out from behind it, at `progress`. */
    static func logo(_ progress: Double) -> Double { smoothstep(0.16, 0.42, progress) }
    static func word(_ progress: Double) -> Double { smoothstep(0.28, 0.72, progress) }

    /** "Tap to skip", only in the long version. */
    static func hint(_ version: OpeningVersion, _ ms: Double, leaving: Bool, still: Bool) -> Double {
        guard version == .long, !still, !leaving else { return 0 }
        let played = playMs(.long, still: false)
        return smoothstep(700, 1100, ms) * (1 - smoothstep(played - 500, played, ms))
    }

    static func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(max((x - e0) / (e1 - e0), 0), 1)
        return t * t * (3 - 2 * t)
    }
}
