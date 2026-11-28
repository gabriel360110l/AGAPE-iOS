import SwiftUI

/**
 * The church calendar: a month with the feasts and the days you read or prayed, and under it the chosen day in the
 * Gregorian, Julian and Coptic calendars, its feasts, saints with their icons and lives, and its readings
 * (CalendarScreen.kt). Swipe sideways to change month.
 */
struct CalendarView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    @State private var today = CivilDate()
    @State private var month = CivilDate().firstOfMonth
    @State private var selected = CivilDate()

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    if let second = CalendarText.secondaryDate(tradition, today, lang) { Kicker(second) }
                    Text(theme.t("calendar_title")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                }
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 8)

                VStack(spacing: 0) {
                    monthBar
                    MonthGrid(month: month, today: today, selected: $selected)
                        .id(month)
                        .transition(.opacity)
                    legend
                }
                .padding(12)
                .agapeGlass(.surface, in: theme.cardShape)
                .padding(.horizontal, 16)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30).onEnded { g in
                        guard abs(g.translation.width) > abs(g.translation.height) else { return }
                        move(g.translation.width < 0 ? 1 : -1)
                    }
                )

                DayDetails(day: selected)
                    .padding(.horizontal, 16).padding(.top, 14)
                DayReadings(day: selected)
                    .padding(.horizontal, 16).padding(.top, 12)
                learn
            }
            .padding(.bottom, 32)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            // A new day since the tab was last open.
            let now = CivilDate()
            if now != today { today = now; selected = now; month = now.firstOfMonth }
        }
    }

    private var monthBar: some View {
        let c = theme.colors
        return HStack {
            monthButton("chevron.left", theme.t("calendar_previous")) { move(-1) }
            Spacer()
            Button {
                withAnimation(.snappy) { month = today.firstOfMonth; selected = today }
            } label: {
                Text(CalendarText.monthTitle(month, theme.language)).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
            }
            .buttonStyle(.plain)
            Spacer()
            monthButton("chevron.right", theme.t("calendar_next")) { move(1) }
        }
        .padding(.bottom, 6)
    }

    private func monthButton(_ systemImage: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(theme.colors.ink)
                .frame(width: 40, height: 40)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .agapeGlass(.clear, in: Circle(), interactive: true)
        .accessibilityLabel(label)
    }

    /** How to pray, fasting, the church year and more, below the days (CalendarScreen.kt). */
    @ViewBuilder private var learn: some View {
        let c = theme.colors
        let lang = theme.language
        let articles = model.content.calendarArticles(model.tradition)
        if !articles.isEmpty {
            VStack(alignment: .leading, spacing: 4) {
                Kicker(theme.t("calendar_learn"))
                Text(theme.t("calendar_learn_intro")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
            }
            .padding(.horizontal, 20).padding(.top, 26).padding(.bottom, 4)
            ForEach(articles) { a in
                AgapeCard(action: { nav.open(.article(a.id)) }) {
                    Text(a.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    Text(a.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2).padding(.top, 2)
                }
                .padding(.horizontal, 16).padding(.vertical, 4)
            }
        }
    }

    private var legend: some View {
        let c = theme.colors
        return HStack(spacing: 6) {
            Circle().fill(c.accent).frame(width: 6, height: 6)
            Text(theme.t("calendar_legend_feast")).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
            Circle().fill(c.primary.opacity(0.6)).frame(width: 6, height: 6).padding(.leading, 14)
            Text(theme.t("calendar_legend_active")).textRole(theme.type.labelSmall).foregroundStyle(c.inkMuted)
            Spacer()
        }
        .padding(.top, 8).padding(.horizontal, 4)
    }

    private func move(_ months: Int) {
        withAnimation(.easeInOut(duration: 0.25)) { month = month.plusMonths(months) }
    }
}

/** Monday to Sunday, the weeks of the month only; feast and activity dots under the day. */
private struct MonthGrid: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let month: CivilDate
    let today: CivilDate
    @Binding var selected: CivilDate

    var body: some View {
        let c = theme.colors
        let tradition = model.tradition
        let active = model.progress.activeDays
        let first = month.plusDays(-(month.isoWeekday - 1))
        let weeks = (0..<6).map { w in (0..<7).map { first.plusDays(w * 7 + $0) } }
            .filter { week in week.contains { $0.month == month.month } }
        VStack(spacing: 2) {
            HStack(spacing: 0) {
                // Indexed: the one-letter names repeat (T, T, S, S).
                ForEach(Array(CalendarText.weekdaySymbols(theme.language).enumerated()), id: \.offset) { _, s in
                    Text(s).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint).frame(maxWidth: .infinity)
                }
            }
            .padding(.vertical, 6)
            ForEach(weeks, id: \.first) { week in
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { d in
                        let feast = LiturgicalCalendar.feasts(tradition, d).contains { $0.rank != .season }
                        DayCell(day: d, inMonth: d.month == month.month, isToday: d == today, isSelected: d == selected,
                                coptic: tradition == .orientalOrthodox ? LiturgicalCalendar.coptic(d).day : nil,
                                feast: feast, active: active.contains(Streaks.dayNumber(d.date))) {
                            withAnimation(.snappy) { selected = d }
                        }
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selected)
    }
}

private struct DayCell: View {
    @Environment(\.agape) private var theme
    let day: CivilDate
    let inMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    let coptic: Int?
    let feast: Bool
    let active: Bool
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button(action: action) {
            VStack(spacing: 1) {
                Text("\(day.day)").textRole(theme.type.titleMedium)
                    .foregroundStyle(isSelected ? c.onPrimary : inMonth ? c.ink : c.inkFaint.opacity(0.5))
                if let coptic {
                    Text("\(coptic)").textRole(theme.type.labelSmall).foregroundStyle(isSelected ? c.onPrimary.opacity(0.8) : c.inkFaint)
                }
                HStack(spacing: 3) {
                    if feast { Circle().fill(isSelected ? c.onPrimary : c.accent).frame(width: 5, height: 5) }
                    if active { Circle().fill(isSelected ? c.onPrimary : c.primary.opacity(0.6)).frame(width: 5, height: 5) }
                }
                .frame(height: 5)
                .padding(.top, 2)
            }
            // A fixed height, so the seven cells share the full width (an aspect ratio squeezed them to the left).
            .frame(maxWidth: .infinity)
            .frame(height: coptic == nil ? 50 : 60)
            .background(shape.fill(isSelected ? c.primary : .clear))
            .overlay(shape.stroke(isToday && !isSelected ? c.accent : .clear, lineWidth: 1))
            .padding(2)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(CalendarText.fullDate(day, theme.language))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/** The chosen day: its dates, feasts, the principal saint with icon and life, the others, and what you did. */
private struct DayDetails: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let day: CivilDate

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        let view = model.saints.day(tradition, day)
        let principal = view.commemorations.first
        // A moveable or fixed great feast, unless the menologion already names it.
        let feasts = LiturgicalCalendar.feasts(tradition, day).filter { f in
            principal.map { !$0.entry.name[lang].matches(f.name[lang]) } ?? true
        }
        let done = model.progress.chaptersRead(onDay: Streaks.dayNumber(day.date))
        AgapeCard {
            Kicker(CalendarText.fullDate(day, lang))
            ThreeDates(view: view).padding(.top, 8)

            if !feasts.isEmpty {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(feasts, id: \.self) { f in
                        Text(f.name[lang])
                            .textRole(f.rank == .season ? theme.type.titleMedium : theme.type.headlineSmall)
                            .foregroundStyle(f.rank == .season ? c.accent : c.primary)
                    }
                }
                .padding(.top, 12)
            }

            if let principal {
                HStack(alignment: .top, spacing: 14) {
                    SaintIcon(icon: principal.icon, name: principal.entry.name[lang], width: 84)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(principal.entry.name[lang]).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                        if let life = principal.entry.life?.text[lang] { LifeText(text: life, collapsedLines: 6) }
                    }
                }
                .padding(.top, 12)
                if let icon = principal.icon {
                    Text(theme.t("icon_credit", icon.title, icon.licence))
                        .textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint).lineLimit(1).padding(.top, 8)
                }
            }

            let others = Array(view.commemorations.dropFirst())
            if !others.isEmpty {
                Kicker(theme.t("saint_also"), color: c.inkMuted).padding(.top, 14)
                ForEach(others, id: \.self) { o in
                    HStack(alignment: .top, spacing: 12) {
                        // A small icon only where the saint has one of their own; the general icons would repeat.
                        if o.ownIcon { SaintIcon(icon: o.icon, name: o.entry.name[lang], width: 40) }
                        VStack(alignment: .leading, spacing: 0) {
                            Text(o.entry.name[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            if let life = o.entry.life?.text[lang] { LifeText(text: life, collapsedLines: 3) }
                        }
                    }
                    .padding(.top, 10)
                }
            }

            if !done.isEmpty {
                Kicker(theme.t("calendar_your_day"), color: c.inkMuted).padding(.top, 12)
                ForEach(Array(Set(done.map { "\(model.content.bookName($0.book, lang)) \($0.chapter)" })).sorted().prefix(6), id: \.self) { title in
                    Text("✓ \(title)").textRole(theme.type.bodyMedium).foregroundStyle(c.ink).padding(.top, 3)
                }
            }
        }
    }
}

