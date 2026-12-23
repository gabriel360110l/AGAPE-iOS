import XCTest
@testable import AGAPE

/** StrugglesContentTest.kt: every page complete, in both languages, with a way out and a prayer; and to be found in Search. */
final class StrugglesTests: XCTestCase {
    private let content = ContentRepository()
    private var pages: [Struggle] { content.struggles }

    func testTheSevenSinsComeFirst() {
        XCTAssertEqual(pages.prefix(7).map(\.id), ["pride", "greed", "lust", "envy", "gluttony", "anger", "sloth"])
        XCTAssertTrue(pages.prefix(7).allSatisfy { $0.kind == .SIN })
        XCTAssertTrue(pages.dropFirst(7).allSatisfy { $0.kind == .STRUGGLE })
        XCTAssertEqual(Set(pages.map(\.id)).count, pages.count)
    }

    func testEveryPageHasAllCardsInOrder() {
        let order: [StrugglePartKind] = [.WHAT, .LIFE, .GROWS, .COST, .BIBLE, .FREE, .HELP, .PRAYER]
        for p in pages {
            let kinds = p.parts.map(\.kind)
            XCTAssertEqual(kinds, order.filter { $0 != .HELP || kinds.contains(.HELP) }, p.id)
            for part in p.parts {
                XCTAssertFalse(part.body.en.isEmpty, "\(p.id) \(part.kind)")
                XCTAssertEqual(part.body.en.count, part.body.nl.count, "\(p.id) \(part.kind)")
                XCTAssertNotEqual(L(part.kind.titleKey, .dutch), part.kind.titleKey)
            }
            for verse in p.verses { XCTAssertNotNil(Passage.parse(verse), "\(p.id) \(verse)") }
        }
    }

    /** Fear, low spirits, shame and wrath can be urgent: their pages must always show where to find help. */
    func testUrgentPagesShowAHelpline() throws {
        for id in ["anxiety", "depression", "shame", "anger"] {
            let page = try XCTUnwrap(content.struggle(id), id)
            XCTAssertTrue(page.parts.contains { $0.kind == .HELP }, id)
            let links = page.links?[.dutch] ?? []
            XCTAssertFalse(links.isEmpty, id)
            for link in links { XCTAssertNotNil(URL(string: link.url), link.url) }
        }
        for id in ["anxiety", "depression"] { XCTAssertFalse((content.struggle(id)?.links?[.english] ?? []).isEmpty, id) }
    }

    func testMarksAreNeverShownAsStars() {
        for line in pages.flatMap(\.parts).flatMap({ $0.body.en + $0.body.nl }) {
            XCTAssertFalse(BoldMarks.split(line).contains { $0.words.contains("*") }, line)
        }
    }

    func testSearchFindsAStruggleUnderPrayersInEitherLanguage() {
        let docs = SearchIndex.docs(content, .easternOrthodox, .dutch)
        let struggles = docs.filter { if case .struggle = $0.hit.target { true } else { false } }
        XCTAssertEqual(struggles.count, pages.count)
        XCTAssertTrue(struggles.allSatisfy { $0.hit.kind == .prayers })
        // In Dutch, and by its English name too, without accents or capitals.
        let pride = struggles.filter { $0.hit.target == .struggle("pride") }
        XCTAssertEqual(pride.count, 1)
        XCTAssertTrue(pride.allSatisfy { $0.text.contains("hoogmoed") && $0.text.contains("pride") })
        XCTAssertFalse(docs.contains { $0.text.contains("**") })
    }

    func testSearchFindsACouncilByTheDutchNameOfItsFigures() throws {
        let nicaea = try XCTUnwrap(content.council("nicaea-1"))
        let dutch = try XCTUnwrap(zip(nicaea.keyFigures ?? [], nicaea.keyFiguresNl ?? []).first { $0 != $1 }?.1)
        let docs = SearchIndex.docs(content, .catholic, .dutch)
        let wanted = fold(dutch)
        XCTAssertTrue(docs.contains { $0.hit.target == .council("nicaea-1") && $0.text.contains(wanted) }, dutch)
    }
}
