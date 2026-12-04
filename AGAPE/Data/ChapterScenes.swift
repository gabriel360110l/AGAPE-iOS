import Foundation

/**
 * The painted banner above a Bible chapter (ChapterScenes.kt). Each scene belongs to a stretch of Scripture, so the
 * picture changes as the story moves on: Eden for Genesis 1–5, the ark for 6–10, Abraham's tents for 11–36, Joseph's
 * Egypt for 37–50.
 */
enum ChapterScene: Int, CaseIterable {
    case eden, flood, tents, joseph, burningBush, sinai, land, psalms, wisdom, prophets, galilee, pascha, acts, epistles, revelation
}

enum ChapterScenes {
    private static let history: Set<String> = [
        "JOS", "JDG", "RUT", "1SA", "2SA", "1KI", "2KI", "1CH", "2CH", "1ES", "EZR", "NEH",
        "TOB", "JDT", "EST", "ESG", "1MA", "2MA", "3MA", "4MA",
    ]
    private static let psalms: Set<String> = ["PSA", "PS2", "MAN"]
    private static let wisdom: Set<String> = ["JOB", "PRO", "ECC", "SNG", "WIS", "SIR"]
    private static let prophets: Set<String> = [
        "ISA", "JER", "LAM", "BAR", "EZK", "DAN", "S3Y", "SUS", "BEL",
        "HOS", "JOL", "AMO", "OBA", "JON", "MIC", "NAM", "HAB", "ZEP", "HAG", "ZEC", "MAL",
    ]

    /** The first chapter of each Gospel's account of the Passion and the Resurrection. */
    private static let passion: [String: Int] = ["MAT": 26, "MRK": 14, "LUK": 22, "JHN": 18]

    static func of(_ book: String, _ chapter: Int) -> ChapterScene {
        switch book {
        case "GEN":
            if chapter <= 5 { return .eden }
            if chapter <= 10 { return .flood }
            if chapter <= 36 { return .tents }
            return .joseph
        // The call of Moses and the way out of Egypt, then the mountain and the long road through the desert.
        case "EXO": return chapter <= 14 ? .burningBush : .sinai
        case "LEV", "NUM", "DEU": return .sinai
        case "MAT", "MRK", "LUK", "JHN": return chapter >= (passion[book] ?? .max) ? .pascha : .galilee
        case "ACT": return .acts
        case "REV": return .revelation
        default:
            if history.contains(book) { return .land }
            if psalms.contains(book) { return .psalms }
            if wisdom.contains(book) { return .wisdom }
            if prophets.contains(book) { return .prophets }
            return .epistles
        }
    }
}

/** The large gold initial of a chapter's first verse (DropCap.kt). */
enum DropCapSplit {
    /**
     * The leading characters that become the large initial (an opening quote travels with its letter), or "" when the
     * text does not start with a letter.
     */
    static func initial(_ text: String) -> String {
        let chars = Array(text)
        guard let start = chars.firstIndex(where: { !$0.isWhitespace }) else { return "" }
        var i = start
        while i < chars.count && !(chars[i].isLetter || chars[i].isNumber) && i - start < 2 { i += 1 }
        guard i < chars.count, chars[i].isLetter else { return "" }
        return String(chars[start...i])
    }

    /** The text after the initial, without the space a quote may leave. */
    static func rest(_ text: String) -> String {
        let cap = initial(text)
        guard !cap.isEmpty, let range = text.range(of: cap) else { return text }
        return String(text[range.upperBound...])
    }
}
