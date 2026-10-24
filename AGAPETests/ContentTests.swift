import XCTest
@testable import AGAPE

/** The bundled content opens: books, the verse of the day, the Bible database and both string tables. */
final class ContentTests: XCTestCase {
    private let content = ContentRepository()

    func testBooksLoad() {
        XCTAssertGreaterThanOrEqual(content.books.count, 66)
        XCTAssertNotNil(content.book("JHN"))
        XCTAssertEqual(content.bookName("JHN", .english), "John")
    }

    func testVerseOfTheDayParses() {
        for tradition in Tradition.allCases {
            let date = CivilDate(2026, 10, 24).date
            let ref = content.verseOfDay(tradition, date).flatMap(Passage.parse)
            XCTAssertNotNil(ref, "\(tradition)")
            if let ref { XCTAssertNotNil(content.book(ref.book), ref.description) }
        }
    }

    func testBibleChapterOpens() async {
        let bible = BibleRepository()
        let english = await bible.chapter("JHN", 3, .english)
        let dutch = await bible.chapter("JHN", 3, .dutch)
        XCTAssertTrue(english.contains { $0.verse == 16 })
        XCTAssertTrue(dutch.contains { $0.verse == 16 })
        let text = await bible.passageText(Passage("JHN", 3, 16), .english)
        XCTAssertTrue(text.contains("God"), text)
    }

    func testStringsInBothLanguages() {
        for key in ["home_saint", "tradition_eo", "settings_notifications"] {
            XCTAssertNotEqual(L(key, .english), key)
            XCTAssertNotEqual(L(key, .dutch), key)
        }
    }

    func testSaintOfTheDay() {
        let saints = SaintsRepository(content: content)
        for tradition in Tradition.allCases {
            XCTAssertNotNil(saints.forDate(tradition, .english, CivilDate(2026, 12, 25)), "\(tradition)")
        }
    }
}
