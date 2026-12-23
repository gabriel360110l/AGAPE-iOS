import SwiftUI

/** Text on a plan's cover picture: the warm cream used over pictures everywhere in the app. */
private let onCover = Color(argb: 0xFFF4EEE3)

/** Where a plan the reader has started stands: being read, set aside for another plan, or finished. */
private enum PlanState: Int {
    case active, paused, finished
}

/**
 * The reading plans (PlansScreen in PlanScreens.kt): the plans the reader follows on top, the one being read largest
 * with today's reading one tap away, then every plan as a cover in a row per kind, as on a bookshelf.
 */
struct PlansView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    private struct Mine: Identifiable {
        let plan: PlanDefinition
        let progress: ProgressStore.PlanProgress
        let total: Int
        let state: PlanState
        var id: String { plan.id }
    }

    /** Plans being read first, then paused ones, then finished ones; within each, the one started last on top. */
    private func mine(_ lang: AppLanguage) -> [Mine] {
        model.progress.plans.compactMap { p -> Mine? in
            guard let plan = model.content.plan(p.planId) else { return nil }
            let total = model.content.planDays(plan, model.tradition, lang).count
            let finished = PlanEngine.nextDay(total, completed: p.completedDays) == nil
            let state: PlanState = finished ? .finished : (p.active ? .active : .paused)
            return Mine(plan: plan, progress: p, total: total, state: state)
        }
        .sorted { a, b in a.state != b.state ? a.state.rawValue < b.state.rawValue : a.progress.startedAt > b.progress.startedAt }
    }

    var body: some View {
        let lang = theme.language
        let plans = model.content.plans
        let rows = mine(lang)
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if !rows.isEmpty {
                    Kicker(theme.t("plans_mine")).padding(.leading, 20).padding(.top, 16).padding(.bottom, 8)
                    ForEach(Array(rows.enumerated()), id: \.element.id) { i, m in
                        let next = PlanEngine.nextDay(m.total, completed: m.progress.completedDays)
                        Group {
                            if i == 0, m.state == .active, let next {
                                ActivePlanCard(plan: m.plan, progress: m.progress, total: m.total, next: next)
                            } else {
                                MyPlanCard(plan: m.plan, progress: m.progress, total: m.total, paused: m.state == .paused)
                            }
                        }
                        .padding(.horizontal, 16).padding(.vertical, 4)
                    }
                }
                // The plan for this period of the church year, under the reader's own plans or at the top when there are none.
                if let rec = model.content.recommendedPlan(model.tradition, CivilDate()) {
                    RecommendedPlanCard(rec: rec)
                        .padding(.horizontal, 16).padding(.top, rows.isEmpty ? 16 : 24)
                }
                ForEach(PlanCategory.allCases, id: \.self) { category in
                    let list = plans.filter { $0.category == category }
                    if !list.isEmpty {
                        Kicker(theme.t(category.nameKey)).padding(.leading, 20).padding(.top, 24).padding(.bottom, 10)
                        ScrollView(.horizontal, showsIndicators: false) {
                            LazyHStack(alignment: .top, spacing: 12) {
                                ForEach(list) { plan in PlanTile(plan: plan) }
                            }
                            .padding(.horizontal, 16)
                        }
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .navigationTitle(theme.t("plans_title"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}

/** A plan's cover picture, darkened at the bottom so text on it stays readable, with `overlay` drawn on top. */
private struct PlanCover<Overlay: View>: View {
    @Environment(AppModel.self) private var model
    let planId: String
    @ViewBuilder var overlay: Overlay

    var body: some View {
        ZStack {
            Color(argb: 0xFF14244A)
            BundledImage(path: model.content.planCover(planId)?.file)
            LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.25), .black.opacity(0.72)], startPoint: .top, endPoint: .bottom)
            overlay
        }
        .clipped()
    }
}

/** A small label on a cover: a capsule of dark glass with light text. */
private struct CoverBadge: View {
    @Environment(\.agape) private var theme
    let text: String
    var systemImage: String? = nil

    var body: some View {
        HStack(spacing: 4) {
            if let systemImage { Image(systemName: systemImage).font(.caption2.weight(.semibold)) }
            Text(text).textRole(theme.type.labelMedium)
        }
        .foregroundStyle(onCover)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(.black.opacity(0.42), in: Capsule())
        .overlay(Capsule().strokeBorder(onCover.opacity(0.45), lineWidth: 0.5))
    }
}

/** A plan in the catalogue: its cover with title and length, its daily pace and a short description. */
private struct PlanTile: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let plan: PlanDefinition

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let progress = model.progress.plan(plan.id)
        let length = model.content.planDays(plan, model.tradition, lang).count
        let width = theme.room(232, 0.45)
        Button { nav.open(.plan(plan.id)) } label: {
            VStack(alignment: .leading, spacing: 0) {
                PlanCover(planId: plan.id) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Spacer()
                            badge(progress, total: length)
                        }
                        Spacer()
                        Text(plan.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(onCover)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        Text(theme.t("plan_length", length)).textRole(theme.type.labelMedium).foregroundStyle(onCover.opacity(0.85))
                    }
                    .padding(12)
                }
                .frame(width: width, height: theme.room(172, 0.5))
                .clipShape(theme.cardShape)
                if let pace = plan.dailyPace?[lang] {
                    Text(pace).textRole(theme.type.labelMedium).foregroundStyle(c.accentText).lineLimit(1)
                        .padding(.horizontal, 4).padding(.top, 8)
                }
                Text(plan.description[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .lineLimit(2).multilineTextAlignment(.leading)
                    .padding(.horizontal, 4).padding(.top, 2)
            }
            .frame(width: width, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }

    @ViewBuilder
    private func badge(_ progress: ProgressStore.PlanProgress?, total: Int) -> some View {
        if let progress {
            if PlanEngine.nextDay(total, completed: progress.completedDays) == nil {
                CoverBadge(text: theme.t("plan_finished"), systemImage: "checkmark")
            } else if progress.active {
                CoverBadge(text: theme.t("plans_active"))
            } else {
                CoverBadge(text: theme.t("plans_paused"), systemImage: "pause.fill")
            }
        } else if plan.locked {
            CoverBadge(text: theme.t("plans_badge_quiz"), systemImage: "lock.fill")
        }
    }
}

/** The plan being read, larger: its cover with title and day, how far the reader has come, and today's reading. */
private struct ActivePlanCard: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let progress: ProgressStore.PlanProgress
    let total: Int
    let next: Int

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let count = progress.completedDays.count
        let share = Double(count) / Double(max(total, 1))
        VStack(alignment: .leading, spacing: 0) {
            Button { nav.open(.plan(plan.id)) } label: {
                PlanCover(planId: plan.id) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack { Spacer(); CoverBadge(text: theme.t("plans_active")) }
                        Spacer()
                        Text(plan.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(onCover)
                            .lineLimit(2).multilineTextAlignment(.leading)
                        Text(theme.t("plan_day_of", next, total)).textRole(theme.type.labelMedium).foregroundStyle(onCover.opacity(0.85))
                    }
                    .padding(16)
                }
                .frame(height: theme.room(140, 0.9))
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .lastTextBaseline) {
                    Text(theme.t("plan_progress", count, total)).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                    Spacer()
                    Text(theme.t("plan_percent", Int((share * 100).rounded()))).textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
                }
                ProgressLine(value: share).padding(.top, 8)
                PrimaryButton(title: theme.t("plan_read_today")) { nav.open(.planDay(plan: plan.id, day: next)) }
                    .padding(.top, 16)
            }
            .padding(16)
        }
        .clipShape(theme.cardShape)
        .agapeGlass(.surface, in: theme.cardShape)
    }
}

