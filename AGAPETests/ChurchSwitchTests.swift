import XCTest
@testable import AGAPE

/**
 * A Church switch, as on Android (ChurchSwitchTest): the new Church's prayer book is read off the main thread before
 * the switch, each Church keeps its own, and asking for one Church never gives another Church's book.
 */
final class ChurchSwitchTests: XCTestCase {
    func testEachChurchGetsItsOwnPrayerBookAndNeverAnothers() async {
        let content = ContentRepository()
        for t in Tradition.allCases { XCTAssertNil(content.loadedPrayerBook(t)) }
        for t in Tradition.allCases {
            await content.preloadPrayerBook(t)
            XCTAssertEqual(content.loadedPrayerBook(t)?.tradition, t, "\(t)")
        }
        // Switching back and forth (in any order) always gives the asked Church's book, from memory.
        for t in Tradition.allCases.reversed() + Tradition.allCases {
            XCTAssertEqual(content.prayerBook(t)?.tradition, t, "\(t)")
            XCTAssertEqual(content.loadedPrayerBook(t)?.tradition, t, "\(t)")
        }
    }

    func testABookNotReadYetIsNotReplacedByAnotherChurchs() async {
        let content = ContentRepository()
        await content.preloadPrayerBook(.easternOrthodox)
        // The Catholic book has not been read: there is nothing to show yet, never the Orthodox one instead.
        XCTAssertNil(content.loadedPrayerBook(.catholic))
        XCTAssertEqual(content.prayerBook(.catholic)?.tradition, .catholic)
    }
}