/** The day in the Gregorian, Julian and Coptic calendars; the Church's own calendar stands out. */
private struct ThreeDates: View {
    @Environment(\.agape) private var theme
    let view: SaintDayView

    private struct DateRow {
        let labelKey: String
        let date: String
        let own: Bool
    }

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let rows = [
            DateRow(labelKey: "calendar_gregorian", date: CalendarText.longDate(view.gregorian, lang), own: view.tradition == .catholic),
            DateRow(labelKey: "calendar_julian", date: CalendarText.longDate(view.julian, lang), own: view.tradition == .easternOrthodox),
            DateRow(labelKey: "calendar_coptic", date: CalendarText.coptic(view.coptic, lang), own: view.tradition == .orientalOrthodox),
        ]
        VStack(alignment: .leading, spacing: 2) {
            ForEach(rows, id: \.labelKey) { row in
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text(theme.t(row.labelKey)).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint).frame(width: 132, alignment: .leading)
                    Text(row.date).textRole(row.own ? theme.type.bodySmall.weight(600) : theme.type.bodySmall)
                        .foregroundStyle(row.own ? c.ink : c.inkMuted)
                }
            }
        }
    }
}

/** A life that folds open when it is longer than a few lines. */
private struct LifeText: View {
    @Environment(\.agape) private var theme
    let text: String
    let collapsedLines: Int
    @State private var open = false

