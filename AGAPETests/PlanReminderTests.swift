import XCTest
@testable import AGAPE

/** The daily reading-plan reminder: only while its plan is followed, opening that plan, at 08:00 until changed. */
final class PlanReminderTests: XCTestCase {
    private func progress(_ id: String, active: Bool, days: Set<Int> = []) -> ProgressStore.PlanProgress {
        ProgressStore.PlanProgress(planId: id, startedAt: Date(), completedDays: days, active: active)
    }

    func testDueOnlyWhileThePlanIsFollowed() {
        XCTAssertTrue(PlanReminder.isDue("bible-1y", [progress("bible-1y", active: true)]))
        // Paused because another plan was started.
        XCTAssertFalse(PlanReminder.isDue("bible-1y", [progress("bible-1y", active: false), progress("mark", active: true)]))
        // Finished: the last day done leaves the plan inactive.
        XCTAssertFalse(PlanReminder.isDue("mark", [progress("mark", active: false, days: Set(1...16))]))
        // Stopped: no progress at all.
        XCTAssertFalse(PlanReminder.isDue("bible-1y", []))
        XCTAssertFalse(PlanReminder.isDue(nil, [progress("bible-1y", active: true)]))
    }

    func testQuietOnADayThatWasAlreadyRead() {
        func done(_ type: ProgressStore.ActivityType, _ ref: String) -> [ProgressStore.Activity] {
            [ProgressStore.Activity(type: type, ref: ref, day: 20_000, title: "", at: Date())]
        }
        XCTAssertTrue(PlanReminder.readOn("bible-1y", done(.planDay, "plan:bible-1y:12"), day: 20_000))
        XCTAssertFalse(PlanReminder.readOn("bible-1y", done(.planDay, "plan:bible-1y:12"), day: 20_001))
        // A day of another plan, or something else done today.
        XCTAssertFalse(PlanReminder.readOn("bible", done(.planDay, "plan:bible-1y:12"), day: 20_000))
        XCTAssertFalse(PlanReminder.readOn("bible-1y", done(.readChapter, "JHN.3"), day: 20_000))
    }

    func testRingsEveryDayAndAfterReadingFromTomorrowOn() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        let today = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 7))!
        /** The next day of the month on which each of them rings. */
        func next(_ rings: [PlanReminder.Ring]) -> [Int] {
            rings.compactMap { calendar.nextDate(after: today, matching: $0.at, matchingPolicy: .nextTime) }
                .map { calendar.component(.day, from: $0) }.sorted()
        }
        let daily = PlanReminder.rings(minutes: 8 * 60 + 5, readToday: false, today: today, calendar: calendar)
        XCTAssertEqual(daily, [PlanReminder.Ring(at: DateComponents(hour: 8, minute: 5), repeats: true)])
        XCTAssertEqual(next(daily), [23])

        let after = PlanReminder.rings(minutes: 8 * 60 + 5, readToday: true, today: today, calendar: calendar)
        XCTAssertEqual(next(after), [24, 25, 26, 27, 28, 29, 30])
        XCTAssertEqual(after.count, PlanReminder.identifiers.count)
        XCTAssertEqual(Set(PlanReminder.identifiers).count, PlanReminder.identifiers.count)
    }

    func testOpensThePlanAndRingsAtEightByDefault() {
        XCTAssertEqual(PlanReminder.deepLink("bible-2y"), "agape://plan/bible-2y")
        XCTAssertEqual(PlanReminder.defaultMinutes, 8 * 60)
        XCTAssertEqual(PlanReminder.clock(PlanReminder.defaultMinutes), "08:00")
        XCTAssertEqual(PlanReminder.clock(21 * 60 + 5), "21:05")
        let settings = SettingsStore(defaults: UserDefaults(suiteName: "plan-reminder-test-\(UUID().uuidString)")!)
        XCTAssertNil(settings.planReminderPlan)
        XCTAssertEqual(settings.planReminderMinutes, 8 * 60)
    }

    func testDeepLinkOpensThePlanOnHome() {
        let nav = Navigation()
        nav.tab = .bible
        nav.handle(URL(string: PlanReminder.deepLink("chronological"))!)
        XCTAssertEqual(nav.tab, .home)
        XCTAssertEqual(nav.home, [.plan("chronological")])
    }

    func testReminderTextInBothLanguages() {
        XCTAssertEqual(L("plan_reminder_on", .dutch, "08:00"), "Elke dag om 08:00, tot je het plan pauzeert of afrondt")
        XCTAssertEqual(L("plan_reminder_hint", .english, "08:00"), "A gentle reminder at 08:00 to read today's day")
    }
}