/**
 * The plan that fits this period of the church year (RecommendedPlanCard on Android): the period's name, the plan's
 * cover, length and pace, and a button that starts it at once, or opens it when the reader has begun it already.
 * Shown in the catalogue and on Home.
 */
struct RecommendedPlanCard: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let rec: SeasonalRecommendation

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let plan = rec.plan
        let progress = model.progress.plan(plan.id)
        let length = model.content.planDays(plan, model.tradition, lang).count
        let facts = [theme.t("plan_length", length), plan.dailyPace?[lang]].compactMap { $0 }.joined(separator: " · ")
        VStack(alignment: .leading, spacing: 0) {
            Button { nav.open(.plan(plan.id)) } label: {
                PlanCover(planId: plan.id) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack { CoverBadge(text: rec.seasonName[lang], systemImage: "calendar"); Spacer() }
                        Spacer()
                        Text(theme.t("plans_recommended")).textRole(theme.type.labelMedium).foregroundStyle(onCover.opacity(0.85))
                        Text(plan.title[lang]).textRole(theme.type.titleLarge).foregroundStyle(onCover)
                            .lineLimit(2).multilineTextAlignment(.leading)
                    }
                    .padding(16)
                }
                .frame(height: theme.room(150, 0.7))
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
            }
            .buttonStyle(PressableStyle())
            VStack(alignment: .leading, spacing: 0) {
                Text(facts).textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
                Text(plan.description[lang]).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                if progress == nil {
                    PrimaryButton(title: theme.t("plan_start")) {
                        model.progress.startPlan(plan.id)
                        nav.open(.planDay(plan: plan.id, day: 1))
                    }
                    .padding(.top, 16)
                } else {
                    Button { nav.open(.plan(plan.id)) } label: {
                        Text(theme.t("plan_open")).textRole(theme.type.labelLarge)
                            .frame(maxWidth: .infinity).padding(.vertical, 1)
                    }
                    .agapeGlassButton()
                    .controlSize(.large)
                    .padding(.top, 16)
                }
            }
            .padding(16)
        }
        .clipShape(theme.cardShape)
        .agapeGlass(.surface, in: theme.cardShape)
    }
}

