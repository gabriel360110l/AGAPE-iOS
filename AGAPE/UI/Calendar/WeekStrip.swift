import SwiftUI

/** This week at a glance, for Home: today in a filled circle, a dot under each feast. Tap to open the calendar. */
struct WeekStrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let today: CivilDate
    let onOpen: () -> Void

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        let monday = today.plusDays(-(today.isoWeekday - 1))
        let week = (0..<7).map { monday.plusDays($0) }
        let letters = CalendarText.weekdaySymbols(lang)
        AgapeCard(action: onOpen) {
            HStack {
                Kicker(theme.t("calendar_title"))
                Spacer()
                if let second = CalendarText.secondaryDate(tradition, today, lang) {
                    Text(second).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
                }
            }
            HStack(spacing: 0) {
                ForEach(Array(week.enumerated()), id: \.offset) { i, d in
                    let isToday = d == today
                    let feast = LiturgicalCalendar.feasts(tradition, d).contains { $0.rank != .season }
                    VStack(spacing: 4) {
                        Text(letters[i]).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                        Text("\(d.day)").textRole(theme.type.titleSmall)
                            .foregroundStyle(isToday ? c.onPrimary : c.ink)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(isToday ? c.primary : .clear))
                        Circle().fill(feast ? c.accent : .clear).frame(width: 5, height: 5)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 12)
            if let feast = LiturgicalCalendar.feasts(tradition, today).first {
                Text(feast.name[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.primary).padding(.top, 10)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
