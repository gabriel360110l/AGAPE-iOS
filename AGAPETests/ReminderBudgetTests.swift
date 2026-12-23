import XCTest
@testable import AGAPE

/** The pending notifications stay within iOS's limit of 64, whatever is switched on. */
@MainActor
final class ReminderBudgetTests: XCTestCase {
    func testEverythingOnLeavesRoomForTheRest() {
        // 8 hours + 7 verses + 3 evenings + 1 invitation = 19, so 45 own reminders fit.
        XCTAssertEqual(Reminders.customBudget(hours: 8, verses: true, streak: true, inactivity: true), 45)
    }

    func testThePlanReminderTakesADayOfTheWeekEach() {
        XCTAssertEqual(Reminders.customBudget(hours: 8, verses: true, streak: true, inactivity: true, plan: true), 38)
    }

    func testNothingElseOnGivesTheWholeLimit() {
        XCTAssertEqual(Reminders.customBudget(hours: 0, verses: false, streak: false, inactivity: false), Reminders.pendingLimit)
    }

    func testNeverNegative() {
        XCTAssertEqual(Reminders.customBudget(hours: 80, verses: true, streak: true, inactivity: true), 0)
    }
}
