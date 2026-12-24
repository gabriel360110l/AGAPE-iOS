import XCTest
@testable import AGAPE

/** The "come back" invitation (DailyInvitationTest.kt), and the iOS plan made from the same rule. */
final class DailyInvitationTests: XCTestCase {
    private let today = 20_426

    private func due(_ h: Int, _ m: Int = 0, last: Int? = nil, welcome: Bool = true, idle: Int = 5) -> Bool {
        DailyInvitation.due(minuteOfDay: h * 60 + m, today: today, lastSentDay: last, welcomeBackOn: welcome, idleDays: idle)
    }

    func testNothingInQuietHours() {
        for h in [21, 22, 23, 0, 3, 8] { XCTAssertFalse(due(h)) }
        XCTAssertFalse(due(8, 59))
        XCTAssertTrue(due(9))
        XCTAssertTrue(due(20, 59))
    }

    func testAtMostOneADay() {
        XCTAssertFalse(due(10, last: today))
        XCTAssertTrue(due(10, last: today - 1))
    }

    func testOptInAndOnlyAfterThreeDaysAway() {
        XCTAssertFalse(due(10, welcome: false))
        XCTAssertFalse(due(10, idle: 2))
        XCTAssertTrue(due(10, idle: 3))
    }

    // MARK: The plan ahead (iOS)

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return c
    }

    private func date(_ day: Int, _ h: Int, _ m: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m))!
    }

    func testTheInvitationComesThreeDaysAwayButNotAtNight() {
        XCTAssertEqual(DailyInvitation.plan(now: date(4, 10), calendar: calendar, lastOpened: date(4, 10), sentToday: false, welcomeBackOn: true),
                       date(7, 10))
        // Opened at 22:30: not in the night, but at nine the next morning.
        XCTAssertEqual(DailyInvitation.plan(now: date(4, 22, 30), calendar: calendar, lastOpened: date(4, 22, 30), sentToday: false, welcomeBackOn: true),
                       date(8, 9))
        // Opened at 07:00: three days later at nine.
        XCTAssertEqual(DailyInvitation.plan(now: date(4, 7), calendar: calendar, lastOpened: date(4, 7), sentToday: false, welcomeBackOn: true),
                       date(7, 9))
    }

    func testNothingWhenSwitchedOff() {
        XCTAssertNil(DailyInvitation.plan(now: date(4, 10), calendar: calendar, lastOpened: date(4, 10), sentToday: false, welcomeBackOn: false))
    }
}
