import Foundation

/**
 * What each Church sees of the shared commentary and Church Fathers (`Content/content/tradition_filters.json`, built by
 * tools/build_tradition_filters.py in the Android repository; TraditionView.kt there). The filters only hide existing,
 * sourced text from a tradition that does not receive it; they never add text.
 */
struct TraditionFilters: Decodable, Hashable {
    /** Writers up to this year (the Council of Chalcedon, 451) are shared by all three Churches. */
    let sharedUntilYear: Int
    /** The source line of the quotes taken from Thomas Aquinas's Catena Aurea, shown "via the Catena Aurea". */
    let catenaSource: String
    let fathers: FatherGroups
    let sentences: [HiddenSentence]
    let notes: [HiddenNote]
    /** The writers the build looked for. */
    let writers: [WriterNames]

    init(sharedUntilYear: Int = 451, catenaSource: String = FatherQuote.catenaSource, fathers: FatherGroups = FatherGroups(),
         sentences: [HiddenSentence] = [], notes: [HiddenNote] = [], writers: [WriterNames] = []) {
        self.sharedUntilYear = sharedUntilYear
        self.catenaSource = catenaSource
        self.fathers = fathers
        self.sentences = sentences
        self.notes = notes
        self.writers = writers
    }

    private enum CodingKeys: String, CodingKey { case sharedUntilYear, catenaSource, fathers, sentences, notes, writers }

    /** Lenient like kotlinx's defaults: a missing key keeps its default. */
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sharedUntilYear = try c.decodeIfPresent(Int.self, forKey: .sharedUntilYear) ?? 451
        catenaSource = try c.decodeIfPresent(String.self, forKey: .catenaSource) ?? FatherQuote.catenaSource
        fathers = try c.decodeIfPresent(FatherGroups.self, forKey: .fathers) ?? FatherGroups()
        sentences = try c.decodeIfPresent([HiddenSentence].self, forKey: .sentences) ?? []
        notes = try c.decodeIfPresent([HiddenNote].self, forKey: .notes) ?? []
        writers = try c.decodeIfPresent([WriterNames].self, forKey: .writers) ?? []
    }
}

/** Writers whose tradition is not given by their date alone. */
struct FatherGroups: Codable, Hashable {
    var ooOnly: [String] = []
    var eoOnly: [String] = []
    var caOnly: [String] = []
    var eoCa: [String] = []
    var all: [String] = []
}

/**
 * One exact sentence (a theme line, or the title) of a chapter's commentary `field`, hidden from the traditions in
 * `hide`. `en` or `nl` is empty when the two languages do not split into the same sentences.
 */
struct HiddenSentence: Codable, Hashable {
    let ref: String
    let field: String
    let hide: [String]
    let en: String
    let nl: String
    let reason: String?
}

/** A Father's note on a chapter that the traditions in `hide` do not see (it names a writer they do not receive). */
struct HiddenNote: Codable, Hashable {
    let ref: String
    let father: String
    let verseFrom: Int
    let hide: [String]
}

/** A writer named in the running text who is not shared by all three Churches, with the patterns the build scans for. */
struct WriterNames: Codable, Hashable {
    let name: String
    let traditions: [String]
    let en: [String]?
    let nl: [String]?
    let short: [String]?
}

/**
 * How other Churches read the chapter, beyond what this reader already sees: only content that exists and is sourced.
 * Content that two Churches share is listed once, under both names (`traditions`).
 */
struct OtherView: Hashable {
    let traditions: [Tradition]
    let sentences: [L10n]
    let liturgy: L10n
    let quotes: [FatherQuote]
    var notes: [FatherNote] = []

    var isEmpty: Bool {
        sentences.isEmpty && liturgy.en.isBlank && liturgy.nl.isBlank && quotes.isEmpty && notes.isEmpty
    }
}

