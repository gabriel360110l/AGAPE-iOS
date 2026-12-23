import SwiftUI

/**
 * The church calendar (CalendarScreen.kt): a Week · Month choice, a compact grid with clear day numbers, a soft gold
 * circle on feasts, a short bar on fast days and a small ring on the days you read or prayed; under it the chosen day
 * with its date in the Church's own calendar, feasts, the saint of the day with icon and life, and the readings,
 * folded to a short summary. What the marks mean waits behind the (i). Swipe sideways to change week or month.
 */
struct CalendarView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private enum Mode: Hashable { case week, month }

    @State private var today = CivilDate()
    @State private var month = CivilDate().firstOfMonth
    @State private var selected = CivilDate()
    @State private var mode: Mode = .month
    @State private var info = false
    @State private var learnOpen = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        if let second = CalendarText.secondaryDate(tradition, today, lang) { Kicker(second) }
                        Text(theme.t("calendar_title")).textRole(theme.type.displaySmall).foregroundStyle(c.ink)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Spacer()
                    InfoButton { info = true }
                }
                .padding(.leading, 20).padding(.trailing, 8).padding(.top, 8).padding(.bottom, 8)

                // Week or month, and a way back to today.
                HStack(spacing: 12) {
                    Picker("", selection: $mode) {
                        Text(theme.t("calendar_view_week")).tag(Mode.week)
                        Text(theme.t("calendar_view_month")).tag(Mode.month)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 220)
                    Spacer()
                    if selected != today || month != today.firstOfMonth {
                        Button(theme.t("calendar_today")) { select(today) }
                            .textRole(theme.type.labelLarge)
                            .tint(c.primary)
                            .buttonStyle(.borderless)
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 10)

                VStack(spacing: 0) {
                    bar
                    weekdayRow
                    let rows = mode == .week ? [CalendarGrid.weekOf(selected)] : CalendarGrid.weeksOf(month)
                    VStack(spacing: 2) {
                        ForEach(rows, id: \.first) { row in
                            HStack(spacing: 0) {
                                ForEach(row, id: \.self) { d in cell(d) }
                            }
                        }
                    }
                    .id(mode == .week ? "w\(CalendarGrid.weekOf(selected).first!)" : "m\(month)")
                    .transition(.opacity)
                    .sensoryFeedback(.selection, trigger: selected)
                }
                .padding(.horizontal, 8).padding(.top, 4).padding(.bottom, 10)
                .agapeGlass(.surface, in: theme.cardShape)
                .padding(.horizontal, 16)
                .simultaneousGesture(
                    DragGesture(minimumDistance: 30).onEnded { g in
                        guard abs(g.translation.width) > abs(g.translation.height) else { return }
                        move(g.translation.width < 0 ? 1 : -1)
                    }
                )

                VStack(alignment: .leading, spacing: 12) {
                    DayDetails(day: selected)
                    DayReadings(day: selected)
                    ThreeDatesCard(day: selected)
                    YourDay(day: selected)
                    learn
                }
                .padding(.horizontal, 16).padding(.top, 14)
            }
            // Room for the floating tab bar, so the last card (the saint of the day, the readings) is never under it.
            .padding(.bottom, 120)
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $info) { CalendarInfoSheet(tradition: tradition) }
        .onAppear {
            // A new day since the tab was last open.
            let now = CivilDate()
            if now != today { today = now; selected = now; month = now.firstOfMonth }
        }
    }

    private func select(_ d: CivilDate) {
        animate { selected = d; month = d.firstOfMonth }
    }

    private func animate(_ change: () -> Void) {
        if reduceMotion { change() } else { withAnimation(.snappy) { change() } }
    }

    /** Previous · this week or month · next. */
    private var bar: some View {
        let c = theme.colors
        let week = mode == .week
        return HStack {
            arrow("chevron.left", theme.t(week ? "calendar_previous_week" : "calendar_previous")) { move(-1) }
            Spacer()
            Text(week ? CalendarText.weekTitle(CalendarGrid.weekOf(selected), theme.language) : CalendarText.monthTitle(month, theme.language))
                .textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                .contentTransition(.opacity)
            Spacer()
            arrow("chevron.right", theme.t(week ? "calendar_next_week" : "calendar_next")) { move(1) }
        }
    }

    private var weekdayRow: some View {
        let c = theme.colors
        let symbols = CalendarText.weekdaySymbols(theme.language)
        return HStack(spacing: 0) {
            // Indexed: the one-letter names repeat (T, T, S, S).
            ForEach(Array(symbols.enumerated()), id: \.offset) { i, s in
                Text(s).textRole(theme.type.labelSmall)
                    .foregroundStyle(i == 6 ? c.accentText : c.inkFaint)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 4)
        .accessibilityHidden(true)
    }

    private func cell(_ d: CivilDate) -> some View {
        let tradition = model.tradition
        let feast = LiturgicalCalendar.feasts(tradition, d).contains { $0.rank != .season }
        let fast = Fasting.rule(tradition, d).level
        return DayCell(day: d, inMonth: mode == .week || d.month == month.month, isToday: d == today, isSelected: d == selected,
                       feast: feast, fast: fast.isFast ? (fast >= .strict ? 2 : 1) : 0,
                       active: model.progress.activeDays.contains(Streaks.dayNumber(d.date))) {
            select(d)
        }
    }

    private func arrow(_ systemImage: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(theme.colors.ink)
                .frame(width: 40, height: 40)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private func move(_ step: Int) {
        animate {
            if mode == .week {
                selected = selected.plusDays(7 * step)
                month = selected.firstOfMonth
            } else {
                month = month.plusMonths(step)
            }
        }
    }

    /** How to pray, fasting, the church year and more, folded under the day (CalendarScreen.kt). */
    @ViewBuilder private var learn: some View {
        let c = theme.colors
        let lang = theme.language
        let articles = model.content.calendarArticles(model.tradition)
        if !articles.isEmpty {
            CollapsibleCard(title: theme.t("calendar_learn"), summary: theme.t("calendar_learn_intro"), open: $learnOpen) {
                ForEach(Array(articles.enumerated()), id: \.element.id) { i, a in
                    if i > 0 { Hairline().padding(.horizontal, 18) }
                    Button { nav.open(.article(a.id)) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                Text(a.summary[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                        }
                        .padding(.horizontal, 18).padding(.vertical, 10)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(PressableStyle())
                }
            }
        }
    }
}

/**
 * One day: the civil number, clear; a feast fills the circle softly in gold, a fast day has a short bar beneath (longer
 * on a strict fast) and a day the reader read or prayed a small ring. Today has a gold ring; the chosen day is filled.
 * The Julian or Coptic date is not repeated in every cell: it stands in full above the chosen day's details.
 */
private struct DayCell: View {
    @Environment(\.agape) private var theme
    let day: CivilDate
    let inMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    let feast: Bool
    /** 0 no fast, 1 a fast day, 2 a strict fast. */
    let fast: Int
    let active: Bool
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        let sunday = day.isoWeekday == 7
        let number: Color = isSelected ? c.onPrimary : !inMonth ? c.inkFaint.opacity(0.45) : feast ? c.accentText : sunday ? c.primary : c.ink
        Button(action: action) {
            VStack(spacing: 3) {
                Text("\(day.day)")
                    .font(.system(size: 16, weight: isSelected || isToday ? .semibold : .medium, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(number)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(isSelected ? c.primary : feast && inMonth ? c.accent.opacity(c.isDark ? 0.22 : 0.16) : .clear))
                    .overlay(Circle().stroke(isToday && !isSelected ? c.accent : .clear, lineWidth: 1.5))
                HStack(spacing: 3) {
                    if fast > 0 && inMonth {
                        Capsule().fill(c.primary.opacity(fast == 2 ? 0.95 : 0.6)).frame(width: fast == 2 ? 14 : 10, height: 3)
                    }
                    if active && inMonth { Circle().stroke(c.inkMuted, lineWidth: 1).frame(width: 4, height: 4) }
                }
                .frame(height: 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityLabel(CalendarText.fullDate(day, theme.language))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/** The chosen day: its icon large, the date (and the Church's own), feasts, who is remembered and their life, then the others. */
private struct DayDetails: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let day: CivilDate
    @State private var othersOpen = false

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
        // The day's own icon, else the icon of All Saints, so the day never shows an empty frame.
        let icon = view.icon ?? model.saints.generalIcon
        let life = principal?.entry.life?.text[lang] ?? ""
        VStack(alignment: .leading, spacing: 12) {
            AgapeCard(padding: 0) {
                HStack(alignment: .top, spacing: 16) {
                    SaintIcon(icon: icon, name: (principal?.entry.name ?? feasts.first?.name)?[lang] ?? "", width: 112)
                    VStack(alignment: .leading, spacing: 0) {
                        Kicker(CalendarText.fullDate(day, lang))
                        // The day in the tradition's own calendar, once and in full, instead of a number in every cell.
                        if let second = CalendarText.secondaryDate(tradition, day, lang) {
                            Text(second).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted).padding(.top, 3)
                        }
                        VStack(alignment: .leading, spacing: 4) {
                            ForEach(feasts, id: \.self) { f in
                                Text(f.name[lang])
                                    .textRole(f.rank == .season ? theme.type.titleSmall : theme.type.titleLarge)
                                    .foregroundStyle(f.rank == .season ? c.accentText : c.primary)
                            }
                            if let principal {
                                Text(principal.entry.name[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.vertical, 10)
                        DayStatusPill(day: day, tradition: tradition)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(16)
                if !life.isEmpty {
                    Hairline().padding(.horizontal, 16)
                    VStack(alignment: .leading, spacing: 0) {
                        Kicker(theme.t("calendar_life"), color: c.inkMuted)
                        LifeText(text: life, collapsedLines: 4, role: theme.type.bodyLarge, ink: c.ink)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 12)
                }
                // Said only when the picture is not of the day's own saint; the icons' makers are under About AGAPE.
                if view.icon == nil, icon != nil {
                    Text(theme.t("calendar_general_icon")).textRole(theme.type.labelSmall).foregroundStyle(c.inkFaint)
                        .padding(.horizontal, 16).padding(.bottom, 12)
                }
            }

            // Everyone else remembered on this day, folded to their names.
            let others = Array(view.commemorations.dropFirst())
            if !others.isEmpty {
                CollapsibleCard(title: theme.t("saint_also"), summary: others.map { $0.entry.name[lang] }.joined(separator: " · "), open: $othersOpen) {
                    ForEach(Array(others.enumerated()), id: \.offset) { i, o in
                        if i > 0 { Hairline().padding(.horizontal, 18).padding(.top, 10) }
                        HStack(alignment: .top, spacing: 12) {
                            // A small icon only where the saint has one of their own; the general icons would repeat.
                            if o.ownIcon { SaintIcon(icon: o.icon, name: o.entry.name[lang], width: 40) }
                            VStack(alignment: .leading, spacing: 0) {
                                Text(o.entry.name[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                if let life = o.entry.life?.text[lang] { LifeText(text: life, collapsedLines: 3) }
                            }
                        }
                        .padding(.horizontal, 18).padding(.top, 10)
                    }
                }
            }
        }
        .onChange(of: day) { _, _ in othersOpen = false }
    }
}

/** The date in the three calendars, folded to the civil date and the Church's own. */
private struct ThreeDatesCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let day: CivilDate
    @State private var open = false

    var body: some View {
        let lang = theme.language
        let view = model.saints.day(model.tradition, day)
        let summary = [CalendarText.longDate(day, lang), CalendarText.secondaryDate(model.tradition, day, lang)]
            .compactMap { $0 }.joined(separator: " · ")
        CollapsibleCard(title: theme.t("calendar_three_dates"), summary: summary, open: $open) {
            ThreeDates(view: view).padding(.horizontal, 18)
        }
    }
}

/** What the reader did on this day: the chapters read. */
private struct YourDay: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let day: CivilDate

    var body: some View {
        let lang = theme.language
        let done = model.progress.chaptersRead(onDay: Streaks.dayNumber(day.date))
        if !done.isEmpty {
            AgapeCard(tonal: true) {
                Kicker(theme.t("calendar_your_day"), color: theme.colors.inkMuted)
                ForEach(Array(Set(done.map { "\(model.content.bookName($0.book, lang)) \($0.chapter)" })).sorted().prefix(6), id: \.self) { title in
                    Text("✓ \(title)").textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.ink).padding(.top, 3)
                }
            }
        }
    }
}

/** What the marks mean and which calendar the second date is (CalendarInfoSheet). */
private struct CalendarInfoSheet: View {
    @Environment(\.agape) private var theme
    let tradition: Tradition

    var body: some View {
        let c = theme.colors
        InfoSheet(title: theme.t("calendar_info_title")) {
            InfoSection(heading: theme.t("calendar_info_legend")) {
                legend(theme.t("calendar_legend_feast")) { Circle().fill(c.accent.opacity(0.3)).frame(width: 14, height: 14) }
                legend(theme.t("calendar_legend_fast")) { Capsule().fill(c.primary.opacity(0.7)).frame(width: 12, height: 3) }
                legend(theme.t("calendar_legend_active")) { Circle().stroke(c.inkMuted, lineWidth: 1.2).frame(width: 6, height: 6) }
                legend(theme.t("calendar_today")) { Circle().stroke(c.accent, lineWidth: 1.5).frame(width: 14, height: 14) }
            }
            InfoSection(theme.t("calendar_info_dates_heading"), theme.t(datesKey))
        }
    }

    /** The Eastern Orthodox, Oriental Orthodox and Catholic calendars each have their own explanation. */
    private var datesKey: String {
        switch tradition {
        case .easternOrthodox: "calendar_info_dates_eo"
        case .orientalOrthodox: "calendar_info_dates_oo"
        case .catholic: "calendar_info_dates_ca"
        }
    }

    private func legend<Mark: View>(_ text: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 10) {
            mark().frame(width: 18)
            Text(text).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
        }
        .padding(.top, 6)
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
    var role: TextRole? = nil
    var ink: Color? = nil
    @State private var open = false

    var body: some View {
        let c = theme.colors
        if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Text(text).textRole(role ?? theme.type.bodyMedium).foregroundStyle(ink ?? c.inkMuted)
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
    @State private var open = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let tradition = model.tradition
        let bundled = model.saints.day(tradition, day).readings.map { Shown(role: $0.role, passage: $0.ref.flatMap { Passage.parse($0) }, display: $0.display) }
        let readings = bundled.isEmpty ? online ?? [] : bundled
        let empty = theme.t(online == nil && tradition != .catholic ? "calendar_readings_loading" : "calendar_readings_none")
        // Closed, the card names the readings in one line (Apostle: Romans 5:1-10 · Gospel: Matthew 6:22-33).
        let summary = readings.isEmpty ? empty : readings.map { r in
            theme.t(CalendarText.roleKey(r.role)) + ": " + (r.passage.map { model.content.passageLabel($0, lang) } ?? r.display)
        }.joined(separator: " · ")
        CollapsibleCard(title: theme.t("calendar_daily_readings"), summary: summary,
                        open: Binding(get: { open || readings.isEmpty }, set: { open = $0 })) {
            if readings.isEmpty {
                Text(empty).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted).padding(.horizontal, 18)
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
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
                .disabled(r.passage == nil)
            }
        }
        .task(id: "\(day)|\(tradition.rawValue)") {
            online = nil
            open = false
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

    /** "1 – 7 Dec 2026", or "29 Dec 2026 – 4 Jan 2027" across a year. */
    static func weekTitle(_ week: [CivilDate], _ language: AppLanguage) -> String {
        guard let a = week.first, let b = week.last else { return "" }
        let dm = formatter(language, "d MMM"), dmy = formatter(language, "d MMM yyyy")
        if a.year != b.year { return "\(dmy.string(from: a.date)) – \(dmy.string(from: b.date))" }
        if a.month == b.month { return "\(a.day) – \(dmy.string(from: b.date))" }
        return "\(dm.string(from: a.date)) – \(dmy.string(from: b.date))"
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