/** A plan the reader has started: a small cover, where they are, and how far they have come. */
struct MyPlanCard: View {
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let progress: ProgressStore.PlanProgress
    let total: Int
    var paused = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let next = PlanEngine.nextDay(total, completed: progress.completedDays)
        AgapeCard(padding: 12, action: { nav.open(.plan(plan.id)) }) {
            HStack(spacing: 12) {
                PlanCover(planId: plan.id) { EmptyView() }
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(plan.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink).lineLimit(2)
                    HStack(spacing: 6) {
                        if next == nil {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(c.accent).font(.footnote)
                            Text(theme.t("plan_finished")).textRole(theme.type.bodySmall).foregroundStyle(c.primary)
                        } else if let next {
                            Text(theme.t("plan_day_of", next, total)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            if paused {
                                Text("· " + theme.t("plans_paused")).textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                            }
                        }
                    }
                    ProgressLine(value: Double(progress.completedDays.count) / Double(max(total, 1))).padding(.top, 8)
                }
                Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
            }
        }
    }
}

/**
 * One plan (PlanScreen in PlanScreens.kt): its cover, what it asks and covers in the chosen Church, the next reading with
 * how far the reader has come, and its days a week at a time.
 */
struct PlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let planId: String

    @State private var confirmStop = false
    /** The week on show: the one the reader picked, otherwise the one holding the next day. */
    @State private var pickedWeek: Int?

    var body: some View {
        let lang = theme.language
        if let plan = model.content.plan(planId) {
            let days = model.content.planDays(plan, model.tradition, lang)
            let progress = model.progress.plan(planId)
            let done = progress?.completedDays ?? []
            let next = progress == nil ? nil : PlanEngine.nextDay(days.count, completed: done)
            let weeks = PlanEngine.weeks(days.count)
            let week = min(max(pickedWeek ?? PlanEngine.weekOf(next ?? 1), 0), max(weeks.count - 1, 0))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    PlanHeader(plan: plan, length: days.count)
                        .padding(.horizontal, 16).padding(.top, 8)
                    PlanDescription(text: plan.description[lang])
                        .padding(.horizontal, 20).padding(.top, 16)
                    PlanFacts(plan: plan, days: days)
                        .padding(.horizontal, 20)
                    PlanStatus(plan: plan, days: days, progress: progress, next: next)
                        .padding(.horizontal, 16).padding(.top, 16)
                    // Only the plan being followed can remind: a paused or finished plan has nothing to ask for today.
                    if progress?.active == true, next != nil {
                        PlanReminderCard(planId: plan.id)
                            .padding(.horizontal, 16).padding(.top, 12)
                    }
                    PlanWeeks(plan: plan, days: days, progress: progress, next: next, weeks: weeks, week: week) { pickedWeek = $0 }
                    if progress != nil {
                        Button(theme.t("plan_stop")) { confirmStop = true }
                            .quietButton(theme.colors.inkMuted).frame(maxWidth: .infinity).padding(.top, 12)
                    }
                }
                .padding(.bottom, 24)
            }
            .titleInBar(plan.title[lang])
            .toolbar(.visible, for: .navigationBar)
            .alert(theme.t("plan_stop_title"), isPresented: $confirmStop) {
                Button(theme.t("plan_stop"), role: .destructive) { model.progress.stopPlan(planId) }
                Button(theme.t("cancel"), role: .cancel) {}
            } message: {
                Text(theme.t("plan_stop_text"))
            }
        }
    }
}

/** The cover with the plan's kind, title and length on it. */
private struct PlanHeader: View {
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let length: Int