private extension String {
    var isBlank: Bool { trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/** The Android ordinal (EASTERN_ORTHODOX, ORIENTAL_ORTHODOX, CATHOLIC), for the same order everywhere. */
extension Tradition {
    var ordinal: Int { Tradition.allCases.firstIndex(of: self) ?? 0 }
}

enum TraditionView {
    static let all: [Tradition] = [.easternOrthodox, .orientalOrthodox, .catholic]
    private static let chalcedonian: Set<Tradition> = [.easternOrthodox, .catholic]

    static func code(_ t: Tradition) -> String {
        switch t {
        case .easternOrthodox: "eo"
        case .orientalOrthodox: "oo"
        case .catholic: "ca"
        }
    }

    /** The Churches that receive a writer: by the groups first, then by date (up to 451 all three, after it EO and CA). */
    static func fatherTraditions(_ f: TraditionFilters, _ father: String, _ year: Int) -> Set<Tradition> {
        if f.fathers.ooOnly.contains(father) { return [.orientalOrthodox] }
        if f.fathers.eoOnly.contains(father) { return [.easternOrthodox] }
        if f.fathers.caOnly.contains(father) { return [.catholic] }
        if f.fathers.eoCa.contains(father) { return chalcedonian }
        if f.fathers.all.contains(father) { return Set(all) }
        return year <= f.sharedUntilYear ? Set(all) : chalcedonian
    }

    /** Whether a quote is shown to `t`: it has a source, and `t` receives its writer. */
    static func sees(_ f: TraditionFilters, _ q: FatherQuote, _ t: Tradition) -> Bool {
        !q.source.isBlank && fatherTraditions(f, q.father, q.year).contains(t)
    }

    /** The sentences of chapter `ref` ("DEU.4") that `t` does not see. */
    static func hiddenFor(_ f: TraditionFilters, _ ref: String, _ t: Tradition) -> [HiddenSentence] {
        let c = code(t)
        return f.sentences.filter { $0.ref == ref && $0.hide.contains(c) }
    }

    /** `c` as `t` sees it: the hidden sentences taken out of their fields, in both languages. */
    static func apply(_ f: TraditionFilters, _ ref: String, _ c: ChapterCommentary, _ t: Tradition) -> ChapterCommentary {
        let hidden = hiddenFor(f, ref, t)
        if hidden.isEmpty { return c }
        func without(_ text: L10n?, _ field: String) -> L10n? {
            guard let text else { return nil }
            let mine = hidden.filter { $0.field == field }
            if mine.isEmpty { return text }
            return L10n(en: mine.reduce(text.en) { remove($0, $1.en) }, nl: mine.reduce(text.nl) { remove($0, $1.nl) })
        }
        let themes = hidden.filter { $0.field == "themes" }
        var newThemes = c.themes
        if !themes.isEmpty, let old = c.themes {
            let en = Set(themes.map(\.en)), nl = Set(themes.map(\.nl))
            newThemes = L10nLines(en: old.en.filter { !en.contains($0) }, nl: old.nl.filter { !nl.contains($0) })
        }
        return ChapterCommentary(
            chapter: c.chapter,
            title: without(c.title, "title") ?? c.title,
            summary: without(c.summary, "summary") ?? c.summary,
            meaning: without(c.meaning, "meaning"),
            fathers: without(c.fathers, "fathers"),
            themes: newThemes,
            shortSummary: without(c.shortSummary, "shortSummary"),
            longSummary: without(c.longSummary, "longSummary"),
            patterns: without(c.patterns, "patterns"),
            liturgy: c.liturgy
        )
    }

    /** Whether `t` sees a Father's note on chapter `ref` ("DEU.4"). */
    static func seesNote(_ f: TraditionFilters, _ ref: String, _ n: FatherNote, _ t: Tradition) -> Bool {
        let c = code(t)
        return !f.notes.contains { $0.ref == ref && $0.father == n.father && $0.verseFrom == n.verseFrom && $0.hide.contains(c) }
    }

    /** `text` without `sentence`, keeping the spacing and paragraph breaks around it tidy. */
    static func remove(_ text: String, _ sentence: String) -> String {
        if sentence.isEmpty { return text }
        guard let r = text.range(of: sentence, options: .literal) else { return text }
        let before = String(text[..<r.lowerBound])
        let after = String(text[r.upperBound...])
        let joined = before.hasSuffix(" ") || before.isEmpty
            ? before + String(after.drop { $0 == " " })
            : before + after
        return joined
            .replacingOccurrences(of: " +\n", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "\n{3,}", with: "\n\n", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /**
     * How the other two Churches read the chapter, beyond what `t` sees: sentences and Fathers' notes only they are
     * shown, their liturgy for the chapter, and quotes from writers only they receive. What both of them see is listed
     * once, under both names; Churches with nothing different are left out.
     */
    static func others(_ f: TraditionFilters, _ ref: String, raw: ChapterCommentary?, quotes: [FatherQuote], _ t: Tradition,
                       notes: [FatherNote] = []) -> [OtherView] {
        let rest = all.filter { $0 != t }
        let sentences = Dictionary(grouping: hiddenFor(f, ref, t)) { h in rest.filter { !h.hide.contains(code($0)) } }
        let theirQuotes = Dictionary(grouping: quotes.filter { !sees(f, $0, t) }) { q in rest.filter { sees(f, q, $0) } }
        let theirNotes = Dictionary(grouping: notes.filter { !seesNote(f, ref, $0, t) }) { n in rest.filter { seesNote(f, ref, n, $0) } }

        func liturgy(_ o: Tradition) -> L10n {
            guard let theirs = raw?.liturgy?[o], !theirs.en.isBlank, theirs != raw?.liturgy?[t] else { return L10n() }
            return theirs
        }
        var distinct: [L10n] = []
        for l in rest.map(liturgy) where !distinct.contains(l) { distinct.append(l) }
        let shared: L10n? = distinct.count == 1 && !distinct[0].en.isBlank ? distinct[0] : nil

        let groups = [rest] + rest.map { [$0] }
        return groups.map { g in
            let lit: L10n
            if g.count > 1 { lit = shared ?? L10n() } else if shared != nil { lit = L10n() } else { lit = liturgy(g[0]) }
            var seen = Set<String>()
            let qs = (theirQuotes[g] ?? []).filter { seen.insert($0.father).inserted }
            return OtherView(
                traditions: g,
                sentences: (sentences[g] ?? []).map { L10n(en: $0.en, nl: $0.nl) },
                liturgy: lit,
                quotes: Array(qs.prefix(3)),
                notes: theirNotes[g] ?? []
            )
        }.filter { !$0.isEmpty }
    }

    /**
     * Whether `t`'s view of a chapter came out empty where the full commentary had Fathers' content: the reader then
     * sees a neutral line instead of nothing.
     */
    static func thin(raw: ChapterCommentary?, mine: ChapterCommentary?, allQuotes: [FatherQuote], myQuotes: [FatherQuote], notes: Int) -> Bool {
        let hadSome = !(raw?.fathers?.en ?? "").isBlank || allQuotes.contains { !$0.source.isBlank }
        let hasNone = (mine?.fathers?.en ?? "").isBlank && myQuotes.isEmpty && notes == 0
        return hadSome && hasNone
    }
}
