import XCTest
@testable import AGAPE

/** TraditionViewTest.kt (Android #264): each Church reads its own commentary and Fathers; EO, OO and CA stay separate. */
final class TraditionViewTests: XCTestCase {
    private let eo = Tradition.easternOrthodox
    private let oo = Tradition.orientalOrthodox
    private let ca = Tradition.catholic

    private let filters: TraditionFilters = {
        let data = ContentFiles.data("content/tradition_filters.json")
        return (data.flatMap { try? JSONDecoder().decode(TraditionFilters.self, from: $0) }) ?? TraditionFilters()
    }()

    private let books: [BookCommentary] = {
        let dir = ContentFiles.url("content/commentary")
        let files = ((try? FileManager.default.contentsOfDirectory(atPath: dir?.path ?? "")) ?? []).filter { $0.hasSuffix(".json") }.sorted()
        return files.compactMap { name in
            dir.flatMap { try? Data(contentsOf: $0.appendingPathComponent(name)) }.flatMap { try? JSONDecoder().decode(BookCommentary.self, from: $0) }
        }
    }()

    private func chapter(_ book: String, _ n: Int) -> ChapterCommentary {
        books.first { $0.book == book }!.chapters.first { $0.chapter == n }!
    }

    private func quote(_ father: String, _ year: Int, source: String = "Some work") -> FatherQuote {
        FatherQuote(book: "DEU", chapter: 4, verse: 1, verseEnd: 1, father: father, year: year, source: source, text: "text")
    }

    /** Terms OO readers must not meet: Chalcedon, the later councils, two-natures formulas (EN and NL). */
    private let ooTerms = try! NSRegularExpression(
        pattern: "Chalcedon|Fourth Ecumenical|Fifth Ecumenical|Sixth Ecumenical|Seventh Ecumenical|Nicaea II|Nicea II|Nicaea \\(787\\)|"
            + "two natures|two wills|dyophysit|Vierde Oecumenisch|Zesde Oecumenisch|Zevende Oecumenisch|twee naturen|twee willen",
        options: .caseInsensitive)