    var body: some View {
        let lang = theme.language
        PlanCover(planId: plan.id) {
            VStack(alignment: .leading, spacing: 8) {
                Spacer()
                Kicker(theme.t(plan.category.nameKey), color: onCover.opacity(0.85))
                Text(plan.title[lang]).textRole(theme.type.headlineLarge).foregroundStyle(onCover)
                    .largeTitle()
                HStack(spacing: 8) {
                    CoverBadge(text: theme.t("plan_length", length))
                    if plan.locked { CoverBadge(text: theme.t("plans_with_quizzes"), systemImage: "lock.fill") }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
        }
        .frame(height: theme.room(240, 0.7))
        .clipShape(theme.cardShape)
    }
}

/** The description, folded to three lines when it is long, with a link to read it all. */
private struct PlanDescription: View {
    @Environment(\.agape) private var theme
    let text: String
    @State private var open = false

    var body: some View {
        let c = theme.colors
        let long = text.count > 180
        VStack(alignment: .leading, spacing: 4) {
            Text(text).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                .lineLimit(long && !open ? 3 : nil)
            if long {
                Button(theme.t(open ? "plan_read_less" : "plan_read_more")) { withAnimation(.easeOut(duration: 0.2)) { open.toggle() } }
                    .quietButton()
            }
        }
    }
}

/** Under the description: what the plan asks a day, what it covers in the chosen Church, and what a lock means. */
private struct PlanFacts: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let days: [PlanDay]

    /** Counted from the plan's own days, so the line follows the canon and the councils this Church receives. */
    private var scope: String? {
        let tradition = model.tradition
        switch plan.generator.type {
        case .CANON, .ORDERED, .SEQUENCE, .PAIRED:
            let key = switch tradition {
            case .easternOrthodox: "plan_scope_canon_eo"
            case .orientalOrthodox: "plan_scope_canon_oo"
            case .catholic: "plan_scope_canon_ca"
            }
            return theme.t(key, PlanEngine.bookCount(days))
        case .COUNCILS:
            let key = switch tradition {
            case .easternOrthodox: "plan_scope_councils_eo"
            case .orientalOrthodox: "plan_scope_councils_oo"
            case .catholic: "plan_scope_councils_ca"
            }
            return theme.t(key, days.count)
        case .FIXED:
            // Fixed days may name a book only some Churches count, such as Psalm 151: say what this tradition gets.
            let named = (plan.generator.fixedDays ?? []).reduce(0) { $0 + $1.readings.count }
            let kept = days.reduce(0) { $0 + $1.readings.count }
            if days.contains(where: { d in d.readings.contains { $0.book == "PSA" && $0.endChapter >= 151 } }) { return theme.t("plan_scope_ps151") }
            if kept < named { return theme.t("plan_scope_left_out") }
            return nil
        case .BOOKS, .TESTAMENT: return nil
        }
    }

    var body: some View {
        let c = theme.colors
        let pace = plan.dailyPace?[theme.language]
        let scopeLine = scope
        if pace != nil || scopeLine != nil || plan.locked {
            VStack(alignment: .leading, spacing: 6) {
                if let pace {
                    Label(pace, systemImage: "clock").textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
                }
                if let scopeLine {
                    Label(scopeLine, systemImage: "books.vertical").textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                }
                if plan.locked {
                    Label(theme.t("plan_locked_explain"), systemImage: "lock").textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 12)
        }
    }
}

/** Start, the next reading with progress and pace, a way back into a paused plan, or the plan finished. */
private struct PlanStatus: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let days: [PlanDay]
    let progress: ProgressStore.PlanProgress?
    let next: Int?

    var body: some View {
        if let progress {
            VStack(spacing: 12) {
                if let next, let day = days.first(where: { $0.number == next }) {
                    if !progress.active {
                        PausedNote { model.progress.resumePlan(plan.id) }
                    }
                    NextReadingCard(plan: plan, day: day, total: days.count, progress: progress, note: PlanEngine.pairingNote(days, day.number)) {
                        nav.open(.planDay(plan: plan.id, day: day.number))
                    }
                } else {
                    PlanFinishedCard(progress: progress, total: days.count)
                }
            }
        } else {
            PrimaryButton(title: theme.t("plan_start")) {
                model.progress.startPlan(plan.id)
                nav.open(.planDay(plan: plan.id, day: 1))
            }
        }
    }
}

/** A plan set aside for another: one line on why, and a button to make it the one being read again. */
private struct PausedNote: View {
    @Environment(\.agape) private var theme
    let resume: () -> Void

    var body: some View {
        let c = theme.colors
        AgapeCard(tonal: true) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "pause.circle").foregroundStyle(c.accentText)
                Text(theme.t("plan_paused_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button(theme.t("plan_resume"), action: resume)
                .quietButton().padding(.top, 8)
        }
    }
}

/**
 * The day to read now, on top: a ring with the share done, how the reader keeps to one day a day, the day's title and
 * readings, and one button (ProgressSummary and UpNextCard on Android, in one card).
 */
private struct NextReadingCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let day: PlanDay
    let total: Int
    let progress: ProgressStore.PlanProgress
    /** Why this day's readings of a parallel plan belong together. */
    var note: L10n? = nil
    let open: () -> Void

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let count = progress.completedDays.count
        let share = Double(count) / Double(max(total, 1))
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center, spacing: 16) {
                ProgressRing(share: share)
                    .frame(width: 76, height: 76)
                VStack(alignment: .leading, spacing: 3) {
                    Kicker(theme.t("plan_next_reading"))
                    Text(theme.t("plan_progress", count, total)).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    PaceLine(progress: progress, total: total)
                    Text(theme.plural("plan_days_left", total - count)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    StartedLine(progress: progress)
                }
            }
            Hairline().padding(.vertical, 14)
            HStack(alignment: .firstTextBaseline) {
                Text(day.title?[lang] ?? theme.t("plan_day", day.number)).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
                Spacer(minLength: 8)
                Text(theme.t("plan_day_of", day.number, total)).textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
            }
            if !day.readings.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(day.readings, id: \.self) { p in
                        Text(model.content.passageLabel(p, lang)).textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .background(c.surface, in: Capsule())
                            .overlay(Capsule().strokeBorder(c.line, lineWidth: 0.5))
                    }
                }
                .padding(.top, 10)
            }
            if let note {
                Text(note[lang]).textRole(theme.type.bodySmall.italic).foregroundStyle(c.inkMuted)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 12)
                    .accessibilityLabel("\(theme.t("plan_pairing_why")) \(note[lang])")
            }
            PrimaryButton(title: theme.t("plan_read_day", day.number), action: open)
                .padding(.top, 16)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(c.surfaceSunken.opacity(0.7), in: theme.cardShape)
        .overlay(theme.cardShape.strokeBorder(c.accent.opacity(0.6), lineWidth: 1.5))
    }
}

