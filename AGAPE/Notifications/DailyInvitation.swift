import Foundation

/**
 * The app's gentle "come back" invitation after a few days away (DailyInvitation.kt): opt-in in Settings, quiet
 * between `quietFrom` and `quietUntil`, and at most one a day.
 *
 * Android looks every two hours whether one is due (`due`). iOS has no such worker, so `plan` works out ahead of time,
 * each time the app opens or goes to the background, when `due` would first send it, and that is scheduled as a local
 * notification.
 */
enum DailyInvitation {
    /** Quiet hours: from 21:00 in the evening until 09:00 in the morning, in the phone's own time (minutes of the day). */
    static let quietFrom = 21 * 60
    static let quietUntil = 9 * 60

    /** Days away before the "come back" invitation. */
    static let inactiveAfterDays = 3

    static func quiet(_ minuteOfDay: Int) -> Bool { minuteOfDay >= quietFrom || minuteOfDay < quietUntil }

    /** Whether to send the invitation now. `lastSentDay` is the day of the last one sent. The same rule as Android. */
    static func due(minuteOfDay: Int, today: Int, lastSentDay: Int?, welcomeBackOn: Bool, idleDays: Int) -> Bool {
        if quiet(minuteOfDay) { return false }
        if lastSentDay == today { return false }
        return welcomeBackOn && idleDays >= inactiveAfterDays
    }

    /**
     * When to send the invitation, counted from `lastOpened`: the first moment, `inactiveAfterDays` later, that is not
     * in the quiet hours. Nil when it is switched off or one already went out today and the moment would be today.
     */
    static func plan(now: Date, calendar: Calendar, lastOpened: Date, sentToday: Bool, welcomeBackOn: Bool) -> Date? {
        guard welcomeBackOn else { return nil }
        let dueAt = lastOpened.addingTimeInterval(Double(inactiveAfterDays) * 86_400)
        let start = calendar.startOfDay(for: max(dueAt, now))
        for d in 0..<3 {
            guard let day = calendar.date(byAdding: .day, value: d, to: start),
                  let open = calendar.date(byAdding: .minute, value: quietUntil, to: day),
                  let close = calendar.date(byAdding: .minute, value: quietFrom, to: day) else { continue }
            if sentToday && calendar.isDate(day, inSameDayAs: now) { continue }
            let t = max(open, dueAt, now.addingTimeInterval(60))
            if t < close { return t }
        }
        return nil
    }
}
