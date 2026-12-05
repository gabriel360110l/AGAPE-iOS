import Foundation

// What each Church sees of the shared commentary and Church Fathers (TraditionView.kt, Android #264), from
// `Content/content/tradition_filters.json` (built by tools/build_tradition_filters.py on Android). The filters only hide
// existing, sourced text from a tradition that does not receive it; they never add text. The three Churches (EO, OO,
// CA) stay strictly separate: a Church sees a writer or a sentence only if the filters say it receives it.

struct TraditionFilters: Codable, Equatable {
    /** Writers up to this year (the Council of Chalcedon, 451) are shared by all three Churches. */
    var sharedUntilYear: Int = 451
    /** The source line of the quotes taken from Thomas Aquinas's Catena Aurea, shown "via the Catena Aurea". */
    var catenaSource: String = "Catena Aurea by Aquinas"
    var fathers: FatherGroups = FatherGroups()
    var sentences: [HiddenSentence] = []
    var notes: [HiddenNote] = []
    /** The writers the build looked for; the unit tests scan every field with the same list. */
    var writers: [WriterNames] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        sharedUntilYear = try c.decodeIfPresent(Int.self, forKey: .sharedUntilYear) ?? 451
        catenaSource = try c.decodeIfPresent(String.self, forKey: .catenaSource) ?? "Catena Aurea by Aquinas"
        fathers = try c.decodeIfPresent(FatherGroups.self, forKey: .fathers) ?? FatherGroups()
        sentences = try c.decodeIfPresent([HiddenSentence].self, forKey: .sentences) ?? []
        notes = try c.decodeIfPresent([HiddenNote].self, forKey: .notes) ?? []
        writers = try c.decodeIfPresent([WriterNames].self, forKey: .writers) ?? []
    }

    private enum Keys: String, CodingKey { case sharedUntilYear, catenaSource, fathers, sentences, notes, writers }
}

/** Writers whose tradition is not given by their date alone. */
struct FatherGroups: Codable, Equatable {
    var ooOnly: [String] = []
    var eoOnly: [String] = []
    var caOnly: [String] = []
    var eoCa: [String] = []
    var all: [String] = []

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        ooOnly = try c.decodeIfPresent([String].self, forKey: .ooOnly) ?? []
        eoOnly = try c.decodeIfPresent([String].self, forKey: .eoOnly) ?? []
        caOnly = try c.decodeIfPresent([String].self, forKey: .caOnly) ?? []
        eoCa = try c.decodeIfPresent([String].self, forKey: .eoCa) ?? []
        all = try c.decodeIfPresent([String].self, forKey: .all) ?? []
    }

    private enum Keys: String, CodingKey { case ooOnly, eoOnly, caOnly, eoCa, all }
}

/**
 * One exact sentence (a theme line, or the title) of a chapter's commentary `field`, hidden from the traditions in
 * `hide`. `en` or `nl` is empty when the two languages do not split into the same sentences; then each is listed alone.
 */
struct HiddenSentence: Codable, Equatable {
    let ref: String
    let field: String
    let hide: [String]
    let en: String
    let nl: String
    var reason: String = ""

    init(ref: String, field: String, hide: [String], en: String, nl: String, reason: String = "") {
        self.ref = ref; self.field = field; self.hide = hide; self.en = en; self.nl = nl; self.reason = reason
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        ref = try c.decode(String.self, forKey: .ref)
        field = try c.decode(String.self, forKey: .field)
        hide = try c.decode([String].self, forKey: .hide)
        en = try c.decode(String.self, forKey: .en)
        nl = try c.decode(String.self, forKey: .nl)
        reason = try c.decodeIfPresent(String.self, forKey: .reason) ?? ""
    }

    private enum Keys: String, CodingKey { case ref, field, hide, en, nl, reason }
}

/** A Father's note on a chapter that the traditions in `hide` do not see (it names a writer they do not receive). */
struct HiddenNote: Codable, Equatable {
    let ref: String
    let father: String
    let verseFrom: Int
    let hide: [String]
}

