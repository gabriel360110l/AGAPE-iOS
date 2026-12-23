import Foundation

/** The rules of the daily reading-plan reminder, kept free of UserNotifications so they are easy to test (PlanReminder.kt). */
enum PlanReminder {
    /** 08:00, until the reader picks another time. */
    static let defaultMinutes = 8 * 60
    /** The names of its pending notifications: one that comes round every day, or one for each day of the week (`rings`). */
    static let identifiers = ["agape.plan"] + (1..<7).map { "agape.plan.\($0)" }

    /**
     * Whether `planId` still has something to remind of: the plan is started and being followed. A plan is paused when
     * another one is started, and no longer active once its last day is done; a stopped plan has no progress at all.
     */
    static func isDue(_ planId: String?, _ plans: [ProgressStore.PlanProgress]) -> Bool {
        guard let planId else { return false }
        return plans.contains { $0.planId == planId && $0.active }
    }

    /** Whether a day of `planId` was already completed on `day`, so today's reminder can stay quiet. */
    static func readOn(_ planId: String, _ activity: [ProgressStore.Activity], day: Int) -> Bool {
        activity.contains { $0.type == .planDay && $0.day == day && $0.ref.hasPrefix("plan:\(planId):") }
    }

    /** A moment the reminder rings: once, or every time it comes round. */
    struct Ring: Equatable {
        let at: DateComponents
        let repeats: Bool
    }

    /**
     * When to ring. Android decides at the moment itself whether today still needs a reminder; iOS wants it settled
     * beforehand. So it rings every day, and once a day of the plan was read today, on the other days of the week and
     * on this one from next week on. Reading, and every opening of the app, sets it again.
     */
    static func rings(minutes: Int, readToday: Bool, today: Date, calendar: Calendar) -> [Ring] {
        let time = DateComponents(hour: minutes / 60, minute: minutes % 60)
        guard readToday, let nextWeek = calendar.date(byAdding: .day, value: 7, to: today) else {
            return [Ring(at: time, repeats: true)]
        }
        let weekday = calendar.component(.weekday, from: today)
        var rings = (1...7).filter { $0 != weekday }.map { other in
            Ring(at: DateComponents(hour: time.hour, minute: time.minute, weekday: other), repeats: true)
        }
        var at = calendar.dateComponents([.year, .month, .day], from: nextWeek)
        at.hour = time.hour
        at.minute = time.minute
        rings.append(Ring(at: at, repeats: false))
        return rings
    }

    /** Opens the plan itself, with its next day at the top. */
    static func deepLink(_ planId: String) -> String { "agape://plan/\(planId)" }

    /** "08:00": the time as the switch's line shows it. */
    static func clock(_ minutes: Int) -> String { String(format: "%02d:%02d", minutes / 60, minutes % 60) }
}
