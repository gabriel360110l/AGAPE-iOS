import XCTest
@testable import AGAPE

/** What counts as an hour prayed, as a day in the row and as done on a day: the same as on Android (UserRepository.kt). */
final class ProgressStoreTests: XCTestCase {
    private let verse = VerseRef(book: "JHN", chapter: 3, verse: 16)

    func testOnlyTheHoursCountAsHoursEachOnceADay() {
        let progress = ProgressStore(file: nil)
        for prayer in ["prayer:our-father", "prayer:rosary", "prayer:rope:chotki"] { progress.markPrayed(prayer, title: prayer) }
        XCTAssertEqual(progress.hoursPrayed, 0)
        for hour in ["hour:vespers", "hour:vespers", "hour:compline"] { progress.markPrayed(hour, title: hour) }
        XCTAssertEqual(progress.hoursPrayed, 2)
        XCTAssertEqual(progress.activity.count, 5)
    }

    func testAnythingDoneKeepsTheDaysInARow() {
        let ways: [String: (ProgressStore) -> Void] = [
            "chapter": { $0.markChapterRead("JHN", 3) },
            "prayer": { $0.markPrayed("prayer:rosary", title: "Rozenkrans") },
            "bookmark": { $0.setBookmark(self.verse, true, title: "Johannes 3:16") },
            "highlight": { $0.setHighlight(self.verse, 1, title: "Johannes 3:16") },
            "note": { $0.saveNote(self.verse, "Stil", title: "Johannes 3:16") },
        ]
        for (name, way) in ways {
            let progress = ProgressStore(file: nil)
            way(progress)
            XCTAssertEqual(progress.currentStreak, 1, name)
        }
    }

    /** The last first, and a verse both marked and highlighted named once. */
    func testADayNamesEverythingDoneOnIt() throws {
        let copy = """
        {"activity":[{"type":"READ_CHAPTER","ref":"GEN.1","epochDay":20445,"title":"Genesis 1","at":1000},
                     {"type":"HIGHLIGHT","ref":"JHN.3.16","epochDay":20445,"title":"Johannes 3:16","at":2000},
                     {"type":"BOOKMARK","ref":"JHN.3.16","epochDay":20445,"title":"Johannes 3:16","at":2500},
                     {"type":"PRAYED_HOUR","ref":"hour:vespers","epochDay":20445,"title":"Vespers","at":3000},
                     {"type":"PRAYED_HOUR","ref":"hour:vespers","epochDay":20446,"title":"Vespers","at":4000}]}
        """
        let progress = ProgressStore(file: nil)
        progress.merge(try JSONDecoder().decode(ProgressStore.Remote.self, from: Data(copy.utf8)))
        XCTAssertEqual(progress.done(onDay: 20445), ["Vespers", "Johannes 3:16", "Genesis 1"])
        XCTAssertEqual(progress.done(onDay: 20447), [])
        XCTAssertEqual(progress.hoursPrayed, 2)
        XCTAssertEqual(progress.longestStreak, 2)
    }

    /** Files from before counted every prayer as an hour, and no days on which only a verse was kept. */
    @MainActor
    func testAnOlderFileIsCountedInTheSameWay() async throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: file) }
        let old = """
        {"hoursPrayed":7,"activeDays":[20445],
         "activity":[{"type":"PRAYED_HOUR","ref":"hour:vespers","day":20445,"title":"Vespers","at":788000000},
                     {"type":"BOOKMARK","ref":"JHN.3.16","day":20446,"title":"Johannes 3:16","at":788086400}]}
        """
        try Data(old.utf8).write(to: file)
        let progress = ProgressStore(file: file)
        await progress.load()
        XCTAssertEqual(progress.hoursPrayed, 1)
        XCTAssertEqual(progress.activeDays, [20445, 20446])
    }
}
