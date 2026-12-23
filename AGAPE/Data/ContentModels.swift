import Foundation

// The shapes of the bundled JSON in Content/content, the same files the Android app reads (ContentModels.kt).
// Only the files the iOS screens use so far are modelled; the rest follow with their screens.

struct Book: Codable, Identifiable, Hashable {
    let id: String
    let order: Int
    let testament: Testament
    let deuterocanonical: Bool
    let traditions: [Tradition]
    let name: L10n
    let intro: L10n?
    /** Chapter count per language code ("en" = WEB, "nl" = Statenvertaling); 0 when the translation lacks the book. */
    var chapters: [String: Int]
    /**
     * A Church whose canon stops earlier in this book, by tradition id: the Psalms have 151 chapters for the Eastern
     * and Oriental Orthodox (Psalm 151 is read as the last psalm) and 150 for Catholics.
     */
    var chaptersByTradition: [String: Int]? = nil

    func chapterCount(_ language: AppLanguage) -> Int { chapters[language.tag] ?? 0 }

    /** The chapters `tradition` reads of this book in the translation of `language`. */
    func chapterCount(_ language: AppLanguage, _ tradition: Tradition) -> Int {
        let all = chapterCount(language)
        guard let last = chaptersByTradition?[tradition.rawValue] else { return all }
        return min(last, all)
    }

    /** This book as `tradition`'s canon holds it: the chapter counts end where that Church's canon ends. */
    func forTradition(_ tradition: Tradition) -> Book {
        guard let last = chaptersByTradition?[tradition.rawValue] else { return self }
        var copy = self
        copy.chapters = chapters.mapValues { min($0, last) }
        return copy
    }
}

/** Hand-written commentary on one chapter, in both languages (`content/commentary/<BOOK>.json`). */
struct ChapterCommentary: Codable, Hashable {
    let chapter: Int
    let title: L10n
    let summary: L10n
    /** Why the chapter matters: its place in the book and in the faith of the Church. */
    let meaning: L10n?
    /** How the Fathers read the chapter, in our own words. */
    let fathers: L10n?
    let themes: L10nLines?
    /** One-sentence and longer retellings of the chapter; both optional. */
    let shortSummary: L10n?
    let longSummary: L10n?
    /** Patterns, hidden names, typology and links with the rest of Scripture; optional. */
    let patterns: L10n?
    /** How the chapter is used in the liturgy, per tradition, so each reader sees only their own. */
    let liturgy: TraditionL10n?
}

/** One text per tradition (keys eo, oo, ca), each in both app languages. */
struct TraditionL10n: Codable, Hashable {
    let eo: L10n?
    let oo: L10n?
    let ca: L10n?

    subscript(_ tradition: Tradition) -> L10n? {
        switch tradition {
        case .easternOrthodox: eo
        case .orientalOrthodox: oo
        case .catholic: ca
        }
    }
}

struct BookCommentary: Codable {
    let book: String
    let chapters: [ChapterCommentary]
}

/** A bundled icon (public domain or CC0, from Wikimedia Commons) and the names it belongs to. */
struct IconEntry: Codable, Hashable {
    let key: String
    let file: String
    let match: [String]
    let title: String
    let artist: String?
    let licence: String
    let source: String
    /** A general icon (Christ, the Mother of God), used only when no name of the day has an icon of its own. */
    let fallback: Bool?
}

struct VerseOfDayFile: Codable {
    let common: [String]
    let easternOrthodox: [String]
    let orientalOrthodox: [String]
    let catholic: [String]

    enum CodingKeys: String, CodingKey {
        case common
        case easternOrthodox = "EASTERN_ORTHODOX"
        case orientalOrthodox = "ORIENTAL_ORTHODOX"
        case catholic = "CATHOLIC"
    }
}

/** A Home background: a painted interior or a public-domain / CC0 photograph, with its credit. */
struct BackgroundEntry: Codable, Hashable {
    let file: String
    let title: String
    let artist: String?
    let licence: String
    let source: String?
    /**
     * Shown on Home and offered for verse pictures. False for pictures kept only as plan covers: the painted ones and
     * the busy mosaics and prints, on which the verse of the day did not read well (Backgrounds.kt).
     */
    var home: Bool? = nil
}

// MARK: - The uniform saints dataset (schema agape-saints/1, see tools/schema in the Android repository)

