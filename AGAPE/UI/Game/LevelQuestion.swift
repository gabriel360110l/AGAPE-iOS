import SwiftUI

// One question of a level: its prompt, its answers in the form the kind of question asks, and the check.
// (LevelQuestion.kt)

struct QuestionView: View {
    @Environment(\.agape) private var theme
    let q: GameQuestion
    let kicker: String
    @Binding var response: [Int]
    let checked: Bool
    let isLast: Bool
    let onCheck: () -> Void
    let onNext: () -> Void

    var body: some View {
        let ink = theme.gameInk
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    GameCaption(kicker)
                    Text(q.prompt).gameText(GameType.lead.sized(22, lineHeight: 30)).foregroundStyle(ink.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    if let claim = q.claim {
                        Text("“\(claim)”").gameText(GameType.lead.weight(600)).foregroundStyle(ink.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(ink.raised, in: theme.cardShape)
                    }
                    answers.padding(.top, 4)
                }
                .padding(.horizontal, 24).padding(.vertical, 8)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            footer
        }
    }

    @ViewBuilder
    private var answers: some View {
        switch q.kind {
        case .fillIn:
            FlowLayout(spacing: 8) { ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in option(i, o, wide: false) } }
        case .trueFalse:
            HStack(spacing: 12) { ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in option(i, o, wide: true) } }
        case .choice, .link:
            ForEach(Array(q.options.enumerated()), id: \.offset) { i, o in option(i, o, wide: true) }
        case .order:
            OrderPuzzle(q: q, response: $response, checked: checked)
        case .pairs:
            PairsPuzzle(q: q, response: $response, checked: checked)
        }
    }

    private func option(_ i: Int, _ text: String, wide: Bool) -> some View {
        let ink = theme.gameInk
        let shape = theme.cardShape
        let chosen = response.count == 1 ? response[0] : nil
        let isAnswer = i == q.answer
        let border: Color = checked && isAnswer ? ink.rule : chosen == i ? ink.rubric : ink.rule.opacity(0.5)
        let fill: Color = checked && isAnswer ? ink.rightWash : checked && chosen == i ? ink.wrongWash
            : chosen == i ? ink.rubric.opacity(0.08) : ink.ground
        let mark = answerMark(good: checked && isAnswer, bad: checked && chosen == i && !isAnswer)
        return Button {
            if !checked { response = [i] }
        } label: {
            Text(mark + text).gameText(GameType.lead).foregroundStyle(ink.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background(fill, in: shape)
                .overlay(shape.stroke(border, lineWidth: chosen == i || (checked && isAnswer) ? 2 : 1))
                .contentShape(shape)
        }
        .buttonStyle(PressableStyle())
        .disabled(checked)
        .accessibilityAddTraits(chosen == i ? [.isSelected] : [])
    }

    private var footer: some View {
        let ink = theme.gameInk
        return VStack(spacing: 12) {
            if checked {
                let right = q.isRight(response)
                VStack(alignment: .leading, spacing: 4) {
                    Text(theme.t(right ? "journey_right" : "journey_wrong")).gameText(GameType.lead.weight(600))
                        .foregroundStyle(right ? ink.ink : ink.rubric)
                    if !right && q.kind != .trueFalse {
                        Text(theme.t("journey_answer_was", q.solution())).gameText(GameType.body).foregroundStyle(ink.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let explanation = q.explanation, !explanation.isEmpty {
                        Text(explanation).gameText(GameType.body).foregroundStyle(ink.muted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(right ? ink.rightWash : ink.wrongWash, in: theme.cardShape)
                .accessibilityElement(children: .combine)
                .onAppear {
                    // Said once, as Android's polite live region: right or wrong, and what the answer was.
                    let said = [theme.t(right ? "journey_right" : "journey_wrong"),
                                !right && q.kind != .trueFalse ? theme.t("journey_answer_was", q.solution()) : nil]
                        .compactMap { $0 }.joined(separator: ". ")
                    AccessibilityNotification.Announcement(said).post()
                }
                GameButton(theme.t(isLast ? "journey_finish" : "journey_continue"), action: onNext)
            } else {
                GameButton(theme.t("journey_check"), action: onCheck).disabled(!q.isComplete(response))
            }
        }
        .padding(16)
        .frame(maxWidth: 640)
        .frame(maxWidth: .infinity)
        .background(ink.ground)
    }
}
