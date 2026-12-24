import XCTest
@testable import AGAPE

/** Psalm 151 is chapter 151 of the Psalms now (Psalm151Test.kt). */
final class Psalm151Tests: XCTestCase {
    func testTheOldBookMovesToPsalms151() {
        XCTAssertEqual(Psalm151.book("PS2"), "PSA")
        XCTAssertEqual(Psalm151.chapter("PS2", 1), 151)
        XCTAssertEqual(Psalm151.book("GEN"), "GEN")
        XCTAssertEqual(Psalm151.chapter("PSA", 23), 23)
    }

    func testRefsAreRewritten() {
        XCTAssertEqual(Psalm151.ref("PS2.1"), "PSA.151")
        XCTAssertEqual(Psalm151.ref("PS2.1.4"), "PSA.151.4")
        XCTAssertEqual(Psalm151.ref("chapter:PS2.1"), "chapter:PSA.151")
        XCTAssertEqual(Psalm151.ref("book:PS2"), "book:PS2")
        XCTAssertEqual(Psalm151.ref("JHN.3.16"), "JHN.3.16")
    }

    func testTheAccountCopyIsMoved() {
        var r = ProgressStore.Remote()
        r.chaptersRead = [.init(book: "PS2", chapter: 1, readAt: 1)]
        r.bookmarks = [.init(book: "PS2", chapter: 1, verse: 3, createdAt: 1)]
        r.quizResults = [.init(key: "chapter:PS2.1", score: 3, total: 3, passed: true, at: 1)]
        let m = Psalm151.migrate(r)
        XCTAssertEqual(m.chaptersRead.first?.book, "PSA")
        XCTAssertEqual(m.chaptersRead.first?.chapter, 151)
        XCTAssertEqual(m.bookmarks.first?.chapter, 151)
        XCTAssertEqual(m.quizResults.first?.key, "chapter:PSA.151")
    }

    func testCatholicsReadOneHundredFiftyPsalmsTheOrthodoxOneHundredFiftyOne() throws {
        let content = ContentRepository()
        XCTAssertNil(content.book("PS2"))
        let psalms = try XCTUnwrap(content.book("PSA"))
        XCTAssertEqual(psalms.chapterCount(.english, .catholic), 150)
        XCTAssertEqual(psalms.chapterCount(.english, .easternOrthodox), 151)
        XCTAssertEqual(psalms.chapterCount(.dutch, .orientalOrthodox), 151)
        XCTAssertEqual(content.canon(.catholic, .english).first { $0.id == "PSA" }?.chapterCount(.english), 150)
    }
}
