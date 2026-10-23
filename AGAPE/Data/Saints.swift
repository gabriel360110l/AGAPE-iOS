import Foundation

/** One commemoration of a resolved day, with its icon looked up. `ownIcon` is false for a general (fallback) icon. */
struct DayCommemoration: Hashable {
    let entry: Commemoration
    let icon: IconEntry?
    let ownIcon: Bool
}

/** A civil date in one tradition: the date in all three calendars, the commemorations in order, and the readings. */
struct SaintDayView {
    let tradition: Tradition
    let gregorian: CivilDate
    /** The same day in the Julian calendar (old style). */
    let julian: CivilDate
    let coptic: CopticDate
    let commemorations: [DayCommemoration]
    let readings: [SaintReading]

    /** The principal commemoration's own icon, else the first own icon of the day, else a general one. */
    var icon: IconEntry? {
        commemorations.first(where: { $0.ownIcon })?.icon ?? commemorations.lazy.compactMap(\.icon).first
    }
}

/** Looks up the commemorations of a civil date, the same way the Android SaintCalendar does. */
final class SaintCalendar {
    private let data: UnifiedSaints
    private let icons: [String: UnifiedIcon]
    private let byDay: [String: [Commemoration]]

    init(_ data: UnifiedSaints) {
        self.data = data
        icons = Dictionary(data.icons.map { ($0.key, $0) }, uniquingKeysWith: { a, _ in a })
        byDay = Dictionary(grouping: data.commemorations) { Self.key($0.tradition, $0.date.calendar, $0.date.month, $0.date.day) }
    }

    /** `oldCalendar` reads the Eastern Orthodox menologion on the Julian calendar instead of the new calendar. */
    func day(_ tradition: Tradition, _ date: CivilDate, oldCalendar: Bool = false) -> SaintDayView {
        let id = Self.id(tradition)
        let julian = LiturgicalCalendar.julian(date)
        let coptic = LiturgicalCalendar.coptic(date)
        let k: String = switch tradition {
        case .orientalOrthodox: Self.key(id, "coptic", coptic.month, coptic.day)
        case .easternOrthodox: oldCalendar ? Self.key(id, "church", julian.month, julian.day) : Self.key(id, "church", date.month, date.day)
        case .catholic: Self.key(id, "gregorian", date.month, date.day)
        }
        var entries = byDay[k] ?? []
        if tradition == .catholic {
            entries.sort { ($0.rank?.level ?? 9, $0.order ?? 0) < ($1.rank?.level ?? 9, $1.order ?? 0) }
        } else {
            entries.sort { ($0.order ?? 0) < ($1.order ?? 0) }
        }
        let commemorations = entries.map { c in
            let icon = c.icon.flatMap { icons[$0.key] }
            return DayCommemoration(entry: c, icon: icon?.entry, ownIcon: icon != nil && c.icon?.match == "name")
        }
        let readings = (data.datedReadings?[id]?[date.description] ?? []) + entries.flatMap { $0.readings ?? [] }
        return SaintDayView(tradition: tradition, gregorian: date, julian: julian, coptic: coptic, commemorations: commemorations, readings: readings)
    }

    private static func key(_ tradition: String, _ calendar: String, _ month: Int, _ day: Int) -> String {
        "\(tradition)/\(calendar)/\(month)/\(day)"
    }

    /** The tradition ids of the schema; the Coptic Church stands for the Oriental Orthodox in the app. */
    static func id(_ tradition: Tradition) -> String {
        switch tradition {
        case .easternOrthodox: "eastern_orthodox"
        case .orientalOrthodox: "coptic_orthodox"
        case .catholic: "catholic"
        }
    }
}

/** The saint or feast of a day, with an icon when one is bundled. */
struct SaintOfDay: Hashable {
    let name: String
    let others: [String]
    let summary: String
    let icon: IconEntry?
    /** A great feast of the Lord or the Mother of God rather than a saint. */
    let isFeast: Bool
}

/**
 * Picks the commemoration of a day from the bundled uniform saints dataset, so it works offline in all three
 * traditions. A great feast from the liturgical calendar (Pascha, Pentecost, …) takes the place of the saint on its day.
 */
final class SaintsRepository {
    private let content: ContentRepository
    private lazy var calendar = SaintCalendar(content.saintsUnified)

    init(content: ContentRepository) { self.content = content }

    func day(_ tradition: Tradition, _ date: CivilDate) -> SaintDayView { calendar.day(tradition, date) }

    func forDate(_ tradition: Tradition, _ language: AppLanguage, _ date: CivilDate) -> SaintOfDay? {
        let greatFeast = LiturgicalCalendar.feasts(tradition, date).first { $0.rank == .great }
        let day = day(tradition, date)
        let names = day.commemorations.map { $0.entry.name[language] }
        let summary = day.commemorations.first?.entry.life?.text[language] ?? ""
        if let greatFeast {
            let icon = content.iconFor([greatFeast.name.en])
            // The Coptic and Roman summaries describe the day's saint, not a moveable feast that takes its place.
            let feastSummary = tradition == .easternOrthodox ? summary : ""
            return SaintOfDay(name: greatFeast.name[language], others: names, summary: feastSummary, icon: icon, isFeast: true)
        }
        guard let first = names.first else { return nil }
        return SaintOfDay(name: first, others: Array(names.dropFirst()), summary: summary, icon: day.icon, isFeast: false)
    }
}