/** On schedule, or so many days ahead or behind one day a day since the plan was started. */
private struct PaceLine: View {
    @Environment(\.agape) private var theme
    let progress: ProgressStore.PlanProgress
    let total: Int

    var body: some View {
        let c = theme.colors
        let pace = PlanEngine.pace(startedOn: progress.startedAt, today: Date(), completed: progress.completedDays.count, totalDays: total)
        let text = pace < 0 ? theme.plural("plan_behind", -pace) : pace > 0 ? theme.plural("plan_ahead", pace) : theme.t("plan_on_track")
        Text(text).textRole(theme.type.bodyMedium).fontWeight(.medium).foregroundStyle(pace < 0 ? c.accentText : c.primary)
    }
}

/** "Started 20 Dec 2026". */
private struct StartedLine: View {
    @Environment(\.agape) private var theme
    let progress: ProgressStore.PlanProgress

    var body: some View {
        let day = progress.startedAt.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted).locale(theme.language.locale))
        Text(theme.t("plan_started_on", day)).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.inkFaint)
    }
}

/** A finished plan: the full ring, and when it was started. */
private struct PlanFinishedCard: View {
    @Environment(\.agape) private var theme
    let progress: ProgressStore.PlanProgress
    let total: Int

    var body: some View {
        let c = theme.colors
        AgapeCard {
            HStack(spacing: 16) {
                ProgressRing(share: 1).frame(width: 64, height: 64)
                VStack(alignment: .leading, spacing: 3) {
                    Text(theme.t("plan_finished")).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                    Text(theme.t("plan_progress", progress.completedDays.count, total)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    StartedLine(progress: progress)
                }
            }
        }
    }
}

/** A thin ring that fills clockwise from the top, with the share done in its middle. */
private struct ProgressRing: View {
    @Environment(\.agape) private var theme
    let share: Double

    var body: some View {
        let c = theme.colors
        let value = min(max(share, 0), 1)
        ZStack {
            Circle().stroke(c.surfaceSunken, lineWidth: 7)
            Circle().trim(from: 0, to: value)
                .stroke(c.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(theme.t("plan_percent", Int((value * 100).rounded()))).textRole(theme.type.titleMedium).fontWeight(.semibold).foregroundStyle(c.ink)
                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 5)
        }
        .padding(3.5)
        .animation(.easeOut(duration: 0.4), value: value)
        .accessibilityElement(children: .combine)
    }
}

/**
 * The days a week at a time: a heading with the week's range and where it begins, a row of weeks to pick from, and the
 * picked week's days in one card, with a heading where a new book starts in the generated plans.
 */
private struct PlanWeeks: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let days: [PlanDay]
    let progress: ProgressStore.PlanProgress?
    let next: Int?
    let weeks: [ClosedRange<Int>]
    let week: Int
    let pick: (Int) -> Void

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let generated = PlanEngine.isGenerated(plan)
        // Generated plans have no day titles: each week is named after its first reading, its chip after the book.
        let firsts = generated ? weeks.map { PlanEngine.firstReading(days, $0) } : []
        let bookStarts = generated ? PlanEngine.bookStarts(days) : [:]
        let done = progress?.completedDays ?? []
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .lastTextBaseline) {
                Kicker(theme.t("plan_days_title"))
                Spacer(minLength: 8)
                if let range = weeks[safe: week] {
                    Text(rangeLabel(range, first: firsts[safe: week] ?? nil, lang))
                        .textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted).lineLimit(1)
                }
            }
            .padding(.horizontal, 20).padding(.top, 24).padding(.bottom, 8)

            if weeks.count > 1 {
                WeekStrip(weeks: weeks, books: firsts.map { $0.map { model.content.bookName($0.book, lang) } },
                          selected: week, done: done, next: next, pick: pick)
            }

            if let range = weeks[safe: week] {
                VStack(alignment: .leading, spacing: 0) {
                    Text(theme.t("plan_week", week + 1)).textRole(theme.type.titleLarge).foregroundStyle(c.ink)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.horizontal, 18).padding(.top, 14).padding(.bottom, 4)
                    let notes = model.progress.planNotes(plan.id)
                    ForEach(days.filter { range.contains($0.number) }) { day in
                        if let books = bookStarts[day.number] {
                            BookHeading(names: books.map { model.content.bookName($0, lang) })
                        } else {
                            Hairline().padding(.leading, 66).padding(.trailing, 18)
                        }
                        DayRow(plan: plan, day: day, done: done.contains(day.number), isNext: day.number == next,
                               unlocked: progress != nil && PlanEngine.isUnlocked(plan, day.number, completed: done),
                               note: notes[day.number])
                    }
                }
                .padding(.bottom, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .agapeGlass(.surface, in: theme.cardShape)
                .padding(.horizontal, 16).padding(.top, 10)

                if weeks.count > 1 {
                    WeekStepper(week: week, count: weeks.count, pick: pick).padding(.horizontal, 16).padding(.top, 6)
                }
            }
        }
        .animation(.easeOut(duration: 0.2), value: week)
    }

    private func rangeLabel(_ range: ClosedRange<Int>, first: Passage?, _ lang: AppLanguage) -> String {
        guard let first else { return theme.t("plan_days_range", range.lowerBound, range.upperBound) }
        let from = model.content.passageLabel(Passage(first.book, first.chapter), lang)
        return theme.t("plan_days_range_from", range.lowerBound, range.upperBound, from)
    }
}

