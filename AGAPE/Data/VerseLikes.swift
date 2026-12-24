import Foundation
import Observation

/**
 * The verses of the day the reader marked with a heart (VerseLikes.kt). Kept on the phone only, by the verse's
 * reference ("JHN 17:21"), so a verse that comes round again is still marked; no account is needed.
 */
@Observable
final class VerseLikes {
    private static let key = "verse_likes"
    @ObservationIgnored private let defaults: UserDefaults

    private(set) var liked: Set<String>

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        liked = Set(defaults.stringArray(forKey: Self.key) ?? [])
    }

    func contains(_ ref: String) -> Bool { liked.contains(ref) }

    func toggle(_ ref: String) {
        liked = VerseDays.toggle(liked, ref)
        defaults.set(liked.sorted(), forKey: Self.key)
    }
}

/** Pure rules for the verse of the day screens (VerseDays in VerseLikes.kt), unit tested. */
enum VerseDays {
    /** How far back "All days" goes. */
    static let archiveDays = 365

    static func toggle(_ liked: Set<String>, _ ref: String) -> Set<String> {
        liked.contains(ref) ? liked.subtracting([ref]) : liked.union([ref])
    }

    /** Today and the days before it, newest first. */
    static func pastDays(_ today: CivilDate, count: Int = archiveDays) -> [CivilDate] {
        (0..<max(count, 0)).map { today.plusDays(-$0) }
    }

    /** A day from a route ("2026-12-21"); today when it is missing, unreadable or in the future (no peeking ahead). */
    static func parse(_ text: String?, today: CivilDate) -> CivilDate {
        guard let text else { return today }
        let parts = text.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return today }
        let d = CivilDate(parts[0], parts[1], parts[2])
        return d > today ? today : d
    }

    /** The verse in quotes, as on Home: “...”. */
    static func quoted(_ text: String) -> String {
        "“\(text.trimmingCharacters(in: CharacterSet(charactersIn: " “”\"\n")))”"
    }

    /** The text that goes with a shared verse: the verse and its reference. */
    static func shareText(_ quoted: String, _ label: String) -> String { "\(quoted)\n— \(label)" }
}
