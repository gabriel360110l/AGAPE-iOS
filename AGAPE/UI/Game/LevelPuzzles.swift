import SwiftUI

// The two puzzles of a level: putting pieces in order, and matching pairs. (LevelPuzzles.kt)

/** The same marks as multiple choice: "✓ " for a right answer, "✕ " for a wrong one, nothing before checking. */
func answerMark(good: Bool, bad: Bool) -> String { good ? "✓ " : bad ? "✕ " : "" }

/**
 * Put in order: the pieces lie below; tapping one lays it on the line above, tapping a laid piece takes it back.
 * After checking, each place shows whether the right piece lies there.
 */
struct OrderPuzzle: View {
    @Environment(\.agape) private var theme
    let q: GameQuestion
    @Binding var response: [Int]
    let checked: Bool

    var body: some View {
        let ink = theme.gameInk
        let shape = theme.cardShape
        VStack(alignment: .leading, spacing: 12) {
            Text(theme.t("journey_order_hint")).gameText(GameType.small).foregroundStyle(ink.muted)
            VStack(spacing: 8) {
                if response.isEmpty {
                    Text(theme.t("journey_order_empty")).gameText(GameType.body).foregroundStyle(ink.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                ForEach(Array(response.enumerated()), id: \.offset) { place, i in
                    let good = checked && q.order.indices.contains(place) && q.options[i] == q.options[q.order[place]]
                    let bad = checked && !good
                    Button {
                        var r = response
                        r.remove(at: place)
                        response = r
                    } label: {
                        HStack(spacing: 12) {
                            Text("\(place + 1)").gameText(GameType.body.weight(600)).foregroundStyle(ink.onButton)
                                .frame(width: 26, height: 26).background(ink.button, in: Circle())
                            // Right or wrong is also said in text, as in multiple choice, not by colour alone.
                            Text(answerMark(good: good, bad: bad) + q.options[i]).gameText(GameType.lead).foregroundStyle(ink.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 12)
                        .background(good ? ink.rightWash : bad ? ink.wrongWash : ink.ground, in: shape)
                        .overlay(shape.stroke(good ? ink.rule : bad ? ink.rubric : ink.rule, lineWidth: checked ? 2 : 1))
                        .contentShape(shape)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(checked)
                }
            }
            .padding(12)
            .background(ink.raised, in: shape)
            FlowLayout(spacing: 8) {
                ForEach(Array(q.options.enumerated()), id: \.offset) { i, text in
                    if !response.contains(i) {
                        Button { response = response + [i] } label: {
                            Text(text).gameText(GameType.lead).foregroundStyle(ink.ink)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                                .padding(.horizontal, 16).padding(.vertical, 12)
                                .background(ink.ground, in: shape)
                                .overlay(shape.stroke(ink.rule.opacity(0.5), lineWidth: 1))
                                .contentShape(shape)
                        }
                        .buttonStyle(PressableStyle())
                        .disabled(checked)
                    }
                }
            }
        }
    }
}

/**
 * Match the pairs: tap an item on the left (a question, or a chapter), then its match among the tiles below. A
 * match can be moved by choosing another; tapping a matched item again clears it.
 */
struct PairsPuzzle: View {
    @Environment(\.agape) private var theme
    let q: GameQuestion
    @Binding var response: [Int]
    let checked: Bool
    @State private var picked = -1

    var body: some View {
        let ink = theme.gameInk
        let shape = theme.cardShape
        let links = response.count == q.options.count ? response : Array(repeating: -1, count: q.options.count)
        let active = picked >= 0 ? picked : (links.firstIndex { $0 < 0 } ?? -1)
        VStack(alignment: .leading, spacing: 12) {
            Text(theme.t("journey_pairs_hint")).gameText(GameType.small).foregroundStyle(ink.muted)
            ForEach(Array(q.options.enumerated()), id: \.offset) { i, text in
                let matched = links[i]
                let good = checked && matched >= 0 && q.matches[matched] == q.matches[q.pairs[i]]
                let bad = checked && !good
                let selected = !checked && i == active
                Button {
                    if matched >= 0 && picked == i {
                        var next = links
                        next[i] = -1
                        response = next
                    } else {
                        picked = i
                    }
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(text).gameText(GameType.lead).foregroundStyle(ink.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        Text(answerMark(good: good, bad: bad) + (matched >= 0 ? "→  \(q.matches[matched])" : "→  …"))
                            .gameText(GameType.body.weight(600))
                            .foregroundStyle(bad ? ink.rubric : matched >= 0 ? ink.ink : ink.muted)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16).padding(.vertical, 12)
                    .background(good ? ink.rightWash : bad ? ink.wrongWash : selected ? ink.rubric.opacity(0.08) : ink.ground, in: shape)
                    .overlay(shape.stroke(good ? ink.rule : bad ? ink.rubric : selected ? ink.rubric : ink.rule.opacity(0.5),
                                          lineWidth: selected || checked ? 2 : 1))
                    .contentShape(shape)
                }
                .buttonStyle(PressableStyle())
                .disabled(checked)
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
            FlowLayout(spacing: 8) {
                ForEach(Array(q.matches.enumerated()), id: \.offset) { m, text in
                    let used = links.contains(m)
                    Button {
                        guard active >= 0 else { return }
                        var next = links.map { $0 == m ? -1 : $0 }
                        next[active] = m
                        response = next
                        picked = next.firstIndex { $0 < 0 } ?? -1
                    } label: {
                        Text(text).gameText(GameType.lead).foregroundStyle(used ? ink.muted : ink.ink)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .background(used ? ink.raised : ink.ground, in: shape)
                            .overlay(shape.stroke(used ? ink.rule.opacity(0.3) : ink.rule, lineWidth: 1))
                            .contentShape(shape)
                    }
                    .buttonStyle(PressableStyle())
                    .disabled(checked || active < 0)
                    .accessibilityAddTraits(used ? [.isSelected] : [])
                }
            }
        }
    }
}
