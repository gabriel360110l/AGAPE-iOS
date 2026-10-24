import Foundation

/** Pure streak rules, the same as the Android app's `Streaks`. Days are counted since 1970-01-01. */
enum Streaks {
    /** Consecutive active days ending today, or ending yesterday if today has no activity yet. */
    static func current(_ activeDays: Set<Int>, today: Int) -> Int {
        let end: Int
        if activeDays.contains(today) { end = today }
        else if activeDays.contains(today - 1) { end = today - 1 }
        else { return 0 }
        var day = end
        while activeDays.contains(day - 1) { day -= 1 }
        return end - day + 1
    }

    static func longest(_ activeDays: Set<Int>) -> Int {
        var best = 0
        for day in activeDays where !activeDays.contains(day - 1) {
            var length = 1
            while activeDays.contains(day + length) { length += 1 }
            best = max(best, length)
        }
        return best
    }

    static func dayNumber(_ date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: date)
        let comps = calendar.dateComponents([.year, .month, .day], from: start)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(identifier: "UTC")!
        let d = utc.date(from: comps) ?? start
        return Int(floor(d.timeIntervalSince1970 / 86_400))
    }
}
