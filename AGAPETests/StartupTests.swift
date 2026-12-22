import XCTest
@testable import AGAPE

/** A quick start: one prayer book per Church, progress read off the main thread. */
final class StartupTests: XCTestCase {
    func testOnlyTheChosenChurchsPrayerBookIsRead() async {
        let content = ContentRepository()
        XCTAssertTrue(content.loadedPrayerBookTraditions.isEmpty)
        await content.preloadPrayerBook(.orientalOrthodox)
        XCTAssertEqual(content.loadedPrayerBookTraditions, [.orientalOrthodox])
        XCTAssertNil(content.loadedPrayerBook(.easternOrthodox))
        XCTAssertNil(content.loadedPrayerBook(.catholic))
    }

    func testEachChurchGetsItsOwnBookAndSwitchingBackIsCached() async {
        let content = ContentRepository()
        for tradition in Tradition.allCases {
            await content.preloadPrayerBook(tradition)
            let book = content.loadedPrayerBook(tradition)
            XCTAssertNotNil(book, "\(tradition)")
            XCTAssertEqual(book?.tradition, tradition)
            XCTAssertFalse(book?.hours.isEmpty ?? true, "\(tradition)")
        }
        XCTAssertEqual(content.loadedPrayerBookTraditions, Set(Tradition.allCases))
        // Back to the first Church: already in memory, nothing is read again.
        let first = content.loadedPrayerBook(.easternOrthodox)
        await content.preloadPrayerBook(.easternOrthodox)
        XCTAssertEqual(content.loadedPrayerBook(.easternOrthodox)?.hours.map(\.id), first?.hours.map(\.id))
    }

    func testAPrayerEntryStillReadsItsBookWhenAskedDirectly() {
        let content = ContentRepository()
        let book = content.prayerBook(.catholic)
        XCTAssertNotNil(book)
        let id = book?.hours.first?.id ?? ""
        XCTAssertEqual(content.prayerEntry(.catholic, id)?.id, id)
    }

    @MainActor
    func testProgressIsReadInTheBackgroundAndAChangeBeforeThatIsKept() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }

        let first = ProgressStore(file: file)
        await first.load()
        first.markChapterRead("JHN", 3)

        // A new start: nothing is read in init.
        let later = ProgressStore(file: file)
        XCTAssertFalse(later.isLoaded)
        XCTAssertEqual(later.chaptersRead, 0)
        await later.load()
        XCTAssertTrue(later.isLoaded)
        XCTAssertTrue(later.isRead("JHN", 3))

        // A change made before the background read lands on top of what was saved.
        let early = ProgressStore(file: file)
        early.markChapterRead("GEN", 1)
        XCTAssertTrue(early.isRead("JHN", 3))
        XCTAssertTrue(early.isRead("GEN", 1))
        await early.load()
        XCTAssertTrue(early.isRead("JHN", 3))
        XCTAssertTrue(early.isRead("GEN", 1))
    }
}