struct UnifiedSaints: Codable {
    let icons: [UnifiedIcon]
    let commemorations: [Commemoration]
    /** Readings that follow the lectionary rather than a saint: tradition id → civil date (YYYY-MM-DD) → readings. */
    let datedReadings: [String: [String: [SaintReading]]]?

    enum CodingKeys: String, CodingKey {
        case icons, commemorations
        case datedReadings = "dated_readings"
    }
}

struct UnifiedIcon: Codable {
    let key: String
    let asset: String
    let page: String
    let title: String
    let artist: String?
    let licence: String
    let fallback: Bool?

    var entry: IconEntry {
        IconEntry(key: key, file: asset, match: [], title: title, artist: artist, licence: licence, source: page, fallback: fallback)
    }
}

/** A fixed date in the tradition's own calendar: `church` (menologion), `gregorian` or `coptic` (month 13 is Nasie). */
struct DateRule: Codable, Hashable {
    let calendar: String
    let month: Int
    let day: Int
}

/** 1 great feast / solemnity, 2 feast, 3 memorial / saint, 4 optional memorial, 5 commemoration. */
struct SaintRank: Codable, Hashable {
    let code: String
    let level: Int
}

struct SaintLife: Codable, Hashable {
    let text: L10n
    let scope: String?
    let url: String?
}

struct IconLink: Codable, Hashable {
    let key: String
    let match: String
}

/** A reading: `display` as the source writes it, `ref` in the app's `BOOK C:V-V` notation when it could be read. */
struct SaintReading: Codable, Hashable {
    let role: String
    let display: String
    let ref: String?
    let service: String?
}

struct Commemoration: Codable, Hashable {
    let id: String
    let tradition: String
    /** `feast`, `event` or `saint`. */
    let kind: String?
    let date: DateRule
    let order: Int?
    let rank: SaintRank?
    let name: L10n
    let life: SaintLife?
    let icon: IconLink?
    let readings: [SaintReading]?
}

// MARK: - Prayer books (prayers_eo.json, prayers_oo.json, prayers_ca.json) and prayers_extra.json

struct PrayerBook: Codable {
    let tradition: Tradition
    let book: L10n
    let intro: L10n
    let hours: [PrayerHour]
    /** Services and prayers that are not tied to an hour (canons, communion prayers, the Rosary…). */
    let extras: [PrayerHour]?
}

struct PrayerHour: Codable, Identifiable, Hashable {
    let id: String
    let name: L10n
    let subtitle: L10n?
    /** Local time "HH:mm" at which this hour is traditionally prayed; empty for services. */
    let time: String
    let theme: L10n?
    let sections: [PrayerSection]

    /** Minutes since midnight, or nil for a service without a set time. */
    var minutes: Int? {
        let parts = time.split(separator: ":").compactMap { Int($0) }
        return parts.count == 2 ? parts[0] * 60 + parts[1] : nil
    }
}

struct PrayerSection: Codable, Hashable {
    enum Kind: String, Codable { case text, scripture, prayer, rubric, heading, counter }

    let kind: Kind
    let title: L10n?
    let body: L10nLines?
    /** For scripture: a passage such as "PSA 51" or "LUK 2:29-32", used when `body` has no text in the language. */
    let ref: String?
    /** For prayer: id of a prayer in prayers_extra.json. */
    let prayerId: String?
    /** For counter: how many times the phrase is prayed (Lord have mercy ×41, ×12, ×40). */
    let count: Int?
    /** ISO day of week (1 = Monday) on which this section is prayed; nil for every day. */
    let weekday: Int?
}

/**
 * Which sections of a full hour are kept in its short version (ShortHours.kt), from content/short_hours. Only the
 * places of the sections are listed, so no prayer text is copied and the short rule can be adjusted in one file.
 */
struct ShortHourRule: Codable, Hashable {
    let sections: [Int]
    /** The count of a counter kept in the short hour (12 instead of 41 times Lord, have mercy). */
    let counterCount: Int?

    /** The sections kept, in their own order, with the counters shortened. */
    func apply(_ full: [PrayerSection]) -> [PrayerSection] {
        sections.compactMap { i in
            guard full.indices.contains(i) else { return nil }
            let s = full[i]
            guard s.kind == .counter, let counterCount else { return s }
            return PrayerSection(kind: s.kind, title: s.title.map { Self.title($0, from: s.count, to: counterCount) },
                                 body: s.body, ref: s.ref, prayerId: s.prayerId, count: counterCount, weekday: s.weekday)
        }
    }

