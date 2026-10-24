import XCTest
@testable import AGAPE

/** The date arithmetic everything else stands on: Pascha, Easter, the Coptic calendar and `CivilDate` itself. */
final class CalendarTests: XCTestCase {
    func testOrthodoxPascha() {
        XCTAssertEqual(ChurchCalendar.orthodoxPascha(2024), CivilDate(2024, 5, 5))
        XCTAssertEqual(ChurchCalendar.orthodoxPascha(2025), CivilDate(2025, 4, 20))
        XCTAssertEqual(ChurchCalendar.orthodoxPascha(2026), CivilDate(2026, 4, 12))
        XCTAssertEqual(ChurchCalendar.orthodoxPascha(2027), CivilDate(2027, 5, 2))
    }

    func testWesternEaster() {
        XCTAssertEqual(ChurchCalendar.westernEaster(2024), CivilDate(2024, 3, 31))
        XCTAssertEqual(ChurchCalendar.westernEaster(2025), CivilDate(2025, 4, 20))
        XCTAssertEqual(ChurchCalendar.westernEaster(2026), CivilDate(2026, 4, 5))
        XCTAssertEqual(ChurchCalendar.westernEaster(2027), CivilDate(2027, 3, 28))
    }

    func testPaschaFollowsTheChurch() {
        XCTAssertEqual(ChurchCalendar.pascha(.catholic, 2026), CivilDate(2026, 4, 5))
        XCTAssertEqual(ChurchCalendar.pascha(.easternOrthodox, 2026), CivilDate(2026, 4, 12))
        XCTAssertEqual(ChurchCalendar.pascha(.orientalOrthodox, 2026), CivilDate(2026, 4, 12))
    }

    func testCopticNewYear() {
        let nayrouz = LiturgicalCalendar.coptic(CivilDate(2024, 9, 11))
        XCTAssertEqual(nayrouz.year, 1741)
        XCTAssertEqual(nayrouz.month, 1)
        XCTAssertEqual(nayrouz.day, 1)
        // The year before a Coptic leap year starts a day later.
        let earlier = LiturgicalCalendar.coptic(CivilDate(2023, 9, 12))
        XCTAssertEqual(earlier.year, 1740)
        XCTAssertEqual(earlier.month, 1)
        XCTAssertEqual(earlier.day, 1)
    }

    func testCivilDateRoundTrip() {
        let start = CivilDate(2024, 2, 28)
        XCTAssertEqual(start.plusDays(1), CivilDate(2024, 2, 29))
        XCTAssertEqual(start.plusDays(2), CivilDate(2024, 3, 1))
        XCTAssertEqual(start.plusDays(365).plusDays(-365), start)
        XCTAssertEqual(CivilDate(julianDay: start.julianDay), start)
        XCTAssertEqual(start.days(until: CivilDate(2025, 2, 28)), 366)
        XCTAssertEqual(CivilDate(2026, 10, 24).isoWeekday, 6)
        XCTAssertEqual(CivilDate(2026, 10, 24).description, "2026-10-24")
    }

    func testAdventStartsOnASunday() {
        XCTAssertEqual(LiturgicalCalendar.advent(2025), CivilDate(2025, 11, 30))
        XCTAssertEqual(LiturgicalCalendar.advent(2026), CivilDate(2026, 11, 29))
    }

    func testStreaks() {
        XCTAssertEqual(Streaks.current([10, 11, 12], today: 12), 3)
        XCTAssertEqual(Streaks.current([10, 11], today: 12), 2)
        XCTAssertEqual(Streaks.current([9, 10], today: 12), 0)
        XCTAssertEqual(Streaks.longest([1, 2, 3, 7, 8]), 3)
    }
}
