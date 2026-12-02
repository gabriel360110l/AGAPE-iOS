import Foundation

enum Tradition: String, Codable, CaseIterable, Identifiable {
    case easternOrthodox = "EASTERN_ORTHODOX"
    case orientalOrthodox = "ORIENTAL_ORTHODOX"
    case catholic = "CATHOLIC"

    var id: String { rawValue }

    /** String keys shared with the Android app. */
    var nameKey: String {
        switch self {
        case .easternOrthodox: "tradition_eo"
        case .orientalOrthodox: "tradition_oo"
        case .catholic: "tradition_ca"
        }
    }

    /** The church's own cross: ☦ Eastern Orthodox, ☩ Oriental Orthodox, ✝ Catholic. */
    var cross: String {
        switch self {
        case .easternOrthodox: "☦"
        case .orientalOrthodox: "☩"
        case .catholic: "✝"
        }
    }
}

enum VisualStyle: String, Codable, CaseIterable, Identifiable {
    case navyCream = "NAVY_CREAM"
    case classicSacred = "CLASSIC_SACRED"
    case warmTerracotta = "WARM_TERRACOTTA"
    case oliveGold = "OLIVE_GOLD"
    case royalPlum = "ROYAL_PLUM"
    case cloisterSilver = "CLOISTER_SILVER"

    var id: String { rawValue }

    var nameKey: String {
        switch self {
        case .navyCream: "style_navy"
        case .classicSacred: "style_sacred"
        case .warmTerracotta: "style_terracotta"
        case .oliveGold: "style_olive"
        case .royalPlum: "style_plum"
        case .cloisterSilver: "style_cloister"
        }
    }

    var descriptionKey: String { nameKey + "_desc" }
}

enum ThemeMode: String, Codable, CaseIterable, Identifiable {
    case system = "SYSTEM", light = "LIGHT", dark = "DARK"
    var id: String { rawValue }
    var nameKey: String {
        switch self {
        case .system: "theme_system"
        case .light: "theme_light"
        case .dark: "theme_dark"
        }
    }
}

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case english = "en", dutch = "nl"
    var id: String { rawValue }
    var tag: String { rawValue }
    var displayName: String { self == .english ? "English" : "Nederlands" }
    var locale: Locale { Locale(identifier: self == .english ? "en_GB" : "nl_NL") }
}

enum Testament: String, Codable { case OT, NT }

/** A piece of text in both app languages. */
struct L10n: Codable, Hashable {
    var en: String = ""
    var nl: String = ""

    subscript(_ language: AppLanguage) -> String {
        switch language {
        case .english: en.isEmpty ? nl : en
        case .dutch: nl.isEmpty ? en : nl
        }
    }

    init(en: String = "", nl: String = "") { self.en = en; self.nl = nl }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        en = try c.decodeIfPresent(String.self, forKey: .en) ?? ""
        nl = try c.decodeIfPresent(String.self, forKey: .nl) ?? ""
    }
}

/** Paragraphs or lines of text in both app languages. */
struct L10nLines: Codable, Hashable {
    var en: [String] = []
    var nl: [String] = []

    subscript(_ language: AppLanguage) -> [String] {
        switch language {
        case .english: en.isEmpty ? nl : en
        case .dutch: nl.isEmpty ? en : nl
        }
    }

    init(en: [String] = [], nl: [String] = []) { self.en = en; self.nl = nl }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        en = try c.decodeIfPresent([String].self, forKey: .en) ?? []
        nl = try c.decodeIfPresent([String].self, forKey: .nl) ?? []
    }
}

struct VerseRef: Hashable {
    let book: String
    let chapter: Int
    let verse: Int
    var key: String { "\(book).\(chapter).\(verse)" }
}

/**
 * A reading such as `JHN 3`, `JHN 3:16`, `JHN 3:16-21` or `ISA 52:13-53:12`.
 * `endChapter`/`endVerse` are inclusive; a nil `startVerse` means the whole chapter.
 */
struct Passage: Hashable, CustomStringConvertible {
    let book: String
    let chapter: Int
    var startVerse: Int? = nil
    var endChapter: Int
    var endVerse: Int?

    init(_ book: String, _ chapter: Int, _ startVerse: Int? = nil, endChapter: Int? = nil, endVerse: Int? = nil) {
        self.book = book
        self.chapter = chapter
        self.startVerse = startVerse
        self.endChapter = endChapter ?? chapter
        self.endVerse = endVerse ?? startVerse
    }

    var isWholeChapter: Bool { startVerse == nil && endChapter == chapter }

    var description: String {
        var s = "\(book) \(chapter)"
        if let start = startVerse {
            s += ":\(start)"
            if endChapter != chapter { s += "-\(endChapter):\(endVerse ?? 0)" }
            else if let end = endVerse, end != start { s += "-\(end)" }
        } else if endChapter != chapter {
            s += "-\(endChapter)"
        }
        return s
    }

    private static let pattern = try! NSRegularExpression(pattern: #"^([1-4A-Z][A-Z0-9]{2})\s+(\d+)(?::(\d+))?(?:-(\d+)(?::(\d+))?)?$"#)

    static func parse(_ text: String) -> Passage? {
        let s = text.trimmingCharacters(in: .whitespaces)
        guard let m = pattern.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) else { return nil }
        func group(_ i: Int) -> String? {
            guard let r = Range(m.range(at: i), in: s) else { return nil }
            return String(s[r])
        }
        guard let book = group(1), let chapter = group(2).flatMap(Int.init) else { return nil }
        let start = group(3).flatMap(Int.init)
        let a = group(4).flatMap(Int.init)
        let b = group(5).flatMap(Int.init)
        switch (a, b, start) {
        case (nil, _, _): return Passage(book, chapter, start)
        case let (a?, b?, _): return Passage(book, chapter, start ?? 1, endChapter: a, endVerse: b)
        case let (a?, nil, start?): return Passage(book, chapter, start, endVerse: a)
        case let (a?, nil, nil): return Passage(book, chapter, nil, endChapter: a)
        }
    }
}