    /** "Κύριε ἐλέησον (41 times)" names the number too, so the title follows the shortened count. */
    private static func title(_ title: L10n, from: Int?, to: Int) -> L10n {
        guard let from else { return title }
        return L10n(en: title.en.replacingOccurrences(of: "(\(from) ", with: "(\(to) "),
                    nl: title.nl.replacingOccurrences(of: "(\(from) ", with: "(\(to) "))
    }
}

struct ShortHoursFile: Codable {
    /** By hour id. */
    let hours: [String: ShortHourRule]
}

struct Prayer: Codable, Identifiable, Hashable {
    let id: String
    let traditions: [Tradition]
    let title: L10n
    let subtitle: L10n?
    let body: L10nLines
    let listed: Bool?
}

/** The hour of prayer now and the next one, as on Android (PrayerClock in Plans.kt). */
enum PrayerClock {
    /** The hour whose time has most recently begun; before the first hour of the day, the last hour of the night. */
    static func current(_ hours: [PrayerHour], minutes now: Int) -> PrayerHour? {
        let sorted = hours.filter { $0.minutes != nil }.sorted { $0.minutes! < $1.minutes! }
        return sorted.last { $0.minutes! <= now } ?? sorted.last
    }

    static func next(_ hours: [PrayerHour], minutes now: Int) -> PrayerHour? {
        let sorted = hours.filter { $0.minutes != nil }.sorted { $0.minutes! < $1.minutes! }
        return sorted.first { $0.minutes! > now } ?? sorted.first
    }

    static func minutesNow(_ date: Date = Date()) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }
}

// MARK: - Reading plans (plans.json), quizzes (quizzes.json) and councils (councils.json)

/**
 * Kinds of plan, in the order the catalogue shows them. TIMELESS plans fit any time; SEASONAL ones a period of the
 * church year. OT_NT is shown as "Thematic": Old Testament texts read beside the New Testament ones that fulfil them.
 */
enum PlanCategory: String, Codable, CaseIterable {
    case BEGINNER, TIMELESS, SEASONAL, OT_NT, FULL, COUNCILS

    var nameKey: String {
        switch self {
        case .BEGINNER: "plans_beginner"
        case .TIMELESS: "plans_timeless"
        case .SEASONAL: "plans_seasonal"
        case .OT_NT: "plans_ot_nt"
        case .FULL: "plans_full"
        case .COUNCILS: "plans_councils"
        }
    }
}

struct PlanDefinition: Codable, Identifiable, Hashable {
    let id: String
    let category: PlanCategory
    /** A locked plan only opens the next day after the previous day's quiz is passed. */
    let locked: Bool
    let title: L10n
    let description: L10n
    let generator: PlanGenerator
    /** How much the plan asks for a day, in a few words ("1 chapter a day"). Optional, as on Android. */
    var dailyPace: L10n? = nil
    /** The periods of the church year the plan belongs to, as `Season` raw values ("great_lent", "ordinary" ...). */
    var seasons: [String]? = nil
}

struct PlanGenerator: Codable, Hashable {
    enum Kind: String, Codable { case BOOKS, TESTAMENT, CANON, ORDERED, FIXED, COUNCILS, SEQUENCE, PAIRED }

    let type: Kind
    let books: [String]?
    let testament: Testament?
    let days: Int?
    let fixedDays: [FixedDay]?
    /**
     * SEQUENCE: the reading order as books ("JOB") and chapter ranges ("1SA 1-17", "PSA 51"), so the Psalms, the wisdom
     * books and the prophets can stand beside the history they belong to. Every chapter of the canon is read once.
     */
    var sequence: [String]? = nil
    /** PAIRED: Old and New Testament side by side, a pairing at a time. */
    var pairs: [PlanPair]? = nil
}

/**
 * One pairing of a parallel plan: `first` (books or chapter ranges of the Old Testament) is read alongside `second`
 * (of the New) over the same days. `note` says in one line why the two belong together.
 */
struct PlanPair: Codable, Hashable {
    let first: [String]
    let second: [String]
    var note: L10n? = nil
}

struct FixedDay: Codable, Hashable {
    let title: L10n
    let readings: [String]
}

struct QuizQuestion: Codable, Hashable {
    let q: L10n
    let options: [L10n]
    let answer: Int
    let explanation: L10n?
}

