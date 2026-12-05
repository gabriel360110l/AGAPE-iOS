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

/** Searches everything the app holds, offline, as SearchScreen.kt does. */
@MainActor
enum SearchEngine {
    // "John 3:16", "joh 3", "Genesis 1", "1 kor 13" → straight to the passage.
    private static let reference = try! NSRegularExpression(pattern: #"^(\d?\s?\p{L}[\p{L} ]*?)\s*(\d+)(?:[:.,](\d+))?$"#)

    static func run(_ model: AppModel, query q: String, language lang: AppLanguage, tradition: Tradition,
                    scope: BibleScope = .whole, wholeWord: Bool = false) async -> [SearchHit] {
        let content = model.content
        var out: [SearchHit] = []
        let canon = content.canon(tradition, lang)
        // Whole word: the query may not run on into letters or digits on either side.
        let pattern = "(?<![\\p{L}\\p{N}])" + NSRegularExpression.escapedPattern(for: fold(q)) + "(?![\\p{L}\\p{N}])"
        let word: NSRegularExpression? = wholeWord ? (try? NSRegularExpression(pattern: pattern)) : nil
        func found(_ text: String) -> Bool {
            guard let word else { return text.matches(q) }
            let f = fold(text)
            return word.firstMatch(in: f, range: NSRange(f.startIndex..., in: f)) != nil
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
            for v in candidates.filter({ found($0.text) }).prefix(200) {
                out.append(SearchHit(kind: .bible, title: content.passageLabel(Passage(v.book, v.chapter, v.verse), lang), subtitle: v.text,
                                     target: .verse(book: v.book, chapter: v.chapter, verse: v.verse)))
            }
        }
        if Task.isCancelled { return [] }

        if let book = content.prayerBook(tradition) {
            for h in book.hours + (book.extras ?? []) {
                let found = h.name.has(q, lang) || h.subtitle?.has(q, lang) == true || h.theme?.has(q, lang) == true
                    || h.sections.contains { $0.title?.has(q, lang) == true }
                if found { out.append(SearchHit(kind: .prayers, title: h.name[lang], subtitle: h.subtitle?[lang] ?? "", target: .hour(h.id))) }
            }
        }
        for p in content.listedPrayers(tradition) where p.title.has(q, lang) || p.body[lang].contains(where: { $0.matches(q) }) {
            out.append(SearchHit(kind: .prayers, title: p.title[lang], subtitle: p.subtitle?[lang] ?? "", target: .prayer(p.id)))
        }

        for council in content.allCouncilsAndSynods where council.name.has(q, lang) || council.heresy?.has(q, lang) == true
            || council.year.contains(q) || (council.keyFigures ?? []).contains(where: { $0.matches(q) }) || council.summary.has(q, lang) {
            out.append(SearchHit(kind: .church, title: council.name[lang], subtitle: "\(council.year) · \(council.heresy?[lang] ?? "")",
                                 target: .council(council.id)))
        }
        for f in content.fathers(tradition) where f.name.has(q, lang) || f.summary.has(q, lang) || f.place?.has(q, lang) == true {
            out.append(SearchHit(kind: .church, title: f.name[lang], subtitle: "\(f.era) · \(f.summary[lang])", target: .father(f.id)))
        }
        for a in content.articles(tradition, .TRADITION) + content.articles(tradition, .HISTORY) + content.articles(tradition, .GUIDE)
            where a.title.has(q, lang) || a.body[lang].contains(where: { $0.matches(q) }) {
            out.append(SearchHit(kind: .church, title: a.title[lang], subtitle: a.summary[lang], target: .article(a.id)))
        }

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
        if Task.isCancelled { return [] }

        let traditionId = SaintCalendar.id(tradition)
        for s in content.saintsUnified.commemorations where s.tradition == traditionId && s.name.has(q, lang) {
            let date = s.date.calendar == "coptic"
                ? "\(s.date.day) \(CopticDate(year: 0, month: s.date.month, day: 1).monthName(dutch: lang == .dutch))"
                : String(format: "%02d-%02d", s.date.day, s.date.month)
            out.append(SearchHit(kind: .saints, title: s.name[lang], subtitle: date, target: .calendar))
        }

        for p in content.plans where p.title.has(q, lang) || p.description.has(q, lang) {
            out.append(SearchHit(kind: .plans, title: p.title[lang], subtitle: p.description[lang], target: .plan(p.id)))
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

private extension L10n {
    func has(_ query: String, _ language: AppLanguage) -> Bool { self[language].matches(query) }
}
