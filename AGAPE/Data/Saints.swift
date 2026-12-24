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

/**
 * Which bundled icons suit which Church. A few saints come with a Western painting rather than an icon (Botticelli's
 * Augustine, Fra Angelico's Dominic…); those are kept for the Catholic calendar only, so an Orthodox day never shows
 * one. Two files are not pictures of their saint at all and are never used.
 */
enum IconChoice {
    static let western: Set<String> = [
        "thomas_aquinas", "francis_assisi", "dominic", "clare", "augustine", "jerome", "scholastica", "agnes", "cecilia", "lucy",
        "anthony_padua", "bernard", "catherine_siena", "teresa_avila", "ignatius_loyola", "francis_xavier", "martha", "monica",
        "irenaeus", "clement_rome", "barbara", "matthias", "martin_tours",
    ]
    static let broken: Set<String> = ["leo_great", "patrick"]

    static func allowed(_ key: String, _ tradition: Tradition) -> Bool {
        !broken.contains(key) && (tradition == .catholic || !western.contains(key))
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
            let own = c.icon.flatMap { icons[$0.key] }.flatMap { IconChoice.allowed($0.key, tradition) ? $0 : nil }
            let icon = own ?? fallbackIcon(c, tradition)
            return DayCommemoration(entry: c, icon: icon?.entry, ownIcon: own != nil && c.icon?.match == "name")
        }
        let readings = (data.datedReadings?[id]?[date.description] ?? []) + entries.flatMap { $0.readings ?? [] }
        return SaintDayView(tradition: tradition, gregorian: date, julian: julian, coptic: coptic, commemorations: commemorations, readings: readings)
    }

    /** A fitting general icon by what the commemoration is (a martyr, a hierarch, a monk, …), so every day has one. */
    private func fallbackIcon(_ c: Commemoration, _ tradition: Tradition) -> UnifiedIcon? {
        let t = c.name.en.lowercased()
        let seed = max(c.date.month * 31 + c.date.day + (c.order ?? 0), 0)
        func has(_ words: String...) -> Bool { words.contains { t.contains($0) } }
        func pick(_ keys: String...) -> UnifiedIcon? {
            let available = keys.filter { IconChoice.allowed($0, tradition) }.compactMap { icons[$0] }
            return available.isEmpty ? nil : available[seed % available.count]
        }
        if has("theotokos", "mother of god", "virgin mary", "our lady") { return pick("theotokos", "annunciation", "dormition") }
        if has("cross", "crucifix") { return pick("cross") }
        if has("christ", "lord", "savior", "transfiguration") { return pick("pantocrator", "transfiguration") }
        if has("archangel", "angel") { return pick("archangels", "gabriel") }
        if has("apostle", "evangelist", "disciple") {
            return pick("apostles", "peter_paul", "andrew", "james", "john_theologian", "luke", "mark", "matthew")
        }
        if has("prophet") { return pick("elijah", "moses", "isaiah", "jeremiah", "daniel", "david", "samuel") }
        if has("abba ", "monk", "hermit", "ascetic", "desert", "anchorite") {
            return pick("anthony", "macarius", "pachomius", "poemen", "sisoes", "sabbas", "euthymius", "paul_thebes", "onuphrius")
        }
        if has("capistrano", "francis", "friar") { return pick("francis_assisi", "anthony_padua", "dominic", "bernard") }
        if has("virgin", "nun", "abbess", "widow", "mother", "st. mary") {
            return pick("catherine", "barbara", "paraskevi", "marina", "euphemia", "thecla", "agatha", "agnes", "cecilia", "lucy",
                        "clare", "teresa_avila", "monica")
        }
        if has("patriarch", "pope", "bishop", "archbishop", "hierarch") {
            return pick("chrysostom", "basil", "gregory_theologian", "athanasius", "cyril", "nicholas", "spyridon", "ambrose",
                        "augustine", "leo_great", "gregory_dialogos", "clement_rome", "irenaeus")
        }
        if has("priest", "presbyter", "deacon", "abbot", "doctor", "confessor") {
            return pick("ephrem", "john_damascus", "maximus", "jerome", "thomas_aquinas", "benedict", "bernard", "stephen", "lawrence",
                        "sergius_radonezh", "seraphim")
        }
        if has("martyr", "passion") {
            return pick("george", "demetrius", "theodore", "menas", "mercurius", "panteleimon", "stephen", "lawrence", "sebastian",
                        "ignatius", "polycarp", "justin", "forty_martyrs")
        }
        return pick("all_saints", "pantocrator", "theotokos")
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
    /** Days are worked out once and kept: Home, the calendar and the widgets ask for the same days again and again. */
    private let lock = NSRecursiveLock()
    private var loadedCalendar: SaintCalendar?
    private var days: [String: SaintDayView] = [:]
    private var saintsOfDay: [String: SaintOfDay?] = [:]

    init(content: ContentRepository) { self.content = content }

    private var calendar: SaintCalendar {
        lock.lock(); defer { lock.unlock() }
        if let loadedCalendar { return loadedCalendar }
        let made = SaintCalendar(content.saintsUnified)
        loadedCalendar = made
        return made
    }

    /** The icon of All Saints, shown where a day has no icon of its own, so the frame is never empty. */
    var generalIcon: IconEntry? { content.icons.first { $0.key == "all_saints" } }

    func day(_ tradition: Tradition, _ date: CivilDate) -> SaintDayView {
        lock.lock(); defer { lock.unlock() }
        let key = "\(tradition.rawValue)|\(date)"
        if let hit = days[key] { return hit }
        let made = calendar.day(tradition, date)
        if days.count > 400 { days.removeAll() }
        days[key] = made
        return made
    }

    func forDate(_ tradition: Tradition, _ language: AppLanguage, _ date: CivilDate) -> SaintOfDay? {
        lock.lock(); defer { lock.unlock() }
        let key = "\(tradition.rawValue)|\(language.tag)|\(date)"
        if let hit = saintsOfDay[key] { return hit }
        let made = makeForDate(tradition, language, date)
        if saintsOfDay.count > 400 { saintsOfDay.removeAll() }
        saintsOfDay[key] = made
        return made
    }

    private func makeForDate(_ tradition: Tradition, _ language: AppLanguage, _ date: CivilDate) -> SaintOfDay? {
        let greatFeast = LiturgicalCalendar.feasts(tradition, date).first { $0.rank == .great }
        let day = day(tradition, date)
        let names = day.commemorations.map { $0.entry.name[language] }
        let summary = day.commemorations.first?.entry.life?.text[language] ?? ""
        if let greatFeast {
            let icon = content.iconFor([greatFeast.name.en], tradition) ?? day.icon
                ?? content.icons.first { $0.key == "pantocrator" || $0.key == "all_saints" }
            // The Coptic and Roman summaries describe the day's saint, not a moveable feast that takes its place.
            let feastSummary = tradition == .easternOrthodox ? summary : ""
            return SaintOfDay(name: greatFeast.name[language], others: names, summary: feastSummary, icon: icon, isFeast: true)
        }
        guard let first = names.first else { return nil }
        let icon = day.icon ?? content.iconFor(day.commemorations.map { $0.entry.name.en }, tradition) ?? generalIcon
        return SaintOfDay(name: first, others: Array(names.dropFirst()), summary: summary, icon: icon, isFeast: false)
    }
}