    var body: some View {
        let c = theme.colors
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(text).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                .lineLimit(open ? nil : collapsedLines)
                .padding(.top, 4)
            // About 45 characters to a line on a phone; shorter lives need no button.
            if text.count > collapsedLines * 45 {
                Button(theme.t(open ? "calendar_less" : "calendar_more")) { withAnimation(.snappy) { open.toggle() } }
                    .textRole(theme.type.labelMedium)
                    .tint(c.primary)
                    .buttonStyle(.borderless)
                    .padding(.vertical, 4)
            }
        }
    }
}

/**
 * The readings of the day: from the bundled dataset where it has them (the Roman lectionary, the saints' readings),
 * otherwise, for the Byzantine calendar, from orthocal.info when online.
 */
private struct DayReadings: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let day: CivilDate

    private struct Shown: Hashable {
        let role: String
        let passage: Passage?
        let display: String
    }

    @State private var online: [Shown]?

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        let bundled = model.saints.day(tradition, day).readings.map { Shown(role: $0.role, passage: $0.ref.flatMap { Passage.parse($0) }, display: $0.display) }
        let readings = bundled.isEmpty ? online ?? [] : bundled
        AgapeCard(padding: 0) {
            Kicker(theme.t("calendar_readings")).padding(.horizontal, 18).padding(.top, 18).padding(.bottom, 6)
            if readings.isEmpty {
                Text(theme.t(online == nil && tradition != .catholic ? "calendar_readings_loading" : "calendar_readings_none"))
                    .textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                    .padding(.horizontal, 18).padding(.bottom, 18)
            }
            ForEach(Array(readings.enumerated()), id: \.offset) { i, r in
                if i > 0 { Hairline().padding(.horizontal, 18) }
                Button {
                    if let p = r.passage { nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0)) }
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(theme.t(CalendarText.roleKey(r.role))).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                            Text(r.passage.map { model.content.passageLabel($0, lang) } ?? r.display)
                                .textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            // The full citation when the passage opened is only its first piece.
                            if r.passage != nil, r.display.range(of: #"[,;]|\band\b|\d[a-eA-E]"#, options: .regularExpression) != nil {
                                Text(r.display).textRole(theme.type.bodySmall).foregroundStyle(c.inkFaint)
                            }
                        }
                        Spacer()
                        if r.passage != nil { Image(systemName: "chevron.right").foregroundStyle(c.inkFaint) }
                    }
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .disabled(r.passage == nil)
            }
            if !readings.isEmpty { Spacer().frame(height: 6) }
        }
        .task(id: "\(day)|\(tradition.rawValue)") {
            online = nil
            guard bundled.isEmpty, tradition != .catholic else { online = []; return }
            // orthocal.info for the Eastern Orthodox, api.coptic.io for the Oriental Orthodox (DailyRepository.kt).
            let found = await OnlineReadings.forDay(tradition, day, books: model.content.books) ?? []
            guard !Task.isCancelled else { return }
            online = found.map { Shown(role: $0.role, passage: $0.passage, display: $0.passage.description) }
        }
    }
}

