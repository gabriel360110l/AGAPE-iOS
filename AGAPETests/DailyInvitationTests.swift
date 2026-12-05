import XCTest
@testable import AGAPE

/** The day's one gentle invitation (DailyInvitationTest.kt), and the iOS plan made from the same rule. */
final class DailyInvitationTests: XCTestCase {
    private let today = 20_426

    private func choose(_ h: Int, _ m: Int = 0, last: Int? = nil, welcome: Bool = false, idle: Int = 0, journey: Bool = true,
                        goal: Bool = false) -> DailyInvitation.Kind? {
        DailyInvitation.choose(minuteOfDay: h * 60 + m, today: today, lastSentDay: last, welcomeBackOn: welcome, idleDays: idle,
                               journeyOn: journey, goalDone: goal)
    }

    func testNothingInQuietHours() {
        for h in [21, 22, 23, 0, 3, 8] { XCTAssertNil(choose(h, welcome: true, idle: 9)) }
        XCTAssertNil(choose(8, 59, welcome: true, idle: 9))
        XCTAssertEqual(choose(9, welcome: true, idle: 9), .welcomeBack)
        XCTAssertEqual(choose(20, 59), .journey)
    }

    func testAtMostOneADayForBothTogether() {
        XCTAssertNil(choose(17, last: today))
        XCTAssertNil(choose(10, last: today, welcome: true, idle: 5))
        XCTAssertEqual(choose(17, last: today - 1), .journey)
    }

    func testBothAreOptIn() {
        XCTAssertNil(choose(17, journey: false))
        XCTAssertNil(choose(10, welcome: false, idle: 10, journey: false))
    }

    func testTheJourneyWaitsForTheAfternoonAndForAnOpenGoal() {
        XCTAssertNil(choose(15, 59))
        XCTAssertEqual(choose(16), .journey)
        XCTAssertNil(choose(18, goal: true))
    }

    func testComeBackGoesFirstWhenAwayForDays() {
        XCTAssertEqual(choose(17, welcome: true, idle: 3), .welcomeBack)
        XCTAssertEqual(choose(17, welcome: true, idle: 2), .journey)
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

    private func plan(now: Date, opened: Date? = nil, sent: Bool = false, welcome: Bool = false, journey: Bool = true,
                      goal: Bool = false) -> [DailyInvitation.Planned] {
        DailyInvitation.plan(now: now, calendar: calendar, lastOpened: opened ?? now, sentToday: sent, welcomeBackOn: welcome,
                             journeyOn: journey, goalDoneToday: goal)
    }

    private func minute(_ d: Date) -> Int {
        let c = calendar.dateComponents([.hour, .minute], from: d)
        return c.hour! * 60 + c.minute!
    }

    func testThePlanNeverFallsInQuietHoursAndGivesAtMostOneADay() {
        for h in [0, 7, 10, 15, 17, 22] {
            for welcome in [false, true] {
                let p = plan(now: date(4, h), welcome: welcome)
                for item in p { XCTAssertFalse(DailyInvitation.quiet(minute(item.at)), "\(item)") }
                let days = p.map { calendar.startOfDay(for: $0.at) }
                XCTAssertEqual(days.count, Set(days).count)
                XCTAssertTrue(p.allSatisfy { $0.at > date(4, h) })
            }
        }
    }

    func testTheJourneyIsAtFourOnDaysWithAnOpenGoal() {
        let p = plan(now: date(4, 10))
        XCTAssertEqual(p.count, DailyInvitation.horizonDays)
        XCTAssertTrue(p.allSatisfy { $0.kind == .journey && minute($0.at) == 16 * 60 })
        // Today's goal reached, or today's invitation already sent: the first is tomorrow.
        XCTAssertEqual(plan(now: date(4, 10), goal: true).first?.at, date(5, 16))
        XCTAssertEqual(plan(now: date(4, 10), sent: true).first?.at, date(5, 16))
        // After four, today is over for the Journey.
        XCTAssertEqual(plan(now: date(4, 17)).first?.at, date(5, 16))
    }

    func testNothingWhenBothAreOff() {
        XCTAssertTrue(plan(now: date(4, 10), welcome: false, journey: false).isEmpty)
    }

    func testTheWelcomeBackComesThreeDaysAwayButNotAtNight() {
        // Opened at 10:00: three days later at 10:00, and on that day it goes before the Journey.
        let p = plan(now: date(4, 10), welcome: true)
        XCTAssertEqual(p.last, DailyInvitation.Planned(kind: .welcomeBack, at: date(7, 10)))
        XCTAssertEqual(p.filter { $0.kind == .welcomeBack }.count, 1)
        XCTAssertEqual(p.dropLast().map(\.at), [date(4, 16), date(5, 16), date(6, 16)])
        // Opened at 22:30: not in the night, but at nine the next morning.
        let late = plan(now: date(4, 22, 30), welcome: true, journey: false)
        XCTAssertEqual(late, [DailyInvitation.Planned(kind: .welcomeBack, at: date(8, 9))])
        // Opened at 18:00 with the Journey on: on the third day the Journey comes at four first, so the welcome back
        // waits for the next morning, as Android's check every two hours would.
        let evening = plan(now: date(4, 18), welcome: true)
        XCTAssertEqual(evening.last, DailyInvitation.Planned(kind: .welcomeBack, at: date(8, 9)))
        XCTAssertEqual(evening.first?.at, date(5, 16))
    }
}
