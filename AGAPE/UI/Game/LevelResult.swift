import SwiftUI

// The end of a level: its stars, what it brought, and the way on. It closes with a quiet "Glory to God" (Luke 2:14),
// and with the chapter's story in its new colours: the result is a moment of thanks, not a score. (LevelResult.kt)

/** When each part of the result comes in, in milliseconds after the page opens (all at once with Reduce Motion). */
enum ResultTiming {
    /** How long one star takes to land. */
    static let starMs = GameDurations.medium

    /** The latest moment the last star may have landed. */
    static let lastStarDoneMax = 900

    /** The `index`th star (0 to 2) starts to land: the first at once, the others one stagger apart. */
    static func star(_ motion: GameMotion, _ index: Int) -> Int { motion.stagger(index) }

    /** When the last star has landed (360 + 420 = 780 ms; at once with Reduce Motion). */
    static func lastStarDone(_ motion: GameMotion) -> Int { motion.reduced ? 0 : star(motion, 2) + starMs }

    /** "Glory to God" shows once the last star has landed. */
    static func glory(_ motion: GameMotion) -> Int { lastStarDone(motion) }
}

struct ResultView: View {
    @Environment(\.agape) private var theme
    @Environment(\.gameMotion) private var motion
    let review: Bool
    let milestone: Bool
    let summary: String?
    let stars: Int
    let talents: Int
    let lampDays: Int
    let right: Int
    let total: Int
    let chapterTitle: String
    let canRead: Bool
    let nextTitle: String?
    let read: () -> Void
    let playNext: () -> Void
    let done: () -> Void
    var scene: JourneyScene?
    var sceneTone: SceneTone = .colour

    @State private var landed: [Bool] = [false, false, false]

    var body: some View {
        let ink = theme.gameInk
        ScrollView {
            VStack(spacing: 16) {
                // The picture of the moment: the milestone's seal, the story now in colour (or gold), or Tobias.
                Group {
                    if milestone {
                        MilestoneSeal(size: 112, done: true)
                    } else if let scene {
                        SceneRoundel(scene: scene, tone: sceneTone, size: 132, cardsOpen: true)
                    } else {
                        OpensCard(figure: Figures.tobias) { Tobias(size: 96) }
                    }
                }
                .padding(.top, 12)
                Text(theme.t(review ? "journey_review_done" : milestone ? "journey_milestone_done" : "journey_level_done"))
                    .gameText(GameType.title).foregroundStyle(ink.ink)
                    .accessibilityAddTraits(.isHeader)
                if milestone {
                    Text(theme.t("journey_milestone_reward", Milestones.bonusTalents)).gameText(GameType.lead)
                        .foregroundStyle(ink.rubric).fixedSize(horizontal: false, vertical: true)
                }
                if !review {
                    HStack(spacing: 8) {
                        ForEach(0..<3, id: \.self) { i in
                            // An earned star is gold leaf; one not earned is only outlined, so the count is clear
                            // without colour. With Reduce Motion the stars are simply there.
                            Image(systemName: i < stars ? "star.fill" : "star").font(.system(size: 46))
                                .foregroundStyle(i < stars ? GameColors.goldDeep : ink.muted)
                                .frame(width: 52, height: 52)
                                .scaleEffect(motion.reduced || landed[i] ? 1 : 0.01)
                        }
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(theme.plural("journey_stars", stars))
                    Text(theme.t(stars == 3 ? "journey_result_3" : stars == 2 ? "journey_result_2" : "journey_result_1"))
                        .gameText(GameType.lead).foregroundStyle(ink.muted).fixedSize(horizontal: false, vertical: true)
                }
                Glory()
                HStack(spacing: 8) {
                    if !review { stat("+\(talents + (milestone ? Milestones.bonusTalents : 0))", theme.t("journey_stat_talents")) }
                    stat("\(lampDays)", theme.t("journey_stat_oil"))
                    stat("\(right)/\(total)", theme.t("journey_stat_right"))
                }
                // What the chapter was about, in a sentence or two: the level ends with the Scripture, not with the score.
                if let summary {
                    GamePanel {
                        GameCaption(theme.t("journey_in_short", chapterTitle))
                        Text(summary).gameText(GameType.lead).foregroundStyle(ink.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    .multilineTextAlignment(.leading)
                }
                Color.clear.frame(height: 4)
                if let nextTitle { GameButton(theme.t("journey_next_level", nextTitle), action: playNext) }
                if canRead { GameOutlineButton(theme.t("journey_read_chapter", chapterTitle), action: read) }
                GameOutlineButton(theme.t("journey_back_to_path"), action: done)
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .task {
            guard !motion.reduced, !review else { landed = [true, true, true]; return }
            let start = Date()
            for i in 0..<3 {
                let wait = ResultTiming.star(motion, i) - Int(Date().timeIntervalSince(start) * 1000)
                if wait > 0 { try? await Task.sleep(for: .milliseconds(wait)) }
                withAnimation(motion.animation(ResultTiming.starMs, .feedback)) { landed[i] = true }
            }
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        let ink = theme.gameInk
        return VStack(spacing: 2) {
            Text(value).gameText(GameType.title).foregroundStyle(ink.ink)
            Text(label).gameText(GameType.body.sized(13).weight(500)).foregroundStyle(ink.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12).padding(.horizontal, 4)
        .background(ink.raised, in: GameBorders.panel)
        .overlay(GameBorders.panel.strokeBorder(ink.rule.opacity(0.6), lineWidth: GameBorders.hairline))
        .accessibilityElement(children: .combine)
    }
}

/**
 * "Glory to God" between two gold rules, with its verse: a still moment after the stars. It fades in slowly once
 * they have landed, and is simply there with Reduce Motion. VoiceOver reads it once, politely.
 */
private struct Glory: View {
    @Environment(\.agape) private var theme
    @Environment(\.gameMotion) private var motion
    @State private var shown = false

    var body: some View {
        let ink = theme.gameInk
        VStack(spacing: 4) {
            Rectangle().fill(ink.rule).frame(width: 56, height: GameBorders.hairline)
            Text(theme.t("journey_glory")).gameText(GameType.display.sized(GameType.sizeTitle)).foregroundStyle(ink.rubric)
            Text(theme.t("journey_glory_ref")).gameText(GameType.caption).foregroundStyle(ink.muted)
            Rectangle().fill(ink.rule).frame(width: 56, height: GameBorders.hairline)
        }
        .frame(maxWidth: .infinity)
        .opacity(motion.reduced || shown ? 1 : 0)
        .accessibilityElement(children: .combine)
        .task {
            if !motion.reduced {
                try? await Task.sleep(for: .milliseconds(ResultTiming.glory(motion)))
                withAnimation(motion.animation(GameDurations.long)) { shown = true }
            } else {
                shown = true
            }
            // Heard once, after the stars, without taking the reader's place on the page.
            AccessibilityNotification.Announcement("\(theme.t("journey_glory")), \(theme.t("journey_glory_ref"))").post()
        }
    }
}