/** A row of weeks: each a chip with its number, the book it begins in, and a little bar of how many of its days are done. */
private struct WeekStrip: View {
    @Environment(\.agape) private var theme
    let weeks: [ClosedRange<Int>]
    let books: [String?]
    let selected: Int
    let done: Set<Int>
    let next: Int?
    let pick: (Int) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                // Not lazy, so the strip can be brought to any week at once (see ReaderView).
                HStack(spacing: 8) {
                    ForEach(Array(weeks.enumerated()), id: \.offset) { i, range in
                        WeekChip(number: i + 1, book: books[safe: i] ?? nil,
                                 count: range.filter { done.contains($0) }.count, size: range.count,
                                 selected: i == selected, holdsNext: next.map { range.contains($0) } ?? false) { pick(i) }
                            .id(i)
                    }
                }
                .padding(.horizontal, 16).padding(.vertical, 2)
            }
            .onAppear { proxy.scrollTo(selected, anchor: .center) }
            .onChange(of: selected) { _, new in withAnimation { proxy.scrollTo(new, anchor: .center) } }
        }
    }
}

private struct WeekChip: View {
    @Environment(\.agape) private var theme
    let number: Int
    let book: String?
    let count: Int
    let size: Int
    let selected: Bool
    let holdsNext: Bool
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        let ink = selected ? c.onPrimary : c.ink
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(theme.t("plan_week", number)).textRole(theme.type.labelLarge).foregroundStyle(ink)
                    if count == size {
                        Image(systemName: "checkmark").font(.caption2.weight(.bold)).foregroundStyle(selected ? c.onPrimary : c.accent)
                    }
                }
                if let book {
                    Text(book).textRole(theme.type.labelSmall).foregroundStyle(selected ? c.onPrimary.opacity(0.85) : c.inkMuted).lineLimit(1)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(selected ? c.onPrimary.opacity(0.25) : c.surfaceSunken)
                        Capsule().fill(selected ? c.onPrimary : c.accent).frame(width: g.size.width * Double(count) / Double(max(size, 1)))
                    }
                }
                .frame(height: 3).padding(.top, 4)
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .frame(width: theme.room(book == nil ? 84 : 104), alignment: .leading)
            .background(selected ? c.primary : c.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(selected ? c.primary : holdsNext ? c.accent : c.line, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/** Previous and next week under the week's card. */
private struct WeekStepper: View {
    @Environment(\.agape) private var theme
    let week: Int
    let count: Int
    let pick: (Int) -> Void

    var body: some View {
        HStack {
            if week > 0 {
                Button { pick(week - 1) } label: { Label(theme.t("plan_week", week), systemImage: "chevron.left") }
            }
            Spacer()
            if week < count - 1 {
                Button { pick(week + 1) } label: {
                    HStack(spacing: 4) { Text(theme.t("plan_week", week + 2)); Image(systemName: "chevron.right") }
                }
            }
        }
        .quietButton()
        .padding(.horizontal, 4)
    }
}

/** A heading inside the week's card where a new book begins, so a long plan reads as Genesis, Exodus ... */
private struct BookHeading: View {
    @Environment(\.agape) private var theme
    let names: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Hairline()
            Kicker(names.joined(separator: " · "))
                .padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 2)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

/** One day of a plan: its number in a ring that fills when done, its title and readings, and the reader's note. */
private struct DayRow: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let plan: PlanDefinition
    let day: PlanDay
    let done: Bool
    let isNext: Bool
    let unlocked: Bool
    let note: String?

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let readings = day.readings.map { model.content.passageLabel($0, lang) }.joined(separator: " · ")
        // Generated days have no title: the readings are the title then.
        let title = day.title?[lang] ?? (readings.isEmpty ? theme.t("plan_day", day.number) : readings)
        let subtitle = day.title == nil ? theme.t("plan_day", day.number) : readings
        Button { nav.open(.planDay(plan: plan.id, day: day.number)) } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(done ? c.accent : .clear)
                    Circle().strokeBorder(done ? c.accent : isNext ? c.primary : c.line, lineWidth: isNext ? 2 : 1)
                    if done {
                        Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(c.onAccent)
                    } else {
                        Text("\(day.number)").textRole(theme.type.labelMedium).foregroundStyle(isNext ? c.primary : c.inkMuted)
                            .lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 4)
                    }
                }
                .frame(width: theme.room(34, 0.5), height: theme.room(34, 0.5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.titleSmall).foregroundStyle(c.ink).lineLimit(2).multilineTextAlignment(.leading)
                    Text(subtitle).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(2).multilineTextAlignment(.leading)
                    if let note, !note.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "square.and.pencil").font(.system(size: 12)).foregroundStyle(c.accent)
                                .accessibilityLabel(theme.t("plan_note_has"))
                            Text(note).textRole(theme.type.bodySmall.italic).foregroundStyle(c.inkMuted).lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 8)
                if isNext {
                    Text(theme.t("plan_next_badge")).textRole(theme.type.labelSmall).foregroundStyle(c.onPrimary)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(c.primary, in: Capsule())
                } else if plan.locked && !unlocked && !done && day.number > 1 {
                    Image(systemName: "lock").font(.footnote).foregroundStyle(c.inkFaint)
                        .accessibilityLabel(theme.t("plans_with_quizzes"))
                }
            }
            .padding(.horizontal, 18).padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
        .disabled(!unlocked)
        .opacity(unlocked || done ? 1 : 0.6)
    }
}

