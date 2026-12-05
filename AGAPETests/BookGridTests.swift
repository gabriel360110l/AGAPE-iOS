import XCTest
@testable import AGAPE

/**
 * The Bible tab's book grid and the calendar's week and month (BookGridTest.kt): columns, progress, the dashed path in
 * reading order, where Tobias stands, Monday-first weeks and months without an empty row.
 */
final class BookGridTests: XCTestCase {
    func testTwoColumnsOnAPhoneThreeOnWideScreens() {
        XCTAssertEqual(BookGrid.columns(width: 360), 2)
        XCTAssertEqual(BookGrid.columns(width: 599), 2)
        XCTAssertEqual(BookGrid.columns(width: 600), 3)
        XCTAssertEqual(BookGrid.columns(width: 1024), 3)
    }

    func testProgressCountsOnlyChaptersOfTheBook() {
        XCTAssertEqual(BookGrid.progress([], chapters: 50), 0)
        XCTAssertEqual(BookGrid.progress([1, 2], chapters: 4), 0.5, accuracy: 0.0001)
        XCTAssertEqual(BookGrid.progress([1, 2, 3, 99], chapters: 3), 1)
        XCTAssertEqual(BookGrid.progress([1], chapters: 0), 0)
    }

    func testThePathRunsRightThenWrapsAndStopsAtTheLastBook() {
        // Genesis → Exodus on one row, Exodus wraps down to Leviticus, the last book leads nowhere.
        XCTAssertEqual(BookGrid.link(0, count: 5, columns: 2), .right)
        XCTAssertEqual(BookGrid.link(1, count: 5, columns: 2), .wrap)
        XCTAssertEqual(BookGrid.link(2, count: 5, columns: 2), .right)
        XCTAssertEqual(BookGrid.link(4, count: 5, columns: 2), BookGrid.Link.none)
        XCTAssertEqual(BookGrid.link(1, count: 7, columns: 3), .right)
        XCTAssertEqual(BookGrid.link(2, count: 7, columns: 3), .wrap)
    }

    func testTheGridKeepsTheCanonsReadingOrder() {
        let content = ContentRepository()
        for tradition in Tradition.allCases {
            let ot = content.canon(tradition, .english).filter { $0.testament == .OT }.map(\.id)
            XCTAssertEqual(ot.first, "GEN", "\(tradition)")
            XCTAssertEqual(Array(ot.prefix(5)), ["GEN", "EXO", "LEV", "NUM", "DEU"], "\(tradition)")
            let nt = content.canon(tradition, .english).filter { $0.testament == .NT }.map(\.id)
            XCTAssertEqual(Array(nt.prefix(4)), ["MAT", "MRK", "LUK", "JHN"], "\(tradition)")
            XCTAssertEqual(nt.last, "REV", "\(tradition)")
        }
    }

    func testTobiasStandsOnTheStopOrTheMilestonesLastChapter() {
        XCTAssertEqual(BookGrid.mark(Level(id: "EXO.3", book: "EXO", chapter: 3, world: 0, indexInWorld: 52)),
                       BookGrid.Mark(book: "EXO", chapter: 3, milestone: false))
        let milestone = Level(id: "MS.0.1", book: "", chapter: 0, world: 0, indexInWorld: 9, covers: (1...9).map { "GEN.\($0)" })
        XCTAssertEqual(BookGrid.mark(milestone), BookGrid.Mark(book: "GEN", chapter: 9, milestone: true))
        XCTAssertNil(BookGrid.mark(nil))
    }

    func testTobiasStartsOnGenesisOne() {
        let content = ContentRepository()
        let worlds = GameStore(file: nil).worlds(content, .catholic, .english)
        XCTAssertEqual(BookGrid.mark(GamePath.currentStop(worlds, [:])), BookGrid.Mark(book: "GEN", chapter: 1, milestone: false))
        XCTAssertEqual(BookGrid.mark(GamePath.currentStop(worlds, ["GEN.1": 3])), BookGrid.Mark(book: "GEN", chapter: 2, milestone: false))
    }

    // MARK: Calendar

    func testAWeekRunsMondayToSunday() {
        let week = CalendarGrid.weekOf(CivilDate(2026, 12, 3))
        XCTAssertEqual(week.count, 7)
        XCTAssertEqual(week.first, CivilDate(2026, 11, 30))
        XCTAssertEqual(week.last, CivilDate(2026, 12, 6))
        XCTAssertEqual(week.last?.isoWeekday, 7)
        XCTAssertEqual(week, CalendarGrid.weekOf(CivilDate(2026, 12, 6)))
        XCTAssertEqual(CalendarGrid.weekOf(CivilDate(2026, 12, 7)).first, CivilDate(2026, 12, 7))
    }

    func testAMonthShowsOnlyTheWeeksThatTouchIt() {
        // February 2027 starts on a Monday and has four weeks exactly; August 2026 needs six rows.
        XCTAssertEqual(CalendarGrid.weeksOf(CivilDate(2027, 2, 1)).count, 4)
        XCTAssertEqual(CalendarGrid.weeksOf(CivilDate(2026, 8, 1)).count, 6)
        for week in CalendarGrid.weeksOf(CivilDate(2026, 12, 1)) {
            XCTAssertTrue(week.contains { $0.month == 12 && $0.year == 2026 })
            XCTAssertEqual(week.first?.isoWeekday, 1)
        }
        // The week across the new year belongs to both months.
        XCTAssertEqual(CalendarGrid.weeksOf(CivilDate(2027, 1, 1)).first?.first, CivilDate(2026, 12, 28))
    }
}
