import Foundation

/**
 * A calendar day without a time or time zone, like java.time.LocalDate on Android, so the church calendar arithmetic
 * carries over unchanged. Built on the Julian Day Number.
 */
struct CivilDate: Hashable, Comparable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(_ year: Int, _ month: Int, _ day: Int) {
        self.year = year; self.month = month; self.day = day
    }

    /** Today (or any moment) in the phone's own calendar day. */
    init(_ date: Date = Date(), calendar: Calendar = .current) {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        self.init(c.year ?? 2000, c.month ?? 1, c.day ?? 1)
    }

    /** Julian Day Number of this (proleptic Gregorian) date. */
    var julianDay: Int {
        let a = (14 - month) / 12
        let y = year + 4800 - a
        let m = month + 12 * a - 3
        return day + (153 * m + 2) / 5 + 365 * y + y / 4 - y / 100 + y / 400 - 32045
    }

    init(julianDay jdn: Int) {
        let a = jdn + 32044
        let b = (4 * a + 3) / 146_097
        let c = a - 146_097 * b / 4
        let d = (4 * c + 3) / 1461
        let e = c - 1461 * d / 4
        let m = (5 * e + 2) / 153
        self.init(100 * b + d - 4800 + m / 10, m + 3 - 12 * (m / 10), e - (153 * m + 2) / 5 + 1)
    }

    func plusDays(_ n: Int) -> CivilDate { CivilDate(julianDay: julianDay + n) }
    func days(until other: CivilDate) -> Int { other.julianDay - julianDay }

    /** ISO day of week: 1 = Monday … 7 = Sunday. */
    var isoWeekday: Int { (julianDay % 7) + 1 }

    var date: Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? Date()
    }

    var description: String { String(format: "%04d-%02d-%02d", year, month, day) }

    static func < (a: CivilDate, b: CivilDate) -> Bool { a.julianDay < b.julianDay }
}