/** A writer named in the running text who is not shared by all three Churches, with the patterns the build scans for. */
struct WriterNames: Codable, Equatable {
    let name: String
    let traditions: [String]
    var en: [String] = []
    var nl: [String] = []
    var short: [String] = []

    init(name: String, traditions: [String], en: [String] = [], nl: [String] = [], short: [String] = []) {
        self.name = name; self.traditions = traditions; self.en = en; self.nl = nl; self.short = short
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Keys.self)
        name = try c.decode(String.self, forKey: .name)
        traditions = try c.decode([String].self, forKey: .traditions)
        en = try c.decodeIfPresent([String].self, forKey: .en) ?? []
        nl = try c.decodeIfPresent([String].self, forKey: .nl) ?? []
        short = try c.decodeIfPresent([String].self, forKey: .short) ?? []
    }

    private enum Keys: String, CodingKey { case name, traditions, en, nl, short }
}

/**
 * How other Churches read the chapter, beyond what this reader already sees: only content that exists and is sourced.
 * Content that two Churches share is listed once, under both names (`traditions`).
 */
struct OtherView: Equatable {
    let traditions: [Tradition]
    let sentences: [L10n]
    let liturgy: L10n
    let quotes: [FatherQuote]
    var notes: [FatherNote] = []

    var isEmpty: Bool {
        sentences.isEmpty && liturgy.en.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && liturgy.nl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && quotes.isEmpty && notes.isEmpty
    }
}

enum TraditionView {
    static let all: [Tradition] = [.easternOrthodox, .orientalOrthodox, .catholic]
    private static let chalcedonian: [Tradition] = [.easternOrthodox, .catholic]

    /** The short code of a Church in the filters file. */
    static func code(_ t: Tradition) -> String {
        switch t {
        case .easternOrthodox: "eo"
        case .orientalOrthodox: "oo"
        case .catholic: "ca"
        }
    }

    /** The Churches that receive a writer: by the groups first, then by date (up to 451 all three, after it EO and CA). */
    static func fatherTraditions(_ f: TraditionFilters, _ father: String, _ year: Int) -> [Tradition] {
        if f.fathers.ooOnly.contains(father) { return [.orientalOrthodox] }
        if f.fathers.eoOnly.contains(father) { return [.easternOrthodox] }
        if f.fathers.caOnly.contains(father) { return [.catholic] }
        if f.fathers.eoCa.contains(father) { return chalcedonian }
        if f.fathers.all.contains(father) { return all }
        return year <= f.sharedUntilYear ? all : chalcedonian
    }

    /** Whether a quote is shown to `t`: it has a source, and `t` receives its writer. */
    static func sees(_ f: TraditionFilters, _ q: FatherQuote, _ t: Tradition) -> Bool {
        !q.source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && fatherTraditions(f, q.father, q.year).contains(t)
    }

    /** The sentences of chapter `ref` ("DEU.4") that `t` does not see. */
    static func hiddenFor(_ f: TraditionFilters, _ ref: String, _ t: Tradition) -> [HiddenSentence] {
        f.sentences.filter { $0.ref == ref && $0.hide.contains(code(t)) }
    }

    /** `c` as `t` sees it: the hidden sentences taken out of their fields, in both languages. */
    static func apply(_ f: TraditionFilters, _ ref: String, _ c: ChapterCommentary, _ t: Tradition) -> ChapterCommentary {
        let hidden = hiddenFor(f, ref, t)
        if hidden.isEmpty { return c }
        func without(_ l: L10n, _ field: String) -> L10n {
            let mine = hidden.filter { $0.field == field }
            if mine.isEmpty { return l }
            return L10n(en: mine.reduce(l.en) { remove($0, $1.en) }, nl: mine.reduce(l.nl) { remove($0, $1.nl) })
        }
        func without(_ l: L10n?, _ field: String) -> L10n? { l.map { without($0, field) } }
        let themes = hidden.filter { $0.field == "themes" }
        let keptThemes: L10nLines? = {
            guard let own = c.themes else { return nil }
            if themes.isEmpty { return own }
            let gone = (en: Set(themes.map(\.en)), nl: Set(themes.map(\.nl)))
            return L10nLines(en: own.en.filter { !gone.en.contains($0) }, nl: own.nl.filter { !gone.nl.contains($0) })
        }()
        return ChapterCommentary(
            chapter: c.chapter,
            title: without(c.title, "title"),
            summary: without(c.summary, "summary"),
            meaning: without(c.meaning, "meaning"),
            fathers: without(c.fathers, "fathers"),
            themes: keptThemes,
            shortSummary: without(c.shortSummary, "shortSummary"),
            longSummary: without(c.longSummary, "longSummary"),
            patterns: without(c.patterns, "patterns"),
            liturgy: c.liturgy
        )
    }