struct QuizFile: Codable {
    let passMark: Double
    let quizzes: [String: [QuizQuestion]]
}

/** The parts of a council the plans and quizzes use; the Church section adds the rest with its screens. */
struct Council: Codable, Identifiable, Hashable {
    let id: String
    let number: Int
    let year: String
    let recognizedBy: [Tradition]
    let name: L10n
    let convokedBy: L10n?
    let place: L10n?
    let participants: String?
    let keyFigures: [String]?
    /** `keyFigures` in Dutch, in the same order; the English names are the ones that find a Father's page. */
    let keyFiguresNl: [String]?
    /** The question the council had to answer, in one line; also its subtitle in the list and in search. */
    let heresy: L10n?
    /** What the council answered to `heresy`, and why that matters to a reader today: both on the "In short" card. */
    let answer: L10n?
    let whyItMatters: L10n?
    /** Who met, when and where, in one or two sentences: the start of the "In short" card. */
    let summary: L10n
    let background: L10nLines?
    let events: L10nLines?
    let decisions: [L10n]?
    /** Short summaries of the most important canons. */
    let canons: [L10n]?
    let outcome: L10nLines?
    /** A note per tradition, keyed by its raw value (EASTERN_ORTHODOX, …). */
    let traditionNotes: [String: L10n]?
    let passages: [String]
    let quiz: [QuizQuestion]?
    /** Catholic councils after the Great Schism, marked as such in the timeline. */
    let afterSchism: Bool?
    /** Local councils and synods: received by one or more Churches, but not ecumenical. */
    let local: Bool?

    func note(_ tradition: Tradition) -> L10n? { traditionNotes?[tradition.rawValue] }
}

/** Full texts of a council (NPNF II/14 and others), keyed by council id in council_texts.json. */
struct CouncilTexts: Codable, Hashable {
    var documents: [CouncilDocument]? = nil
    var canons: [CanonText]? = nil
    var source: String? = nil
    /** The documents are AGAPE's own provisional renderings of key passages, not an official translation. */
    var provisional: Bool? = nil
    /** The English is a public-domain translation, named in `source`; the Dutch is AGAPE's own rendering of it. */
    var publicDomainEnglish: Bool? = nil
}

struct CouncilDocument: Codable, Hashable {
    let title: String
    let paragraphs: [String]
    let titleNl: String?
    let paragraphsNl: [String]?

    var hasDutch: Bool { !(paragraphsNl ?? []).isEmpty }
    func title(_ language: AppLanguage) -> String { language == .dutch && hasDutch ? (titleNl ?? title) : title }
    func paragraphs(_ language: AppLanguage) -> [String] { language == .dutch && hasDutch ? (paragraphsNl ?? paragraphs) : paragraphs }
}

struct CanonText: Codable, Hashable {
    let number: Int
    let text: String
    let textNl: String?

    func text(_ language: AppLanguage) -> String {
        if language == .dutch, let nl = textNl, !nl.isEmpty { return nl }
        return text
    }
}

/** church.json: articles on the tradition and its history, the Fathers, and the heads of the churches. */
struct ChurchFile: Codable {
    let articles: [ChurchArticle]
    let fathers: [ChurchFather]
    let leaders: [ChurchLeader]?
}

/** GUIDE: the articles under the Calendar (how to pray, fasting, the church year…), ordered by `calendar`. */
enum ChurchSection: String, Codable { case HISTORY, TRADITION, GUIDE }

struct ChurchArticle: Codable, Identifiable, Hashable {
    let id: String
    let section: ChurchSection
    let traditions: [Tradition]
    let title: L10n
    let summary: L10n
    /** The text before the first heading; often empty, since most articles are written in `parts`. */
    let body: L10nLines?
    /** The article under its headings, one card each. */
    let parts: [ArticlePart]?
    /** Position among the articles shown under the Calendar; nil for the other articles. */
    let calendar: Int?
}

/** One heading of an article with the paragraphs under it. */
struct ArticlePart: Codable, Hashable {
    let title: L10n
    let body: L10nLines
}

struct ChurchFather: Codable, Identifiable, Hashable {
    let id: String
    let name: L10n
    /** Shown through `yearsLabel`. */
    let era: String
    let place: L10n?
    let feast: L10n?
    let traditions: [Tradition]
    let group: String?
    /** Who he was, in one or two sentences: his subtitle in the list, and the start of the "In short" card. */
    let summary: L10n
    /** What a reader can learn from him, on the "In short" card. */
    let lesson: L10n?
    let life: L10nLines?
    let works: [L10n]?
    let teaching: L10nLines?
    let quote: L10n?
    let quoteSource: L10n?
    /** The name used in the father_quotes table, when this Father has commentary there. */
    let dbName: String?
}

