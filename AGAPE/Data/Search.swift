import Foundation

/** Where a search result leads. */
enum SearchTarget: Hashable {
    case verse(book: String, chapter: Int, verse: Int)
    case hour(String)
    case prayer(String)
    case calendar
    case plan(String)
    case council(String)
    case father(String)
    case article(String)
    case struggle(String)
}

/** The filters above the results. */
enum SearchKind: CaseIterable, Hashable {
    case all, bible, prayers, church, fathers, saints, plans

    var labelKey: String {
        switch self {
        case .all: "search_all"
        case .bible: "search_bible"
        case .prayers: "search_prayers"
        case .church: "search_church"
        case .fathers: "search_fathers"
        case .saints: "search_saints"
        case .plans: "search_plans"
        }
    }
}

/** Where in the Bible to look (Scope in SearchScreen.kt). */
enum BibleScope: CaseIterable, Hashable {
    case whole, ot, nt, gospels, psalms

    var labelKey: String {
        switch self {
        case .whole: "search_scope_whole"
        case .ot: "search_scope_ot"
        case .nt: "search_scope_nt"
        case .gospels: "search_scope_gospels"
        case .psalms: "search_scope_psalms"
        }
    }

    func contains(_ book: Book) -> Bool {
        switch self {
        case .whole: true
        case .ot: book.testament == .OT
        case .nt: book.testament == .NT
        case .gospels: ["MAT", "MRK", "LUK", "JHN"].contains(book.id)
        case .psalms: book.id == "PSA"
        }
    }
}

struct SearchHit: Identifiable, Hashable {
    let id = UUID()
    let kind: SearchKind
    let title: String
    let subtitle: String
    let target: SearchTarget
}

/**
 * Everything to be found besides the Bible and the Fathers' commentary, in lower case without accents. Made once for a
 * Church and language, away from the main thread, so typing stays smooth (the index in SearchEngine.kt).
 */
actor SearchIndex {
    struct Doc {
        let hit: SearchHit
        let text: String
    }

    private var made: (tradition: Tradition, language: AppLanguage, docs: [Doc])?

    func find(_ content: ContentRepository, _ tradition: Tradition, _ language: AppLanguage,
              where matches: @Sendable (String) -> Bool) -> [SearchHit] {
        let docs: [Doc]
        if let made, made.tradition == tradition, made.language == language {
            docs = made.docs
        } else {
            docs = Self.docs(content, tradition, language)
            made = (tradition, language, docs)
        }
        return docs.filter { matches($0.text) }.map(\.hit)
    }

    static func docs(_ content: ContentRepository, _ tradition: Tradition, _ lang: AppLanguage) -> [Doc] {
        var out: [Doc] = []
        func add(_ kind: SearchKind, _ title: String, _ subtitle: String, _ target: SearchTarget, _ parts: [[String]]) {
            // A sign no one types between the parts, so nothing is found across two of them.
            let text = BoldMarks.plain(parts.flatMap { $0 }.joined(separator: " \u{1} "))
            out.append(Doc(hit: SearchHit(kind: kind, title: title, subtitle: subtitle, target: target), text: fold(text)))
        }
        func own(_ text: L10n?) -> [String] { text.map { [$0[lang]] } ?? [] }
        // Found under its English name too, whatever the language.
        func both(_ text: L10n?) -> [String] {
            guard let text else { return [] }
            return lang == .english ? [text.en] : [text[lang], text.en]
        }

        if let book = content.prayerBook(tradition) {
            for h in book.hours + (book.extras ?? []) {
                add(.prayers, h.name[lang], h.subtitle?[lang] ?? "", .hour(h.id),
                    [both(h.name), both(h.subtitle), both(h.theme), h.sections.flatMap { both($0.title) }])
            }
        }
        for p in content.listedPrayers(tradition) {
            add(.prayers, p.title[lang], p.subtitle?[lang] ?? "", .prayer(p.id), [both(p.title), own(p.subtitle), p.body[lang]])
        }
        for c in content.allCouncilsAndSynods {
            add(.church, c.name[lang], "\(c.year) · \(c.heresy?[lang] ?? "")", .council(c.id),
                [both(c.name), both(c.heresy), [c.year], c.keyFigures ?? [], c.keyFiguresNl ?? [], both(c.summary), both(c.answer)])
        }
        for f in content.fathers(tradition) {
            add(.church, f.name[lang], "\(yearsLabel(f.era, lang)) · \(f.summary[lang])", .father(f.id),
                [both(f.name), both(f.summary), both(f.lesson), both(f.place)])
        }
        for section in [ChurchSection.TRADITION, .HISTORY, .GUIDE] {
            for a in content.articles(tradition, section) {
                let parts = (a.parts ?? []).flatMap { part in [part.title[lang]] + part.body[lang] }
                add(.church, a.title[lang], a.summary[lang], .article(a.id), [both(a.title), own(a.summary), a.body?[lang] ?? [], parts])
            }
        }
        for s in content.struggles {
            add(.prayers, s.title[lang], s.summary[lang], .struggle(s.id), [both(s.title), own(s.summary), s.parts.flatMap { $0.body[lang] }])
        }
        let traditionId = SaintCalendar.id(tradition)
        for s in content.saintsUnified.commemorations where s.tradition == traditionId {
            let date = s.date.calendar == "coptic"
                ? "\(s.date.day) \(CopticDate(year: 0, month: s.date.month, day: 1).monthName(dutch: lang == .dutch))"
                : String(format: "%02d-%02d", s.date.day, s.date.month)
            add(.saints, s.name[lang], date, .calendar, [both(s.name)])
        }
        for p in content.plans {
            add(.plans, p.title[lang], p.description[lang], .plan(p.id), [both(p.title), both(p.description)])
        }
        return out
    }
}

