import XCTest
@testable import AGAPE

/**
 * Each Church sees its own reading of the commentary and the Fathers (TraditionViewTest.kt): Eastern Orthodox,
 * Oriental Orthodox and Catholic stay strictly apart, with the same tradition_filters.json as Android.
 */
final class TraditionViewTests: XCTestCase {
    private let content = ContentRepository()
    private lazy var filters = content.traditionFilters
    private let eo = Tradition.easternOrthodox
    private let oo = Tradition.orientalOrthodox
    private let ca = Tradition.catholic

    private func chapter(_ book: String, _ n: Int) -> ChapterCommentary {
        guard let c = content.commentary(book, n) else { fatalError("No commentary for \(book) \(n)") }
        return c
    }

    private func quote(_ father: String, _ year: Int, source: String = "Some work") -> FatherQuote {
        FatherQuote(book: "DEU", chapter: 4, verse: 1, verseEnd: 1, father: father, year: year, source: source, text: "text")
    }

    private func plain(liturgy: TraditionL10n? = nil) -> ChapterCommentary {
        ChapterCommentary(chapter: 1, title: L10n(en: "T", nl: "T"), summary: L10n(en: "S", nl: "S"), meaning: nil, fathers: nil,
                          themes: nil, shortSummary: nil, longSummary: nil, patterns: nil, liturgy: liturgy)
    }

    /** Terms OO readers must not meet: Chalcedon, the later councils, two-natures formulas (EN and NL). */
    private let ooTerms = try! NSRegularExpression(pattern:
        "Chalcedon|Fourth Ecumenical|Fifth Ecumenical|Sixth Ecumenical|Seventh Ecumenical|Nicaea II|Nicea II|Nicaea \\(787\\)|"
        + "two natures|two wills|dyophysit|Vierde Oecumenisch|Zesde Oecumenisch|Zevende Oecumenisch|twee naturen|twee willen",
        options: .caseInsensitive)

