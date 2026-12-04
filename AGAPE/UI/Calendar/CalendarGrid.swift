import Foundation

/** The days the calendar shows, Monday first (CalendarGrid.kt), free of SwiftUI so the tests can check them. */
enum CalendarGrid {
    /** The week (Monday to Sunday) that holds `day`. */
    static func weekOf(_ day: CivilDate) -> [CivilDate] {
        let monday = day.plusDays(-(day.isoWeekday - 1))
        return (0..<7).map { monday.plusDays($0) }
    }

    /** The weeks that touch the month of `month`, so the grid has no empty row at the end (four to six rows). */
    static func weeksOf(_ month: CivilDate) -> [[CivilDate]] {
        let first = CivilDate(month.year, month.month, 1)
        var monday = first.plusDays(-(first.isoWeekday - 1))
        var weeks: [[CivilDate]] = []
        while weeks.count < 6 {
            let week = (0..<7).map { monday.plusDays($0) }
            guard week.contains(where: { $0.month == month.month && $0.year == month.year }) else { break }
            weeks.append(week)
            monday = monday.plusDays(7)
        }
        return weeks
    }
}
