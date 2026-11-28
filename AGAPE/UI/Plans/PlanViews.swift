import SwiftUI

/** All reading plans by category, with the active one and the finished ones marked (PlansScreen in PlanScreens.kt). */
struct PlansView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        let plans = model.content.plans
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                let mine = model.progress.plans.filter(\.active).compactMap { p in model.content.plan(p.planId).map { ($0, p) } }
                if !mine.isEmpty {
                    Kicker(theme.t("plans_mine")).padding(.leading, 20).padding(.top, 16).padding(.bottom, 4)
                    ForEach(mine, id: \.0.id) { plan, p in
                        let total = model.content.planDays(plan, model.tradition, lang).count
                        let share = Double(p.completedDays.count) / Double(max(total, 1))
                        AgapeCard(action: { nav.open(.plan(plan.id)) }) {
                            Text(plan.title[lang]).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                            HStack(alignment: .lastTextBaseline) {
                                Text(theme.t("plan_progress", p.completedDays.count, total)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                                Spacer()
                                Text(theme.t("plan_percent", Int((share * 100).rounded()))).textRole(theme.type.labelLarge).foregroundStyle(c.accentText)
                            }
                            .padding(.top, 4)
                            ProgressLine(value: share).padding(.top, 6)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 4)
                    }
                }
                ForEach(PlanCategory.allCases, id: \.self) { category in
                    let list = plans.filter { $0.category == category }
                    if !list.isEmpty {
                        Kicker(theme.t(category.nameKey)).padding(.leading, 20).padding(.top, 20).padding(.bottom, 4)
                        ForEach(list) { plan in
                            let progress = model.progress.plan(plan.id)
                            PlanRow(title: plan.title[lang], subtitle: plan.description[lang]) {
                                if progress?.active == true {
                                    Text(theme.t("plans_active")).textRole(theme.type.labelMedium).foregroundStyle(c.primary)
                                } else if progress != nil {
                                    Image(systemName: "checkmark.circle").foregroundStyle(c.accent)
                                        .accessibilityLabel(theme.t("plan_finished"))
                                } else if plan.locked {
                                    Image(systemName: "lock").foregroundStyle(c.inkFaint)
                                        .accessibilityLabel(theme.t("plans_with_quizzes"))
                                }
                            } action: {
                                nav.open(.plan(plan.id))
                            }
                            Hairline().padding(.horizontal, 20)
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

/** One plan: what it is, how far you are, and its days, locked until the earlier ones are done where it has quizzes. */
struct PlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(Navigation.self) private var nav
    @Environment(\.agape) private var theme
    let planId: String

    @State private var confirmStop = false

    var body: some View {
        let c = theme.colors
        let lang = theme.language
        if let plan = model.content.plan(planId) {
            let days = model.content.planDays(plan, model.tradition, lang)
            let progress = model.progress.plan(planId)
            let done = progress?.completedDays ?? []
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(plan.title[lang]).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                        Text(plan.description[lang]).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted)
                        Text(theme.t("plan_length", days.count) + (plan.locked ? " · " + theme.t("plans_with_quizzes") : ""))
                            .textRole(theme.type.labelMedium).foregroundStyle(c.accentText)
                        if progress != nil {
                            let share = Double(done.count) / Double(max(days.count, 1))
                            HStack(alignment: .lastTextBaseline) {
                                Text(theme.t("plan_progress", done.count, days.count)).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                                Spacer()
                                Text(theme.t("plan_percent", Int((share * 100).rounded()))).textRole(theme.type.titleMedium).foregroundStyle(c.accentText)
                            }
                            .padding(.top, 4)
                            ProgressLine(value: share).padding(.bottom, 4)
                            if let next = PlanEngine.nextDay(days.count, completed: done) {
                                PrimaryButton(title: theme.t("plan_continue_day", next)) { nav.open(.planDay(plan: planId, day: next)) }
                            } else {
                                Text(theme.t("plan_finished")).textRole(theme.type.titleMedium).foregroundStyle(c.primary)
                            }
                            Button(theme.t("plan_stop")) { confirmStop = true }
                                .buttonStyle(.borderless).tint(c.inkMuted).frame(maxWidth: .infinity)
                        } else {
                            PrimaryButton(title: theme.t("plan_start")) {
                                model.progress.startPlan(planId)
                                nav.open(.planDay(plan: planId, day: 1))
                            }
                        }
                        Ornament().frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .padding(.horizontal, 20).padding(.vertical, 8)

                    Kicker(theme.t("plan_days_title")).padding(.leading, 20).padding(.top, 4).padding(.bottom, 2)
                    let next = progress == nil ? nil : PlanEngine.nextDay(days.count, completed: done)
                    let notes = model.progress.planNotes(planId)
                    ForEach(days) { day in
                        let unlocked = progress != nil && PlanEngine.isUnlocked(plan, day.number, completed: done)
                        let isDone = done.contains(day.number)
                        let readings = day.readings.map { model.content.passageLabel($0, lang) }.joined(separator: " · ")
                        let note = notes[day.number].map { "\n✎ " + $0 } ?? ""
                        PlanRow(title: day.title?[lang] ?? theme.t("plan_day", day.number),
                                subtitle: readings + note,
                                leading: isDone ? "checkmark.circle.fill" : unlocked ? "circle" : "lock",
                                leadingTint: isDone ? c.accent : c.inkFaint) {
                            if day.number == next {
                                Text(theme.t("plan_next_badge")).textRole(theme.type.labelSmall).foregroundStyle(c.primary)
                            }
                        } action: {
                            nav.open(.planDay(plan: planId, day: day.number))
                        }
                        .disabled(!unlocked)
                        .opacity(unlocked || isDone ? 1 : 0.6)
                    }
                }
                .padding(.bottom, 24)
            }
            .navigationTitle(plan.title[lang])
            .navigationBarTitleDisplayMode(.inline)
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
                        Text(title).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
                        if let council {
                            Text("\(council.year)").textRole(theme.type.labelMedium).foregroundStyle(c.inkMuted)
                            Text(council.summary[lang]).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                        }
                        AgapeCard {
                            Kicker(theme.t("plan_readings"))
                            ForEach(planDay.readings, id: \.self) { p in
                                Button {
                                    nav.open(.reader(book: p.book, chapter: p.chapter, verse: p.startVerse ?? 0))
                                } label: {
                                    HStack {
                                        Text(model.content.passageLabel(p, lang)).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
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
                        .padding(.top, 4)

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
                                        .buttonStyle(.borderless).tint(c.primary).frame(maxWidth: .infinity)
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
                    Button(theme.t("save"), action: save).buttonStyle(.borderless).tint(c.primary)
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

/** A row of a list: a title, a line or two under it, an optional symbol before and something after. */
private struct PlanRow<Trailing: View>: View {
    @Environment(\.agape) private var theme
    let title: String
    let subtitle: String
    var leading: String? = nil
    var leadingTint: Color? = nil
    @ViewBuilder let trailing: Trailing
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        Button(action: action) {
            HStack(spacing: 14) {
                if let leading { Image(systemName: leading).foregroundStyle(leadingTint ?? c.inkFaint) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).textRole(theme.type.titleMedium).foregroundStyle(c.ink)
                    if !subtitle.isEmpty {
                        Text(subtitle).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted).lineLimit(3)
                    }
                }
                Spacer(minLength: 8)
                trailing
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}
