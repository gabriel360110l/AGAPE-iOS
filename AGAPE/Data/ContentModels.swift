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
    let chapters: [String: Int]

    func chapterCount(_ language: AppLanguage) -> Int { chapters[language.tag] ?? 0 }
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
