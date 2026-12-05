import Foundation

/**
 * The app's gentle invitations, at most one a day together: the existing "come back" after a few days away, and the
 * Bible Journey's reminder of the next stop. Both are opt-in in Settings, both keep quiet between `quietFrom` and
 * `quietUntil`, and once one has been sent on a day, nothing else is sent that day. (DailyInvitation.kt)
 *
 * Nothing here touches the game: no hearts, talents or stars come with an invitation, and none is sent once the day's
 * goal is reached.
 *
 * Android looks every two hours whether one is due (`choose`). iOS has no such worker, so `plan` works out ahead of
 * time, each time the app opens, goes to the background or finishes a level, which invitations `choose` would send
 * over the next days, and those are scheduled as local notifications.
 */
enum DailyInvitation {
    enum Kind: Equatable { case welcomeBack, journey }

    /** Quiet hours: from 21:00 in the evening until 09:00 in the morning, in the phone's own time (minutes of the day). */
    static let quietFrom = 21 * 60
    static let quietUntil = 9 * 60

    /** The Journey's reminder waits until late afternoon, so a day that is still young is left alone. */
    static let journeyFrom = 16 * 60

    /** Days away before the "come back" invitation (as before). */
    static let inactiveAfterDays = 3

    /** How many days ahead `plan` looks: today and the four days after it. */
    static let horizonDays = 5

    static func quiet(_ minuteOfDay: Int) -> Bool { minuteOfDay >= quietFrom || minuteOfDay < quietUntil }

    /**
     * What to send now, or nil for nothing. `lastSentDay` is the day of the last invitation of either kind; `goalDone`
     * whether today's journey goal is reached (a level played or a chapter read). The same rule as Android.
     */
    static func choose(minuteOfDay: Int, today: Int, lastSentDay: Int?, welcomeBackOn: Bool, idleDays: Int,
                       journeyOn: Bool, goalDone: Bool) -> Kind? {
        if quiet(minuteOfDay) { return nil }
        if lastSentDay == today { return nil }
        if welcomeBackOn && idleDays >= inactiveAfterDays { return .welcomeBack }
        if journeyOn && !goalDone && minuteOfDay >= journeyFrom { return .journey }
        return nil
    }

    struct Planned: Equatable {
        let kind: Kind
        let at: Date
    }

    /**
     * The invitations to schedule from `now`, at most one a day: the first moment of each day at which `choose` would
     * send one. `lastOpened` is when the app was last open (the "come back" counts its days from there);
     * `sentToday` says one already went out today; `goalDoneToday` whether today's goal is reached (a later day's goal
     * is still open: the plan is made again as soon as the reader plays). The welcome back is planned once, as before
     * on iOS; the Journey's reminder on each day of the horizon until then.
     */
    static func plan(now: Date, calendar: Calendar, lastOpened: Date, sentToday: Bool, welcomeBackOn: Bool,
                     journeyOn: Bool, goalDoneToday: Bool) -> [Planned] {
        guard welcomeBackOn || journeyOn else { return [] }
        let welcomeDue = lastOpened.addingTimeInterval(Double(inactiveAfterDays) * 86_400)
        var out: [Planned] = []
        var welcomed = false
        let start = calendar.startOfDay(for: now)
        for d in 0..<horizonDays {
            guard let day = calendar.date(byAdding: .day, value: d, to: start) else { continue }
            if d == 0 && sentToday { continue }
            func at(_ minute: Int) -> Date? { calendar.date(byAdding: .minute, value: minute, to: day) }
            var candidates: [Planned] = []
            if welcomeBackOn && !welcomed, let open = at(quietUntil), let close = at(quietFrom) {
                // From the moment the reader has been away long enough, but never in the quiet hours.
                let t = max(open, welcomeDue)
                if t < close { candidates.append(Planned(kind: .welcomeBack, at: t)) }
            }
            if journeyOn && !(d == 0 && goalDoneToday), let t = at(journeyFrom) {
                candidates.append(Planned(kind: .journey, at: t))
            }
            // The first moment of the day wins; at the same moment the welcome back goes first, as in `choose`.
            let next = candidates.filter { $0.at > now }.min { a, b in
                a.at != b.at ? a.at < b.at : a.kind == .welcomeBack
            }
            guard let next else { continue }
            out.append(next)
            if next.kind == .welcomeBack {
                welcomed = true
                // Once the welcome back has gone out, the reader is still away: Android keeps inviting them back
                // daily from then on, which iOS leaves to the next time the app opens.
                break
            }
        }
        return out
    }
}