/** Dates as the calendar writes them, in the app's language rather than the phone's. */
enum CalendarText {
    private static func formatter(_ language: AppLanguage, _ template: String? = nil, style: DateFormatter.Style? = nil) -> DateFormatter {
        let f = DateFormatter()
        f.locale = language.locale
        if let style { f.dateStyle = style }
        if let template { f.setLocalizedDateFormatFromTemplate(template) }
        return f
    }

    static func fullDate(_ d: CivilDate, _ language: AppLanguage) -> String {
        formatter(language, style: .full).string(from: d.date)
    }

    static func longDate(_ d: CivilDate, _ language: AppLanguage) -> String {
        formatter(language, style: .long).string(from: d.date)
    }

    static func coptic(_ d: CopticDate, _ language: AppLanguage) -> String {
        "\(d.day) \(d.monthName(dutch: language == .dutch)) \(d.year)"
    }

    static func monthTitle(_ d: CivilDate, _ language: AppLanguage) -> String {
        let name = formatter(language).standaloneMonthSymbols[d.month - 1]
        return name.prefix(1).uppercased() + String(name.dropFirst()) + " \(d.year)"
    }

    /** Monday first, one letter each. */
    static func weekdaySymbols(_ language: AppLanguage) -> [String] {
        let s = formatter(language).veryShortStandaloneWeekdaySymbols ?? ["S", "M", "T", "W", "T", "F", "S"]
        return Array(s[1...]) + [s[0]]
    }

    /** Under the title: the Coptic date for the Oriental Orthodox, the Julian (old style) for the Orthodox. */
    static func secondaryDate(_ tradition: Tradition, _ d: CivilDate, _ language: AppLanguage) -> String? {
        switch tradition {
        case .orientalOrthodox:
            return coptic(LiturgicalCalendar.coptic(d), language)
        case .easternOrthodox:
            let j = LiturgicalCalendar.julian(d)
            let month = formatter(language).shortMonthSymbols[j.month - 1]
            return "\(j.day) \(month) " + (language == .dutch ? "(oude stijl)" : "(old style)")
        case .catholic:
            return nil
        }
    }

    static func roleKey(_ role: String) -> String {
        switch role {
        case "first_reading": "reading_first"
        case "second_reading": "reading_second"
        case "psalm", "psalm_gospel": "reading_psalm"
        case "acclamation": "reading_acclamation"
        case "gospel": "reading_gospel"
        case "epistle", "apostle": "reading_apostle"
        case "old_testament", "vespers": "reading_old_testament"
        case "pauline": "reading_pauline"
        case "catholic_epistle": "reading_catholic_epistle"
        case "acts": "reading_acts"
        case "vespers_psalm": "reading_vespers_psalm"
        case "vespers_gospel": "reading_vespers_gospel"
        case "matins_psalm": "reading_matins_psalm"
        case "matins_gospel": "reading_matins_gospel"
        case "liturgy_psalm": "reading_liturgy_psalm"
        case "liturgy_gospel": "reading_liturgy_gospel"
        case "prophecy": "reading_prophecy"
        case "eleventh_hour_psalm": "reading_eleventh_hour_psalm"
        case "eleventh_hour_gospel": "reading_eleventh_hour_gospel"
        default: "reading_other"
        }
    }
}

extension CivilDate {
    var firstOfMonth: CivilDate { CivilDate(year, month, 1) }

    func plusMonths(_ n: Int) -> CivilDate {
        let index = year * 12 + (month - 1) + n
        return CivilDate(index / 12, index % 12 + 1, 1)
    }
}
