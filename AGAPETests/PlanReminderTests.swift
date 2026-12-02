import XCTest
@testable import AGAPE

/** The daily reading-plan reminder: only while its plan is followed, opening that plan, at 08:00 until changed. */
@MainActor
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
