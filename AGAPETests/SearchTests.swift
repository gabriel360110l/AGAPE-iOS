import XCTest
@testable import AGAPE

/** Search looks in everything the app holds, and shows a Church only what is its own (SearchEngine.kt). */
@MainActor
final class SearchTests: XCTestCase {
    private let content = ContentRepository()
    private let bible = BibleRepository()

    private func find(_ query: String, _ tradition: Tradition = .easternOrthodox, _ language: AppLanguage = .english,
                      scope: BibleScope = .whole, wholeWord: Bool = false) async -> [SearchHit] {
        await SearchEngine.run(content, bible, query: query, language: language, tradition: tradition, scope: scope, wholeWord: wholeWord)
    }

    /** The verses found, each with its book, in the order they are shown. */
    private func verses(_ hits: [SearchHit]) -> [(book: String, text: String)] {
        hits.compactMap { hit in
            guard hit.kind == .bible, case let .verse(book, _, verse) = hit.target, verse > 0 else { return nil }
            return (book, hit.subtitle)
        }
    }

    private func books(_ hits: [SearchHit]) -> [String] { verses(hits).map(\.book) }

    func testAPassageComesFirstHoweverItIsTyped() async {
        for query in ["Matteus 5", "mattheüs 5", "mat 5"] {
            let first = await find(query, .catholic, .dutch).first
            XCTAssertEqual(first?.target, .verse(book: "MAT", chapter: 5, verse: 0), query)
        }
        let verse = await find("1 korintiers 13:4", .easternOrthodox, .dutch).first
        XCTAssertEqual(verse?.target, .verse(book: "1CO", chapter: 13, verse: 4))
    }

    func testTheGospelsComeBeforeTheRestOfTheBible() async throws {
        let found = books(await find("shepherd"))
        let gospels = found.prefix { BookMatch.gospels.contains($0) }
        XCTAssertFalse(gospels.isEmpty)
        let rest = found.dropFirst(gospels.count)
        XCTAssertFalse(rest.contains { BookMatch.gospels.contains($0) })
        let canon = content.canon(.easternOrthodox, .english).map(\.id)
        let places = try rest.map { try XCTUnwrap(canon.firstIndex(of: $0), $0) }
        XCTAssertEqual(places, places.sorted())
    }

    func testCatholicsFindNoPsalm151() async {
        // Its first verse: "I was small among my brothers, and youngest in my father's house."
        for tradition in Tradition.allCases {
            let found = books(await find("small among my brothers", tradition))
            XCTAssertEqual(found, tradition == .catholic ? [] : ["PSA"], "\(tradition)")
        }
    }

    func testOnlyInAPartOfTheBible() async {
        let psalms = books(await find("shepherd", scope: .psalms))
        XCTAssertFalse(psalms.isEmpty)
        XCTAssertEqual(Set(psalms), ["PSA"])
        let apostles = books(await find("shepherd", scope: .nt))
        XCTAssertTrue(apostles.contains("MAT") && !apostles.contains("PSA"))
    }

    func testWholeWords() async {
        let ark = #"\bark\b"#
        let whole = verses(await find("ark", wholeWord: true)), any = verses(await find("ark"))
        XCTAssertFalse(whole.isEmpty)
        XCTAssertTrue(whole.allSatisfy { fold($0.text).range(of: ark, options: .regularExpression) != nil })
        // Without it, "dark" and "mark" count as well.
        XCTAssertTrue(any.contains { fold($0.text).range(of: ark, options: .regularExpression) == nil })
    }

    func testPrayersCouncilsSaintsAndPlansAreFoundToo() async {
        let kinds = Set(await find("Nicea", .orientalOrthodox, .dutch).map(\.kind))
        XCTAssertTrue(kinds.contains(.church), "\(kinds)")
        let vespers = await find("vespers", .easternOrthodox, .dutch)
        XCTAssertTrue(vespers.contains { $0.target == .hour("vespers") })
        let nicholas = await find("Nicolaas", .catholic, .dutch)
        XCTAssertTrue(nicholas.contains { $0.kind == .saints })
    }
}