    private func matches(_ re: NSRegularExpression, _ s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    private func texts(_ c: ChapterCommentary) -> [(String, L10n)] {
        [("title", c.title), ("summary", c.summary), ("shortSummary", c.shortSummary ?? L10n()), ("longSummary", c.longSummary ?? L10n()),
         ("meaning", c.meaning ?? L10n()), ("fathers", c.fathers ?? L10n()), ("patterns", c.patterns ?? L10n()),
         ("themes", L10n(en: (c.themes?.en ?? []).joined(separator: "\n"), nl: (c.themes?.nl ?? []).joined(separator: "\n")))]
    }

    /** Every chapter with commentary, as (book, raw commentary). */
    private lazy var chapters: [(String, ChapterCommentary)] = content.books.flatMap { b -> [(String, ChapterCommentary)] in
        guard let data = ContentFiles.data("content/commentary/\(b.id).json"),
              let file = try? JSONDecoder().decode(BookCommentary.self, from: data) else { return [] }
        return file.chapters.map { (b.id, $0) }
    }

    func testFiltersLoad() {
        XCTAssertEqual(filters.sharedUntilYear, 451)
        XCTAssertGreaterThan(filters.sentences.count, 100)
        XCTAssertGreaterThan(filters.writers.count, 20)
    }

    func testEveryFilteredSentenceExistsInItsField() {
        for s in filters.sentences {
            let parts = s.ref.split(separator: ".")
            let raw = chapter(String(parts[0]), Int(parts[1])!)
            guard let field = texts(raw).first(where: { $0.0 == s.field })?.1 else { return XCTFail("\(s.ref) \(s.field)") }
            XCTAssertTrue(!s.en.isEmpty || !s.nl.isEmpty, s.ref)
            XCTAssertTrue(s.en.isEmpty || field.en.contains(s.en), "\(s.ref) en: \(s.en)")
            XCTAssertTrue(s.nl.isEmpty || field.nl.contains(s.nl), "\(s.ref) nl: \(s.nl)")
            XCTAssertFalse(s.hide.isEmpty, s.ref)
        }
    }

    /** Every field, per tradition and language: no writer that tradition does not receive (the build's own list). */
    func testNoTraditionMeetsAWriterItDoesNotReceive() throws {
        var leaks: [String] = []
        for t in Tradition.allCases {
            let code = TraditionView.code(t)
            let foreign = try filters.writers.filter { !$0.traditions.contains(code) }.map { w in
                (w.name, try (w.en ?? []).map { try NSRegularExpression(pattern: $0) }, try (w.nl ?? []).map { try NSRegularExpression(pattern: $0) })
            }
            for (book, raw) in chapters {
                for (field, l) in texts(TraditionView.apply(filters, "\(book).\(raw.chapter)", raw, t)) {
                    for (name, en, nl) in foreign {
                        if en.contains(where: { matches($0, l.en) }) { leaks.append("\(t) \(book) \(raw.chapter) \(field) en \(name)") }
                        if nl.contains(where: { matches($0, l.nl) }) { leaks.append("\(t) \(book) \(raw.chapter) \(field) nl \(name)") }
                    }
                }
            }
        }
        XCTAssertTrue(leaks.isEmpty, leaks.prefix(10).joined(separator: "\n"))
    }

    func testOrientalViewHasNoLaterCouncilsOrTwoNatures() {
        for (book, raw) in chapters {
            let c = TraditionView.apply(filters, "\(book).\(raw.chapter)", raw, oo)
            for l in [c.summary, c.shortSummary, c.longSummary, c.meaning, c.fathers, c.patterns].compactMap({ $0 }) {
                XCTAssertFalse(matches(ooTerms, l.en), "\(book) \(raw.chapter)")
                XCTAssertFalse(matches(ooTerms, l.nl), "\(book) \(raw.chapter) nl")
            }
        }
    }

    func testIconSentencesHideOnlyTheCouncil() {
        let raw = chapter("DEU", 4)
        XCTAssertEqual(raw.fathers, TraditionView.apply(filters, "DEU.4", raw, eo).fathers)
        XCTAssertEqual(raw.fathers, TraditionView.apply(filters, "DEU.4", raw, ca).fathers)
        let o = TraditionView.apply(filters, "DEU.4", raw, oo).fathers ?? L10n()
        XCTAssertTrue(o.en.contains("He can be depicted in icons") && !o.en.contains("Seventh"))
        XCTAssertTrue(o.nl.contains("in iconen kan worden afgebeeld") && !o.nl.contains("Zevende"))
        let kings = TraditionView.apply(filters, "2KI.18", chapter("2KI", 18), oo).fathers ?? L10n()
        XCTAssertTrue(kings.en.contains("never worshipped in themselves") && !kings.en.contains("Seventh"))
        let rev = TraditionView.apply(filters, "REV.6", chapter("REV", 6), oo).fathers ?? L10n()
        XCTAssertTrue(rev.nl.contains("doet denken aan de zielen") && !rev.nl.contains("Zevende"))
    }

    func testThirdJohnHidesOnlyTheChalcedonCanon() {
        let o = TraditionView.apply(filters, "3JN.1", chapter("3JN", 1), oo).fathers ?? L10n()
        XCTAssertTrue(o.en.contains("The Apostolic Canons (33) later require") && !o.en.contains("Chalcedon"))
        XCTAssertTrue(o.nl.contains("De Apostolische Canons (33) eisen later") && !o.nl.contains("Chalcedon"))
    }

    func testPalamasAndTheUncreatedLightStayByzantine() {
        for (b, n) in [("MAT", 17), ("PSA", 104)] {
            let raw = chapter(b, n)
            XCTAssertEqual(raw.fathers, TraditionView.apply(filters, "\(b).\(n)", raw, eo).fathers)
            XCTAssertLessThan((TraditionView.apply(filters, "\(b).\(n)", raw, ca).fathers?.en ?? "").count, (raw.fathers?.en ?? "").count)
        }
        XCTAssertTrue((chapter("PSA", 104).fathers?.en ?? "").contains("In the Byzantine tradition the light"))
    }

    func testRemovingASentenceKeepsTheRestTidy() {
        XCTAssertEqual(TraditionView.remove("One. Two. Three.", "Two."), "One. Three.")
        XCTAssertEqual(TraditionView.remove("One.\n\nTwo.\n\nThree.", "Two."), "One.\n\nThree.")
        XCTAssertEqual(TraditionView.remove("Unchanged.", "Missing."), "Unchanged.")
        XCTAssertEqual(TraditionView.remove("One. Two.", ""), "One. Two.")
    }

    func testFathersFollowTheirChurch() {
        let all = Set(TraditionView.all)
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Cyril of Alexandria", 444), all)
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Leo the Great", 461), [eo, ca])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Severus of Antioch", 538), [oo])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Theodoret of Cyrus", 457), [eo, ca])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Rabanus Maurus", 856), [ca])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Symeon the New Theologian", 1022), [eo])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Isaac of Nineveh", 700), all)
    }

    func testUnsourcedQuotesAreHiddenAndCatenaMarked() {
        for t in Tradition.allCases {
            XCTAssertFalse(TraditionView.sees(filters, quote("Augustine of Hippo", 430, source: ""), t))
            XCTAssertTrue(TraditionView.sees(filters, quote("Augustine of Hippo", 430), t))
        }
        XCTAssertEqual(filters.catenaSource, FatherQuote.catenaSource)
        XCTAssertTrue(quote("Bede", 735, source: filters.catenaSource).viaCatena)
        XCTAssertFalse(quote("Bede", 735).viaCatena)
    }

    func testOtherChurchesShowSharedContentOnceUnderBothNames() {
        let raw = chapter("DEU", 4)
        let quotes = [quote("Athanasius of Alexandria", 373), quote("John Damascene", 749), quote("Severus of Antioch", 538)]
        let others = TraditionView.others(filters, "DEU.4", raw: raw, quotes: quotes, oo)
        guard let both = others.first(where: { $0.traditions == [eo, ca] }) else { return XCTFail("No shared group") }
        XCTAssertTrue(both.sentences.contains { $0.en.hasPrefix("The Seventh Ecumenical Council taught") })
        XCTAssertEqual(both.quotes.map(\.father), ["John Damascene"])
        for v in others where v.traditions.count == 1 {
            XCTAssertFalse(v.sentences.contains { both.sentences.contains($0) })
            XCTAssertFalse(v.quotes.contains { $0.father == "John Damascene" })
        }
        let forEo = TraditionView.others(filters, "DEU.4", raw: raw, quotes: quotes, eo)
        XCTAssertEqual(forEo.first { $0.traditions == [oo] }?.quotes.map(\.father), ["Severus of Antioch"])
        XCTAssertFalse(forEo.contains { $0.quotes.contains { $0.father == "Athanasius of Alexandria" } })
    }

    func testPalamasShowsForOthersUnderTheEasternOrthodoxAlone() {
        let others = TraditionView.others(filters, "MAT.17", raw: chapter("MAT", 17), quotes: [], ca)
        XCTAssertTrue(others.first { $0.traditions == [eo] }?.sentences.contains { $0.en.contains("Palamas") } == true)
    }

    func testOtherChurchesHiddenWhenNothingDiffers() {
        XCTAssertTrue(TraditionView.others(filters, "XXX.1", raw: plain(), quotes: [quote("Augustine of Hippo", 430)], eo).isEmpty)
        let same = L10n(en: "Same", nl: "Zelfde")
        XCTAssertTrue(TraditionView.others(filters, "XXX.1", raw: plain(liturgy: TraditionL10n(eo: same, oo: same, ca: same)), quotes: [], ca).isEmpty)
        let byz = L10n(en: "Byz", nl: "Byz")
        let shared = plain(liturgy: TraditionL10n(eo: byz, oo: L10n(en: "Copt", nl: "Kopt"), ca: byz))
        XCTAssertEqual(TraditionView.others(filters, "XXX.1", raw: shared, quotes: [], oo).map(\.traditions), [[eo, ca]])
    }

    func testHiddenNotesFollowTheirTradition() {
        let f = TraditionFilters(fathers: filters.fathers, sentences: filters.sentences,
                                 notes: [HiddenNote(ref: "XXX.1", father: "John Chrysostom", verseFrom: 3, hide: ["oo"])])
        let n = FatherNote(father: "John Chrysostom", work: "Homily", date: "c. 390", verseFrom: 3, verseTo: 4, note: "note", source: "src")
        XCTAssertFalse(TraditionView.seesNote(f, "XXX.1", n, oo))
        XCTAssertTrue(TraditionView.seesNote(f, "XXX.1", n, eo))
        XCTAssertTrue(TraditionView.seesNote(f, "XXX.2", n, oo))
        XCTAssertEqual(TraditionView.others(f, "XXX.1", raw: nil, quotes: [], oo, notes: [n]).map(\.traditions), [[eo, ca]])
    }

    func testThinChapterGetsTheNeutralLine() {
        let raw = plain()
        let later = [quote("Bede", 735)]
        XCTAssertTrue(TraditionView.thin(raw: raw, mine: raw, allQuotes: later, myQuotes: [], notes: 0))
        XCTAssertFalse(TraditionView.thin(raw: raw, mine: raw, allQuotes: later, myQuotes: later, notes: 0))
        XCTAssertFalse(TraditionView.thin(raw: raw, mine: raw, allQuotes: [], myQuotes: [], notes: 0))
    }
}