    /** Whether `t` sees a Father's note on chapter `ref` ("DEU.4"). */
    static func seesNote(_ f: TraditionFilters, _ ref: String, _ n: FatherNote, _ t: Tradition) -> Bool {
        !f.notes.contains { $0.ref == ref && $0.father == n.father && $0.verseFrom == n.verseFrom && $0.hide.contains(code(t)) }
    }

    /** `text` without `sentence`, keeping the spacing and paragraph breaks around it tidy. */
    static func remove(_ text: String, _ sentence: String) -> String {
        if sentence.isEmpty { return text }
        guard let r = text.range(of: sentence, options: .literal) else { return text }
        let before = String(text[..<r.lowerBound])
        let after = String(text[r.upperBound...])
        let joined = (before.hasSuffix(" ") || before.isEmpty) ? before + after.drop(while: { $0 == " " }) : before + after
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
    static func others(_ f: TraditionFilters, _ ref: String, _ raw: ChapterCommentary?, _ quotes: [FatherQuote],
                       _ t: Tradition, _ notes: [FatherNote] = []) -> [OtherView] {
        let rest = all.filter { $0 != t }
        let sentences = Dictionary(grouping: hiddenFor(f, ref, t)) { h in rest.filter { !h.hide.contains(code($0)) } }
        let theirQuotes = Dictionary(grouping: quotes.filter { !sees(f, $0, t) }) { q in rest.filter { sees(f, q, $0) } }
        let theirNotes = Dictionary(grouping: notes.filter { !seesNote(f, ref, $0, t) }) { n in rest.filter { seesNote(f, ref, n, $0) } }
        func nonBlank(_ l: L10n) -> Bool { !l.en.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        func liturgy(_ o: Tradition) -> L10n {
            guard let l = raw?.liturgy?[o], nonBlank(l), l != raw?.liturgy?[t] else { return L10n() }
            return l
        }
        let distinct = rest.map(liturgy).reduce(into: [L10n]()) { if !$0.contains($1) { $0.append($1) } }
        let shared: L10n? = distinct.count == 1 && nonBlank(distinct[0]) ? distinct[0] : nil
        let groups = [rest] + rest.map { [$0] }
        return groups.map { g in
            let lit: L10n
            if g.count > 1 { lit = shared ?? L10n() } else if shared != nil { lit = L10n() } else { lit = liturgy(g[0]) }
            var seen = Set<String>()
            let quotesHere = (theirQuotes[g] ?? []).filter { seen.insert($0.father).inserted }.prefix(3)
            return OtherView(
                traditions: g,
                sentences: (sentences[g] ?? []).map { L10n(en: $0.en, nl: $0.nl) },
                liturgy: lit,
                quotes: Array(quotesHere),
                notes: theirNotes[g] ?? []
            )
        }.filter { !$0.isEmpty }
    }

    /**
     * Whether `t`'s view of a chapter came out empty where the full commentary had Fathers' content: the reader then sees
     * a neutral line instead of nothing (docs/oo-review-needed.md on Android lists these chapters for review).
     */
    static func thin(_ raw: ChapterCommentary?, _ mine: ChapterCommentary?, _ allQuotes: [FatherQuote], _ myQuotes: [FatherQuote], notes: Int) -> Bool {
        func filled(_ s: String?) -> Bool { !(s ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        let hadSome = filled(raw?.fathers?.en) || allQuotes.contains { filled($0.source) }
        let hasNone = !filled(mine?.fathers?.en) && myQuotes.isEmpty && notes == 0
        return hadSome && hasNone
    }
}
