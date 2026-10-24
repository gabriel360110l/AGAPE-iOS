import SwiftUI

/**
 * A short quiz, one question at a time on glass cards. Passing it can open the next day of a locked plan and completes
 * that plan day (QuizScreen.kt). Written questions where they exist; otherwise questions made from the Bible text.
 */
struct QuizView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    let quizKey: String
    let title: String
    var planId: String = ""
    var day: Int = 0

    @State private var questions: [QuizQuestion]?
    @State private var answers: [Int] = []
    @State private var index = 0
    @State private var chosen: Int?
    @State private var finished = false

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let questions {
                    if questions.isEmpty {
                        Text(theme.t("quiz_none")).textRole(theme.type.bodyLarge).foregroundStyle(c.inkMuted).padding(.top, 12)
                    } else if finished {
                        result(questions)
                    } else {
                        question(questions)
                    }
                } else {
                    ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
                }
            }
            .padding(20)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(theme.t("quiz_title", title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .sensoryFeedback(.selection, trigger: chosen)
        .task(id: "\(quizKey)|\(theme.language.rawValue)") { questions = await load() }
    }

    private func needed(_ total: Int) -> Int { Int((Double(total) * model.content.quizPassMark).rounded(.up)) }

    @ViewBuilder
    private func question(_ questions: [QuizQuestion]) -> some View {
        let c = theme.colors
        let lang = theme.language
        let q = questions[index]
        ProgressLine(value: Double(index) / Double(questions.count))
        Kicker(theme.t("quiz_question_of", index + 1, questions.count)).padding(.top, 4)
        Text(q.q[lang]).textRole(theme.type.headlineSmall).foregroundStyle(c.ink)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, 4)
            .id(index)
            .transition(.opacity)
        ForEach(Array(q.options.enumerated()), id: \.offset) { i, option in
            OptionCard(text: option[lang], state: optionState(i, q)) {
                withAnimation(.snappy) { chosen = i }
            }
            .disabled(chosen != nil)
        }
        if let pick = chosen {
            let right = pick == q.answer
            Text(theme.t(right ? "quiz_correct" : "quiz_incorrect")).textRole(theme.type.titleMedium)
                .foregroundStyle(right ? c.primary : c.danger)
                .padding(.top, 4)
            if let explanation = q.explanation?[lang], !explanation.isEmpty {
                Text(explanation).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
            }
            PrimaryButton(title: theme.t(index + 1 < questions.count ? "quiz_next" : "quiz_finish")) {
                next(pick, questions)
            }
            .padding(.top, 4)
        }
    }

    private func optionState(_ i: Int, _ q: QuizQuestion) -> OptionCard.Mark {
        guard let chosen else { return .open }
        if i == q.answer { return .right }
        return i == chosen ? .wrong : .dimmed
    }

    @ViewBuilder
    private func result(_ questions: [QuizQuestion]) -> some View {
        let c = theme.colors
        let score = zip(answers, questions).filter { $0 == $1.answer }.count
        let need = needed(questions.count)
        let passed = score >= need
        VStack(spacing: 12) {
            Ornament()
            Text(theme.t(passed ? "quiz_passed" : "quiz_not_passed")).textRole(theme.type.headlineMedium).foregroundStyle(c.ink)
            Text(theme.t("quiz_score", score, questions.count)).textRole(theme.type.titleMedium).foregroundStyle(c.inkMuted)
            if !passed {
                Text(theme.t("quiz_retry_hint", need)).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
            }
            if passed {
                PrimaryButton(title: theme.t("continue_label")) { dismiss() }.padding(.top, 8)
            } else {
                PrimaryButton(title: theme.t("quiz_retry")) {
                    withAnimation(.snappy) { answers = []; index = 0; chosen = nil; finished = false }
                }
                .padding(.top, 8)
                Button(theme.t("quiz_reread")) { dismiss() }.buttonStyle(.borderless).tint(c.primary)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 24)
    }

    private func next(_ pick: Int, _ questions: [QuizQuestion]) {
        answers.append(pick)
        withAnimation(.snappy) {
            chosen = nil
            if index + 1 < questions.count {
                index += 1
            } else {
                finished = true
            }
        }
        guard finished else { return }
        let score = zip(answers, questions).filter { $0 == $1.answer }.count
        let passed = score >= needed(questions.count)
        model.progress.saveQuizResult(quizKey, score: score, total: questions.count, passed: passed, title: title)
        if passed, !planId.isEmpty { completePlanDay() }
    }

    private func completePlanDay() {
        guard let plan = model.content.plan(planId), let progress = model.progress.plan(planId),
              !progress.completedDays.contains(day),
              PlanEngine.isUnlocked(plan, day, completed: progress.completedDays) else { return }
        let total = model.content.planDays(plan, model.tradition, theme.language).count
        model.progress.completePlanDay(planId, day, totalDays: total, title: "\(plan.title[theme.language]) · \(theme.t("plan_day", day))")
    }

    private func load() async -> [QuizQuestion] {
        if let written = model.content.quiz(quizKey) { return written }
        let lang = theme.language
        let content = model.content
        let templates = QuizGenerator.Templates(cloze: theme.t("quiz_gen_cloze"), whichChapter: theme.t("quiz_gen_which_chapter"),
                                                chapterOption: theme.t("quiz_gen_chapter_option"))
        let label = { (v: Verse) in content.passageLabel(Passage(v.book, v.chapter, v.verse), lang) }
        let seed = QuizGenerator.seed(quizKey)
        if quizKey.hasPrefix("chapter:") {
            let parts = quizKey.dropFirst("chapter:".count).split(separator: ".")
            guard parts.count == 2, let chapter = Int(parts[1]) else { return [] }
            let verses = await model.bible.chapter(String(parts[0]), chapter, lang)
            return QuizGenerator.chapterQuiz(verses, label: label, templates, count: 5, seed: seed)
        }
        if quizKey.hasPrefix("book:") {
            let book = String(quizKey.dropFirst("book:".count))
            let verses = await model.bible.book(book, lang)
            return QuizGenerator.bookQuiz(verses, bookName: content.bookName(book, lang), label: label, templates, count: 20, seed: seed)
        }
        return []
    }
}

/** An answer on a glass card: open, the right one (primary), the wrong pick (danger) or dimmed once answered. */
private struct OptionCard: View {
    enum Mark { case open, right, wrong, dimmed }

    @Environment(\.agape) private var theme
    let text: String
    let state: Mark
    let action: () -> Void

    var body: some View {
        let c = theme.colors
        let shape = theme.cardShape
        let edge: Color = switch state {
        case .right: c.primary
        case .wrong: c.danger
        default: .clear
        }
        Button(action: action) {
            HStack(spacing: 12) {
                Text(text).textRole(theme.type.bodyLarge).foregroundStyle(c.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                switch state {
                case .right: Image(systemName: "checkmark.circle.fill").foregroundStyle(c.primary)
                case .wrong: Image(systemName: "xmark.circle.fill").foregroundStyle(c.danger)
                default: EmptyView()
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .agapeGlass(.surface, in: shape, interactive: state == .open)
            .overlay(shape.stroke(edge, lineWidth: 2))
            .opacity(state == .dimmed ? 0.55 : 1)
            .contentShape(shape)
        }
        .buttonStyle(PressableStyle())
        .accessibilityAddTraits(state == .right ? .isSelected : [])
    }
}