/** "Why this combination?": one quiet card above the readings while a pairing of a parallel plan runs (PairingNote on Android). */
private struct PairingNote: View {
    @Environment(\.agape) private var theme
    let text: String

    var body: some View {
        let c = theme.colors
        VStack(alignment: .leading, spacing: 4) {
            Kicker(theme.t("plan_pairing_why"))
            Text(text).textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(c.accent.opacity(0.08), in: theme.cardShape)
        .overlay(theme.cardShape.strokeBorder(c.accent.opacity(0.35), lineWidth: 0.5))
        .accessibilityElement(children: .combine)
    }
}

/**
 * "Daily reminder": a switch and the time it rings (08:00 until changed). Permission to notify is asked only when the
 * reader switches it on. The reminder opens this plan, and stops by itself when the plan is paused, finished or stopped
 * (Reminders.syncPlanReminder). PlanReminderCard on Android.
 */
private struct PlanReminderCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let planId: String
    @State private var denied = false

    var body: some View {
        let c = theme.colors
        let s = model.settings
        let on = s.planReminderPlan == planId
        let time = PlanReminder.clock(s.planReminderMinutes)
        AgapeCard {
            Toggle(isOn: Binding(get: { on }, set: { toggle($0) })) {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: on ? "bell.fill" : "bell").foregroundStyle(c.accentText).frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(theme.t("plan_reminder")).textRole(theme.type.titleSmall).foregroundStyle(c.ink)
                        Text(theme.t(on ? "plan_reminder_on" : "plan_reminder_hint", time))
                            .textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .tint(c.primary)
            if on {
                DatePicker(theme.t("plan_reminder_time"), selection: Binding(get: {
                    Calendar.current.date(bySettingHour: s.planReminderMinutes / 60, minute: s.planReminderMinutes % 60, second: 0, of: Date()) ?? Date()
                }, set: { d in
                    let parts = Calendar.current.dateComponents([.hour, .minute], from: d)
                    s.planReminderMinutes = (parts.hour ?? 8) * 60 + (parts.minute ?? 0)
                    Reminders.syncPlanReminder(settings: s, content: model.content)
                }), displayedComponents: .hourAndMinute)
                .textRole(theme.type.bodyMedium).foregroundStyle(c.ink)
                .tint(c.primary)
                .padding(.top, 8)
            }
            if denied && !on {
                Text(theme.t("plan_reminder_denied")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
            }
        }
        .animation(.easeOut(duration: 0.2), value: on)
    }

    private func toggle(_ enable: Bool) {
        let s = model.settings
        guard enable else {
            s.planReminderPlan = nil
            Reminders.syncPlanReminder(settings: s, content: model.content)
            return
        }
        Task { @MainActor in
            // The words about a refusal stand under the switch itself.
            let granted = await Reminders.requestPermission(s.language, leadsToSettings: false)
            denied = !granted
            guard granted else { return }
            s.planReminderPlan = planId
            Reminders.syncPlanReminder(settings: s, content: model.content)
        }
    }
}

/** One day of a plan: its readings, then the quiz that opens the next day, or the button that completes it. */
struct PlanDayView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let planId: String
    let day: Int

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let plan = model.content.plan(planId) {
            let days = model.content.planDays(plan, model.tradition, lang)
            if let planDay = days.first(where: { $0.number == day }) {
                let progress = model.progress.plan(planId)
                let quizKey = model.content.quizKey(plan, planDay)
                let quizPassed = quizKey.map { model.progress.quizPassed($0) } ?? false
                let needsQuiz = plan.locked && quizKey != nil && !quizPassed
                let isDone = progress?.completedDays.contains(day) == true
                let title = planDay.title?[lang] ?? theme.t("plan_day", day)
                let council = planDay.councilId.flatMap { model.content.council($0) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(plan.title[lang]).textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
                        if council == nil { Text(title).textRole(theme.type.headlineMedium).foregroundStyle(c.ink) }
                        // A parallel plan says, while a pairing runs, why its two parts are read together.
                        if let note = PlanEngine.pairingNote(days, day) {
                            PairingNote(text: note[lang])
                        }
                        // A day of the councils plan tells the whole council, with its own card of Scripture.
                        if let council {
                            CouncilBody(council: council).padding(.top, 4)
                        } else {
                            readings(planDay).padding(.top, 4)
                        }

                        if progress != nil {
                            PlanNoteCard(planId: planId, day: day, label: "\(plan.title[lang]) · \(title)")
                        }

                        Group {
                            if isDone {
                                Text(theme.t("plan_day_done")).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                            } else if progress == nil {
                                Text(theme.t("plan_not_started")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                            } else if needsQuiz, let quizKey {
                                Text(theme.t("plan_quiz_required")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                                PrimaryButton(title: theme.t("reader_take_quiz")) {
                                    nav.open(.quiz(key: quizKey, title: title, plan: planId, day: day))
                                }
                            } else {
                                PrimaryButton(title: theme.t("plan_complete_day")) {
                                    model.progress.completePlanDay(planId, day, totalDays: days.count, title: "\(plan.title[lang]) · \(title)")
                                    dismiss()
                                }
                                if let quizKey, !quizPassed {
                                    Button(theme.t("plan_optional_quiz")) { nav.open(.quiz(key: quizKey, title: title)) }
                                        .quietButton().frame(maxWidth: .infinity)
                                }
                            }
                        }
                        .padding(.top, 8)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 8).padding(.bottom, 24)
                }
                .navigationTitle(theme.t("plan_day_of", day, days.count))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar(.visible, for: .navigationBar)
            }
        }
    }

