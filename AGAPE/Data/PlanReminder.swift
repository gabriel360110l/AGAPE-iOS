import Foundation

/** The rules of the daily reading-plan reminder, kept free of UserNotifications so they are easy to test (PlanReminder.kt). */
enum PlanReminder {
    /** 08:00, until the reader picks another time. */
    static let defaultMinutes = 8 * 60
    /** The one pending notification of the reminder. */
    static let identifier = "agape.plan"

    /**
     * Whether `planId` still has something to remind of: the plan is started and being followed. A plan is paused when
     * another one is started, and no longer active once its last day is done; a stopped plan has no progress at all.
     */
    static func isDue(_ planId: String?, _ plans: [ProgressStore.PlanProgress]) -> Bool {
        guard let planId else { return false }
        return plans.contains { $0.planId == planId && $0.active }
    }

    /** Opens the plan itself, with its next day at the top. */
    static func deepLink(_ planId: String) -> String { "agape://plan/\(planId)" }

    /** "08:00": the time as the switch's line shows it. */
    static func clock(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }
}