    private func has(_ re: NSRegularExpression, _ s: String) -> Bool {
        re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)) != nil
    }

    private func texts(_ c: ChapterCommentary) -> [(String, L10n)] {
        let none = L10n()
        return [
            ("title", c.title), ("summary", c.summary), ("shortSummary", c.shortSummary ?? none), ("longSummary", c.longSummary ?? none),
            ("meaning", c.meaning ?? none), ("fathers", c.fathers ?? none), ("patterns", c.patterns ?? none),
            ("themes", L10n(en: (c.themes?.en ?? []).joined(separator: "\n"), nl: (c.themes?.nl ?? []).joined(separator: "\n"))),
        ]
    }

    func testTheFiltersAndTheCommentaryAreBundled() {
        XCTAssertGreaterThan(books.count, 60)
        XCTAssertGreaterThan(filters.sentences.count, 100)
        XCTAssertGreaterThan(filters.writers.count, 20)
        XCTAssertEqual(filters.catenaSource, "Catena Aurea by Aquinas")
    }

    func testEveryFilteredSentenceExistsInItsField() {
        for s in filters.sentences {
            let parts = s.ref.split(separator: ".")
            let field = texts(chapter(String(parts[0]), Int(parts[1])!)).first { $0.0 == s.field }!.1
            XCTAssertTrue(!s.en.isEmpty || !s.nl.isEmpty, "\(s.ref) \(s.field)")
            XCTAssertTrue(s.en.isEmpty || field.en.contains(s.en), "\(s.ref) en: \(s.en)")
            XCTAssertTrue(s.nl.isEmpty || field.nl.contains(s.nl), "\(s.ref) nl: \(s.nl)")
            XCTAssertTrue(!s.reason.trimmingCharacters(in: .whitespaces).isEmpty && !s.hide.isEmpty, s.ref)
        }
    }

    /** Every field, per tradition and language: no writer that tradition does not receive (the build's own list). */
    func testNoTraditionMeetsAWriterItDoesNotReceive() throws {
        var leaks: [String] = []
        for t in Tradition.allCases {
            let foreign = filters.writers.filter { !$0.traditions.contains(TraditionView.code(t)) }
            let compiled = try foreign.map { w in
                (w, try w.en.map { try NSRegularExpression(pattern: $0) }, try w.nl.map { try NSRegularExpression(pattern: $0) })
            }
            for book in books {
                for raw in book.chapters {
                    for (field, l) in texts(TraditionView.apply(filters, "\(book.book).\(raw.chapter)", raw, t)) {
                        for (w, en, nl) in compiled {
                            if en.contains(where: { has($0, l.en) }) { leaks.append("\(t) \(book.book) \(raw.chapter) \(field) en \(w.name)") }
                            if nl.contains(where: { has($0, l.nl) }) { leaks.append("\(t) \(book.book) \(raw.chapter) \(field) nl \(w.name)") }
                        }
                    }
                }
            }
        }
        XCTAssertTrue(leaks.isEmpty, leaks.prefix(10).joined(separator: "\n"))
    }

    func testWriterListMatchesTheFatherPolicy() {
        let byName = Dictionary(uniqueKeysWithValues: filters.writers.map { ($0.name, $0) })
        XCTAssertEqual(byName["Theodoret of Cyrus"]?.traditions, ["eo", "ca"])
        XCTAssertEqual(byName["Philoxenus of Mabbug"]?.traditions, ["oo"])
        XCTAssertEqual(byName["Jacob of Serugh"]?.traditions, ["oo"])
        XCTAssertEqual(byName["Gregory Palamas"]?.traditions, ["eo"])
        for name in ["Leo the Great", "Maximus the Confessor", "John Damascene", "Gregory the Dialogist", "Bede", "Andreas of Caesarea"] {
            XCTAssertEqual(byName[name]?.traditions, ["eo", "ca"], name)
        }
    }

    func testOrientalViewHasNoLaterCouncilsOrTwoNatures() {
        for book in books {
            for raw in book.chapters {
                let c = TraditionView.apply(filters, "\(book.book).\(raw.chapter)", raw, oo)
                for l in [c.summary, c.shortSummary, c.longSummary, c.meaning, c.fathers, c.patterns].compactMap({ $0 }) {
                    XCTAssertFalse(has(ooTerms, l.en), "\(book.book) \(raw.chapter)")
                    XCTAssertFalse(has(ooTerms, l.nl), "\(book.book) \(raw.chapter) nl")
                }
            }
        }
    }

    func testIconSentencesHideOnlyTheCouncil() {
        let raw = chapter("DEU", 4)
        XCTAssertEqual(raw.fathers, TraditionView.apply(filters, "DEU.4", raw, eo).fathers)
        XCTAssertEqual(raw.fathers, TraditionView.apply(filters, "DEU.4", raw, ca).fathers)
        let o = TraditionView.apply(filters, "DEU.4", raw, oo).fathers!
        XCTAssertTrue(o.en.contains("He can be depicted in icons") && !o.en.contains("Seventh"))
        XCTAssertTrue(o.nl.contains("in iconen kan worden afgebeeld") && !o.nl.contains("Zevende"))
        let kings = TraditionView.apply(filters, "2KI.18", chapter("2KI", 18), oo).fathers!
        XCTAssertTrue(kings.en.contains("never worshipped in themselves") && !kings.en.contains("Seventh"))
        let rev = TraditionView.apply(filters, "REV.6", chapter("REV", 6), oo).fathers!
        XCTAssertTrue(rev.nl.contains("doet denken aan de zielen") && !rev.nl.contains("Zevende"))
    }

    func testThirdJohnHidesOnlyTheChalcedonCanon() {
        let o = TraditionView.apply(filters, "3JN.1", chapter("3JN", 1), oo).fathers!
        XCTAssertTrue(o.en.contains("The Apostolic Canons (33) later require") && !o.en.contains("Chalcedon"))
        XCTAssertTrue(o.nl.contains("De Apostolische Canons (33) eisen later") && !o.nl.contains("Chalcedon"))
    }

    func testLeviticusTwoBirdsWithoutTheNaturesForEveryone() {
        let raw = chapter("LEV", 14).patterns!
        XCTAssertTrue(raw.en.contains("an image of Christ's death and resurrection.") && !raw.en.contains("natures"))
        XCTAssertTrue(raw.nl.contains("de dood en de opstanding van Christus.") && !raw.nl.contains("naturen"))
    }

    func testPalamasAndTheUncreatedLightStayByzantine() {
        for (b, n) in [("MAT", 17), ("PSA", 104)] {
            let raw = chapter(b, n)
            XCTAssertEqual(raw.fathers, TraditionView.apply(filters, "\(b).\(n)", raw, eo).fathers)
            XCTAssertLessThan(TraditionView.apply(filters, "\(b).\(n)", raw, ca).fathers!.en.count, raw.fathers!.en.count)
        }
        XCTAssertTrue(chapter("PSA", 104).fathers!.en.contains("In the Byzantine tradition the light"))
        XCTAssertFalse(chapter("PSA", 104).fathers!.en.contains("The Fathers saw the light as a garment"))
    }

    func testRemovingASentenceKeepsTheRestTidy() {
        XCTAssertEqual(TraditionView.remove("One. Two. Three.", "Two."), "One. Three.")
        XCTAssertEqual(TraditionView.remove("One.\n\nTwo.\n\nThree.", "Two."), "One.\n\nThree.")
        XCTAssertEqual(TraditionView.remove("Unchanged.", "Missing."), "Unchanged.")
    }

    func testRemovingAnEmptySentenceChangesNothing() {
        XCTAssertEqual(TraditionView.remove("One. Two.", ""), "One. Two.")
    }

    func testFathersFollowTheirChurch() {
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Cyril of Alexandria", 444), TraditionView.all)
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Leo the Great", 461), [eo, ca])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Severus of Antioch", 538), [oo])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Theodoret of Cyrus", 457), [eo, ca])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Rabanus Maurus", 856), [ca])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Symeon the New Theologian", 1022), [eo])
        XCTAssertEqual(TraditionView.fatherTraditions(filters, "Isaac of Nineveh", 700), TraditionView.all)
    }

    func testUnsourcedQuotesAreHiddenForEveryone() {
        for t in Tradition.allCases {
            XCTAssertFalse(TraditionView.sees(filters, quote("Augustine of Hippo", 430, source: ""), t))
            XCTAssertTrue(TraditionView.sees(filters, quote("Augustine of Hippo", 430), t))
        }
    }

    func testCatenaQuotesAreMarked() {
        XCTAssertTrue(quote("Bede", 735, source: filters.catenaSource).viaCatena)
        XCTAssertEqual(FatherQuote.catenaSource, filters.catenaSource)
        XCTAssertFalse(quote("Bede", 735).viaCatena)
    }

    func testOtherChurchesShowSharedContentOnceUnderBothNames() {
        let raw = chapter("DEU", 4)
        let quotes = [quote("Athanasius of Alexandria", 373), quote("John Damascene", 749), quote("Severus of Antioch", 538)]
        let others = TraditionView.others(filters, "DEU.4", raw, quotes, oo)
        let both = others.first { $0.traditions == [eo, ca] }!
        XCTAssertEqual(others.filter { $0.traditions == [eo, ca] }.count, 1)
        XCTAssertTrue(both.sentences.contains { $0.en.hasPrefix("The Seventh Ecumenical Council taught") })
        XCTAssertEqual(both.quotes.map(\.father), ["John Damascene"])
        // Nothing shown to both is repeated under a single Church.
        for v in others where v.traditions.count == 1 {
            XCTAssertTrue(v.sentences.allSatisfy { !both.sentences.contains($0) })
            XCTAssertTrue(v.quotes.allSatisfy { $0.father != "John Damascene" })
        }
        // The Eastern Orthodox reader meets Severus under the Oriental Orthodox name alone, never the shared Athanasius.
        let forEo = TraditionView.others(filters, "DEU.4", raw, quotes, eo)
        XCTAssertEqual(forEo.first { $0.traditions == [oo] }?.quotes.map(\.father), ["Severus of Antioch"])
        XCTAssertTrue(forEo.allSatisfy { v in !v.quotes.contains { $0.father == "Athanasius of Alexandria" } })
    }

    func testPalamasShowsForOthersUnderTheEasternOrthodoxAlone() {
        let others = TraditionView.others(filters, "MAT.17", chapter("MAT", 17), [], ca)
        XCTAssertTrue(others.first { $0.traditions == [eo] }!.sentences.contains { $0.en.contains("Palamas") })
    }

    private func plain(liturgy: TraditionL10n? = nil) -> ChapterCommentary {
        ChapterCommentary(chapter: 1, title: L10n(en: "T", nl: "T"), summary: L10n(en: "S", nl: "S"), meaning: nil, fathers: nil,
                          themes: nil, shortSummary: nil, longSummary: nil, patterns: nil, liturgy: liturgy)
    }

    func testOtherChurchesHiddenWhenNothingDiffers() {
        XCTAssertTrue(TraditionView.others(filters, "XXX.1", plain(), [quote("Augustine of Hippo", 430)], eo).isEmpty)
        let same = L10n(en: "Same", nl: "Zelfde")
        XCTAssertTrue(TraditionView.others(filters, "XXX.1", plain(liturgy: TraditionL10n(eo: same, oo: same, ca: same)), [], ca).isEmpty)
        let byz = L10n(en: "Byz", nl: "Byz")
        let shared = plain(liturgy: TraditionL10n(eo: byz, oo: L10n(en: "Copt", nl: "Kopt"), ca: byz))
        XCTAssertEqual(TraditionView.others(filters, "XXX.1", shared, [], oo).map(\.traditions), [[eo, ca]])
    }

    func testHiddenNotesFollowTheirTradition() {
        var f = filters
        f.notes = [HiddenNote(ref: "XXX.1", father: "John Chrysostom", verseFrom: 3, hide: ["oo"])]
        let n = FatherNote(father: "John Chrysostom", work: "Homily", date: "c. 390", verseFrom: 3, verseTo: 4, note: "note", source: "src")
        XCTAssertFalse(TraditionView.seesNote(f, "XXX.1", n, oo))
        XCTAssertTrue(TraditionView.seesNote(f, "XXX.1", n, eo))
        XCTAssertTrue(TraditionView.seesNote(f, "XXX.2", n, oo))
        let others = TraditionView.others(f, "XXX.1", nil, [], oo, [n])
        XCTAssertEqual(others.map(\.traditions), [[eo, ca]])
    }

    func testThinOrientalChapterGetsTheNeutralLine() {
        let raw = plain()
        let later = [quote("Bede", 735)]
        XCTAssertTrue(TraditionView.thin(raw, raw, later, [], notes: 0))
        XCTAssertFalse(TraditionView.thin(raw, raw, later, later, notes: 0))
        XCTAssertFalse(TraditionView.thin(raw, raw, [], [], notes: 0))
    }

    /** The bundled database carries the 30 father_meta rows and quotes without a source are never offered (Android #264). */
    func testTheFatherDatabaseIsTheAndroidOne() async {
        let bible = BibleRepository()
        let quotes = await bible.chapterQuotes("DEU", 4)
        XCTAssertFalse(quotes.isEmpty)
        XCTAssertTrue(quotes.allSatisfy { !$0.source.isEmpty })
        let found = await bible.searchQuotes("the", limit: 200)
        XCTAssertTrue(found.allSatisfy { !$0.source.isEmpty })
        let severus = await bible.quotes(by: "Severus of Antioch", limit: 5)
        XCTAssertTrue(severus.allSatisfy { $0.tradition == "ORIENTAL_ORTHODOX" && !$0.source.isEmpty })
    }
}