    /** The day's readings, each opening the reader; one that is read has a check. */
    private func readings(_ planDay: PlanDay) -> some View {
        let c = theme.colors
        return AgapeCard {
            Kicker(theme.t("plan_readings"))
            ForEach(planDay.readings, id: \.self) { p in
                Button {
                    nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                } label: {
                    HStack {
                        Text(model.content.passageLabel(p, theme.language)).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                        if model.progress.isRead(p.book, p.chapter) {
                            Image(systemName: "checkmark").font(.footnote).foregroundStyle(c.accent)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(c.inkFaint)
                    }
                    .padding(.vertical, 10)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableStyle())
            }
        }
    }
}

/**
 * The reader's own reflection on a plan day: what struck them, a question or a prayer (PlanDayScreen.kt). Saved with a
 * button, and also when the page closes, so nothing typed is lost.
 */
private struct PlanNoteCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    let planId: String
    let day: Int
    let label: String

    @State private var text: String?

    private var saved: String { model.progress.planNote(planId, day) }

    var body: some View {
        let c = theme.colors
        let current = (text ?? saved).trimmingCharacters(in: .whitespacesAndNewlines)
        AgapeCard {
            HStack(spacing: 8) {
                Image(systemName: "square.and.pencil").foregroundStyle(c.accent)
                Kicker(theme.t("plan_note_title"))
            }
            Text(theme.t("plan_note_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            TextField(theme.t("plan_note_placeholder"), text: Binding(get: { text ?? saved }, set: { text = $0 }), axis: .vertical)
                .lineLimit(3...10)
                .textRole(theme.type.bodyLarge)
                .padding(12)
                .background(c.surfaceSunken, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.top, 10)
            HStack {
                Spacer()
                if current != saved {
                    Button(theme.t("save"), action: save).quietButton()
                } else if !saved.isEmpty {
                    Text("✓ " + theme.t("plan_note_saved")).textRole(theme.type.labelMedium).foregroundStyle(c.primary)
                }
            }
            .padding(.top, 8)
        }
        .onDisappear(perform: save)
    }

    private func save() {
        guard let text, text.trimmingCharacters(in: .whitespacesAndNewlines) != saved else { return }
        model.progress.savePlanNote(planId, day, text, title: label)
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? { indices.contains(index) ? self[index] : nil }
}
