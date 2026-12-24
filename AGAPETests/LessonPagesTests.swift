import XCTest
@testable import AGAPE

/**
 * LessonPagesContentTest.kt: the explaining pages of the Church section. Each opens with "In short" and says the same in
 * both languages.
 */
final class LessonPagesTests: XCTestCase {
    private func read<T: Decodable>(_ name: String, as type: T.Type) throws -> T {
        try JSONDecoder().decode(T.self, from: XCTUnwrap(ContentFiles.data("content/\(name)"), name))
    }

    /** Written in both languages; `listed` texts are subtitles in a list as well, where bold marks would show as stars. */
    private func check(_ place: String, _ text: L10n?, listed: Bool = false) {
        for words in [text?.en ?? "", text?.nl ?? ""] {
            XCTAssertFalse(words.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(place) is empty")
            let shown = listed ? words : BoldMarks.split(words).map(\.words).joined()
            XCTAssertFalse(shown.contains("*"), "\(place): \(words)")
        }
    }

    /** The same paragraphs in both languages, so points and numbered steps line up. */
    private func check(_ place: String, _ lines: L10nLines?) {
        let en = lines?.en ?? [], nl = lines?.nl ?? []
        XCTAssertFalse(en.isEmpty, "\(place) is empty")
        XCTAssertEqual(en.map { LessonMark.split($0).mark }, nl.map { LessonMark.split($0).mark }, place)
        for (a, b) in zip(en, nl) { check(place, L10n(en: a, nl: b)) }
    }

    func testEveryArticleIsWrittenInCardsAndStartsInShort() throws {
        let articles = try read("church.json", as: ChurchFile.self).articles
        XCTAssertEqual(articles.count, 42)
        for a in articles {
            let parts = a.parts ?? []
            XCTAssertEqual(parts.first?.title.en, "In short", a.id)
            XCTAssertEqual(parts.first?.title.nl, "In het kort", a.id)
            XCTAssertTrue((a.body?.en ?? []).isEmpty && (a.body?.nl ?? []).isEmpty, "\(a.id) has text outside its cards")
            check("\(a.id) summary", a.summary, listed: true)
            for part in parts {
                check("\(a.id) heading", part.title, listed: true)
                check("\(a.id) \(part.title.en)", part.body)
            }
        }
    }

    func testEveryCouncilStartsWithItsQuestionAndAnswer() throws {
        let councils = try read("councils.json", as: [Council].self)
        XCTAssertEqual(councils.count, 28)
        for c in councils {
            XCTAssertTrue(c.heresy?.en.hasSuffix("?") == true && c.heresy?.nl.hasSuffix("?") == true, "\(c.id) asks nothing")
            for text in [c.name, c.summary, c.heresy, c.place] { check(c.id, text, listed: true) }
            check("\(c.id) answer", c.answer)
            check("\(c.id) why it matters", c.whyItMatters)
            XCTAssertEqual(c.keyFigures?.count, c.keyFiguresNl?.count, "\(c.id) key figures in Dutch")
            check("\(c.id) background", c.background)
            check("\(c.id) events", c.events)
            check("\(c.id) outcome", c.outcome)
        }
    }

    func testEveryFatherStartsWithWhoHeWasAndWhatYouCanLearn() throws {
        let fathers = try read("church.json", as: ChurchFile.self).fathers
        XCTAssertEqual(fathers.count, 31)
        for f in fathers {
            check("\(f.id) summary", f.summary, listed: true)
            check("\(f.id) lesson", f.lesson)
            check("\(f.id) life", f.life)
            check("\(f.id) teaching", f.teaching)
            // A quotation always says where it stands.
            if f.quote != nil { check("\(f.id) quote source", f.quoteSource) }
        }
    }

    func testEveryChurchLeaderIsNamedInBothLanguages() throws {
        let leaders = try read("church.json", as: ChurchFile.self).leaders ?? []
        XCTAssertEqual(Set(leaders.map(\.tradition)), Set(Tradition.allCases))
        for l in leaders {
            for text in [l.church, l.title, l.current] { check(l.church.en, text, listed: true) }
            let en = l.current.en.split(separator: "\n").count, nl = l.current.nl.split(separator: "\n").count
            XCTAssertEqual(en, nl, "\(l.church.en): one name to a line")
            XCTAssertTrue(l.wiki.en.hasPrefix("https://en.wikipedia.org/wiki/"), l.wiki.en)
            XCTAssertTrue(l.wiki.nl.hasPrefix("https://nl.wikipedia.org/wiki/"), l.wiki.nl)
            for n in l.notable ?? [] { for text in [n.name, n.note] { check(n.name.en, text, listed: true) } }
        }
    }

    func testYearsAreWrittenAsTheReaderWritesThem() {
        XCTAssertEqual(yearsLabel("c. 347–407", .english), "c. 347–407")
        XCTAssertEqual(yearsLabel("c. 347–407", .dutch), "ca. 347–407")
    }

    func testBoldWordsAndMarksAreTakenFromTheText() {
        XCTAssertEqual(BoldMarks.split("**Your work:** you never learn."),
                       [.init(words: "Your work:", bold: true), .init(words: " you never learn.", bold: false)])
        XCTAssertEqual(BoldMarks.split("a **b** c **d**").filter(\.bold).map(\.words), ["b", "d"])
        XCTAssertEqual(BoldMarks.split("2 ** 3"), [.init(words: "2 ** 3", bold: false)])
        XCTAssertEqual(BoldMarks.plain("a **b** c"), "a b c")
        XCTAssertEqual(LessonMark.split("- one").mark, .point)
        XCTAssertEqual(LessonMark.split("- one").words, "one")
        XCTAssertEqual(LessonMark.split("12. twelve").mark, .step(12))
        XCTAssertEqual(LessonMark.split("12. twelve").words, "twelve")
        XCTAssertNil(LessonMark.split("325 bishops met").mark)
    }

    func testAKeyFigureWithAPageLeadsToIt() throws {
        let content = ContentRepository()
        XCTAssertEqual(content.father(named: "Athanasius (then a deacon)")?.id, "athanasius")
        XCTAssertEqual(content.father(named: "Pope Leo I")?.id, "leo")
        XCTAssertNil(content.father(named: "Arius"))
        let nicaea = try XCTUnwrap(content.council("nicaea-1") ?? content.everyCouncil.first)
        XCTAssertTrue(content.fathers(of: nicaea).contains { $0.id == "athanasius" })
    }

    func testTheThreeChurchTilesHaveTheirPainting() {
        for name in ["councils", "fathers", "saints"] {
            XCTAssertGreaterThan(ContentFiles.data("church_art/\(name).jpg")?.count ?? 0, 10_000, name)
        }
    }
}