/** Years as each language writes them: "c. 347–407" is "ca. 347–407" in Dutch. */
func yearsLabel(_ years: String, _ language: AppLanguage) -> String {
    language == .dutch ? years.replacingOccurrences(of: "c. ", with: "ca. ") : years
}

struct ChurchLeader: Codable, Hashable {
    let tradition: Tradition
    let church: L10n
    let title: L10n
    /** Who leads it today; a card for several Churches has one name to a line. */
    let current: L10n
    let since: String
    /** The page of each language's own Wikipedia. */
    let wiki: L10n
    let notable: [NotableLeader]?
}

struct NotableLeader: Codable, Hashable {
    let name: L10n
    let years: String
    let note: L10n
}

// MARK: - What are you struggling with? (struggles.json)

/** The seven capital sins, or another thing people struggle with. */
enum StruggleKind: String, Codable { case SIN, STRUGGLE }

/** The cards of a struggle page, in the order they are shown. */
enum StrugglePartKind: String, Codable {
    case WHAT, LIFE, GROWS, COST, BIBLE, FREE, HELP, PRAYER

    var titleKey: String { "struggle_" + rawValue.lowercased() }
}

struct StrugglePart: Codable, Hashable {
    let kind: StrugglePartKind
    let body: L10nLines
}

/** A page under Prayer that explains a sin or struggle: what it is, what it does to a life, and the way out. */
struct Struggle: Codable, Identifiable, Hashable {
    let id: String
    let kind: StruggleKind
    let title: L10n
    let summary: L10n
    /** Passages shown under BIBLE, in the reader's own translation. */
    let verses: [String]
    let parts: [StrugglePart]
    /** Helplines and sites of the reader's language, as buttons under HELP. */
    let links: StruggleLinks?
}

/** No fallback to the other language: a helpline belongs to a country. */
struct StruggleLinks: Codable, Hashable {
    let en: [StruggleLink]?
    let nl: [StruggleLink]?

    subscript(_ language: AppLanguage) -> [StruggleLink] { (language == .dutch ? nl : en) ?? [] }
}

/** `url` is a tel: number to dial or an https page. */
struct StruggleLink: Codable, Hashable {
    let label: String
    let url: String
}

// MARK: - The Saints section (saints.json)

struct SaintsFile: Codable {
    let saints: [SectionSaint]
}

/** A saint of the Saints section, with the feast days of each tradition that keeps them (Saint in ContentModels.kt). */
struct SectionSaint: Codable, Identifiable, Hashable {
    /** BIBLICAL, APOSTLES, MARTYRS, HIERARCHS, MONASTICS, ENLIGHTENERS or RIGHTEOUS. */
    static let groupOrder = ["BIBLICAL", "APOSTLES", "MARTYRS", "HIERARCHS", "MONASTICS", "ENLIGHTENERS", "RIGHTEOUS"]

    let id: String
    let group: String
    let name: L10n
    let title: L10n
    let lived: L10n?
    /** Only the traditions for which a feast date was verified. */
    let traditions: [Tradition]
    let feasts: [SaintFeast]
    let patronage: L10n?
    let bio: L10n
    /** Id of the Church Father entry when this saint is also a Father. */
    let father: String?
    let note: L10n?
    let sources: [SaintSource]

    var groupKey: String {
        switch group {
        case "BIBLICAL": "saints_group_biblical"
        case "APOSTLES": "saints_group_apostles"
        case "MARTYRS": "saints_group_martyrs"
        case "HIERARCHS": "saints_group_hierarchs"
        case "MONASTICS": "saints_group_monastics"
        case "ENLIGHTENERS": "saints_group_enlighteners"
        default: "saints_group_righteous"
        }
    }
}

struct SaintFeast: Codable, Hashable {
    let tradition: Tradition
    /** church (Eastern Orthodox), coptic or gregorian. */
    let calendar: String
    let month: Int
    let day: Int
    let name: L10n?
    let date: L10n
    let note: L10n?
}

struct SaintSource: Codable, Hashable {
    let name: String
    let url: String
}