/** Searches everything the app holds, offline, as SearchScreen.kt does. */
@MainActor
enum SearchEngine {
    private static let index = SearchIndex()

    // "John 3:16", "joh 3", "Genesis 1", "1 kor 13" → straight to the passage.
    private static let reference = try! NSRegularExpression(pattern: #"^(\d?\s?\p{L}[\p{L} ]*?)\s*(\d+)(?:[:.,](\d+))?$"#)

    static func run(_ model: AppModel, query q: String, language lang: AppLanguage, tradition: Tradition,
                    scope: BibleScope = .whole, wholeWord: Bool = false) async -> [SearchHit] {
        let content = model.content
        var out: [SearchHit] = []
        let canon = content.canon(tradition, lang)
        // Whole word: the query may not run on into letters or digits on either side.
        let wanted = fold(q)
        let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: wanted) + "(?![\\p{L}\\p{N}])"
        let word: NSRegularExpression? = wholeWord ? (try? NSRegularExpression(pattern: pattern)) : nil
        // Whether a text, already folded, has the query.
        let matches: @Sendable (String) -> Bool = { text in
            guard let word else { return text.contains(wanted) }
            return word.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) != nil
        }
        let books = canon.filter { scope.contains($0) }.map(\.id)

        if let m = reference.firstMatch(in: q, range: NSRange(q.startIndex..., in: q)) {
            func group(_ i: Int) -> String? { Range(m.range(at: i), in: q).map { String(q[$0]) } }
            let name = (group(1) ?? "").trimmingCharacters(in: .whitespaces).lowercased()
            let book = canon.first { b in
                b.name[lang].lowercased().hasPrefix(name) || b.name.en.lowercased().hasPrefix(name) || b.id.lowercased() == name
            }
            if let book, let chapter = group(2).flatMap({ Int($0) }), (1...max(book.chapterCount(lang), 1)).contains(chapter) {
                let verse = group(3).flatMap { Int($0) }
                let label = content.passageLabel(Passage(book.id, chapter, verse), lang)
                out.append(SearchHit(kind: .bible, title: label, subtitle: "", target: .verse(book: book.id, chapter: chapter, verse: verse ?? 0)))
            }
        }

        // "Evangeliën", "gospel": the four Gospels, which no book name contains.
        let gospels = ["MAT", "MRK", "LUK", "JHN"]
        let gospelWords = ["evangelie", "evangelien", "gospel", "evangelist"]
        let folded = q.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let askedForGospels = gospelWords.contains { $0.hasPrefix(folded) || folded.hasPrefix($0) } && folded.count >= 3
        for b in canon where scope.contains(b) && (b.name[lang].matches(q) || b.name.en.matches(q) || (askedForGospels && gospels.contains(b.id))
            || (BookAliases.names[b.id] ?? []).contains(where: { $0.matches(q) })) {
            out.append(SearchHit(kind: .bible, title: b.name[lang], subtitle: String((b.intro?[lang] ?? "").prefix(120)),
                                 target: .verse(book: b.id, chapter: 1, verse: 0)))
        }
        if q.count >= 3 {
            // The Gospels first, then the rest of the New Testament, then the Old.
            let nt = canon.filter { $0.testament == .NT && !gospels.contains($0.id) }.map(\.id)
            let ot = canon.filter { $0.testament == .OT }.map(\.id)
            let candidates = await model.bible.searchVerses(q, lang, order: gospels + nt + ot, limit: wholeWord ? 1000 : 300,
                                                            books: scope == .whole ? nil : books)
            for v in candidates.filter({ matches(fold($0.text)) }).prefix(200) {
                out.append(SearchHit(kind: .bible, title: content.passageLabel(Passage(v.book, v.chapter, v.verse), lang), subtitle: v.text,
                                     target: .verse(book: v.book, chapter: v.chapter, verse: v.verse)))
            }
        }
        if Task.isCancelled { return [] }

        let pages = await index.find(content, tradition, lang, where: matches)
        out += pages

        if q.count >= 3 {
            // The tradition filter runs after the query, so fetch more and keep the first 30 this Church sees.
            let filters = content.traditionFilters
            let found = await model.bible.searchQuotes(q, limit: 120)
                .filter { TraditionView.sees(filters, $0, tradition) }
                .filter { scope == .whole || books.contains($0.book) }
            for f in found.prefix(30) {
                let ref = content.passageLabel(Passage(f.book, f.chapter, f.verse), lang)
                out.append(SearchHit(kind: .fathers, title: "\(f.father) · \(ref)", subtitle: f.text,
                                     target: .verse(book: f.book, chapter: f.chapter, verse: f.verse)))
            }
        }
        return out
    }
}

/** Other spellings people type for a book, in both languages. */
enum BookAliases {
    static let names: [String: [String]] = [
        "MAT": ["Mattheus", "Matthew", "Mattheüs", "Matth"],
        "MRK": ["Marcus", "Markus", "Mark"],
        "LUK": ["Lucas", "Lukas", "Luke"],
        "JHN": ["John", "Johannes", "Joh"],
        "ACT": ["Acts", "Handelingen"],
        "REV": ["Apocalyps", "Openbaring", "Revelation"],
        "PSA": ["Psalm", "Psalmen"],
    ]
}

/** Lower case without accents, so whole words are found whatever their spelling. */
func fold(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased() }

extension String {
    /** Case- and accent-blind containment, so "theotokos" finds "Theotókos" and "Elia" finds "Elía". */
    func matches(_ query: String) -> Bool {
        range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}
