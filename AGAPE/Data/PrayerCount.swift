import Foundation

/** What a tap does once every prayer of a counter is said (PrayerCount.kt). */
enum AtEnd {
    /** Round again from the first: the prayer rope, prayed through many times. */
    case wrap
    /** Back to nothing, to pray it once more: the Lord have mercy of the Agpeya. */
    case restart
    /** Stay at the end: the Rosary, which ends with its last prayer. */
    case stop
}

/**
 * One count of prayers, shared by the prayer rope, the Rosary and the counters of the Agpeya: `done` of `total`
 * said, and how many `rounds` were completed. A round counts once its last prayer is said; going back from there
 * takes the round off again, so `back()` always undoes `next(_:)`.
 */
struct PrayerCount: Hashable {
    let total: Int
    var done = 0
    var rounds = 0

    init(_ total: Int, _ done: Int = 0, _ rounds: Int = 0) {
        precondition(total > 0 && (0...total).contains(done) && rounds >= 0, "not a count: \(total)|\(done)|\(rounds)")
        self.total = total; self.done = done; self.rounds = rounds
    }

    var complete: Bool { done == total }

    func next(_ atEnd: AtEnd) -> PrayerCount {
        if done < total { return PrayerCount(total, done + 1, done + 1 == total ? rounds + 1 : rounds) }
        switch atEnd {
        case .wrap: return PrayerCount(total, 1, rounds)
        case .restart: return PrayerCount(total, 0, rounds)
        case .stop: return self
        }
    }

    func back() -> PrayerCount {
        if complete { return PrayerCount(total, total - 1, max(rounds - 1, 0)) }
        if done > 0 { return PrayerCount(total, done - 1, rounds) }
        // At the start of a new round: back over the wrap, to the end of the round before.
        if rounds > 0 { return PrayerCount(total, total, rounds) }
        return self
    }

    /** Straight to `to` prayers said, as when a bead of the Rosary is tapped. Leaving the end takes its round off. */
    func jump(_ to: Int) -> PrayerCount {
        let target = min(max(to, 0), total)
        let r = rounds - (complete ? 1 : 0) + (target == total ? 1 : 0)
        return PrayerCount(total, target, max(r, 0))
    }

    func encode() -> String { "\(total)|\(done)|\(rounds)" }

    /** A count saved by `encode()`, or nil when it is missing or not a valid count. */
    static func decode(_ text: String?) -> PrayerCount? {
        guard let parts = text?.split(separator: "|", omittingEmptySubsequences: false).map({ Int($0) }), parts.count == 3,
              let total = parts[0], let done = parts[1], let rounds = parts[2],
              total > 0, (0...total).contains(done), rounds >= 0 else { return nil }
        return PrayerCount(total, done, rounds)
    }
}

/** The feel of one tap: nothing, a light tick, or the marker pulse at a marker knot, a decade or the end. */
enum Buzz { case none, tick, mark }

/**
 * Which buzz a tap gives. Nothing when vibration is off; a marker pulse where `marker` is true; a tick otherwise. In
 * quiet mode the marker pulse can be switched off (`quietMarkers`); then a marker ticks like any tap.
 */
func buzzFor(marker: Bool, vibration: Bool, quiet: Bool, quietMarkers: Bool) -> Buzz {
    if !vibration { return .none }
    if marker && (!quiet || quietMarkers) { return .mark }
    return .tick
}

/**
 * The wait on each bead: a tap counts only `minSeconds` after the last step, so no prayer is rushed. With 0 every
 * tap counts.
 */
struct PaceGate {
    let minSeconds: TimeInterval
    private var since: Date?

    init(minSeconds: TimeInterval) { self.minSeconds = minSeconds }

    /** Starts the wait anew: after every step, and when the counter is shown. */
    mutating func restart(_ now: Date = Date()) { since = now }

    func open(_ now: Date = Date()) -> Bool {
        guard minSeconds > 0, let since else { return true }
        return now.timeIntervalSince(since) >= minSeconds
    }
}

/**
 * A prayer rope for the Jesus Prayer, in 33, 50 or 100 knots (PrayerRope.kt). Its home is the Byzantine chotki
 * (komboskini); the screen is open to every tradition, with the cross and the explanation of the user's own.
 */
enum PrayerRope {
    static let sizes = [33, 50, 100]
    static let prayer = L10n(en: "Lord Jesus Christ, Son of God, have mercy on me, a sinner.",
                             nl: "Heer Jezus Christus, Zoon van God, ontferm U over mij, zondaar.")

    /** The marker choices offered: none, or a marker every 10, 25 or 33 knots. */
    static let markerChoices = [0, 10, 25, 33]

    /**
     * What is said on a marker knot instead of the Jesus Prayer: on the Byzantine chotki the Mother of God is asked to
     * pray for us. Other traditions keep the Jesus Prayer on every knot.
     */
    static func markerPrayer(_ tradition: Tradition) -> L10n? {
        tradition == .easternOrthodox ? L10n(en: "Most Holy Theotokos, save us.", nl: "Allerheiligste Moeder Gods, red ons.") : nil
    }

    /** Whether knot `knot` (1-based) carries a marker when there is one every `every` knots (0: none). */
    static func isMarker(_ knot: Int, every: Int) -> Bool { every > 0 && knot > 0 && knot % every == 0 }
}
