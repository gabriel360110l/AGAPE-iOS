import SwiftUI

// The Bible Journey's own page furniture, made from its tokens (GameStyle.swift): a parchment page (night vellum in
// dark mode) with sepia ink, crimson rubrics and thin gold rules. Every pairing of ink and ground used here is one of
// the pairs held to WCAG AA by GameStyleTests, and no text is ever cut short: buttons and panels grow with the text.
// (GameComponents.kt)

/** The game's inks for one ground: the page, a raised panel on it, and what is written or ruled on them. */
struct GameInk {
    let ground: Color
    let raised: Color
    let ink: Color
    let muted: Color
    /** A rubric: titles of note, the chosen answer, the secondary button's text. */
    let rubric: Color
    /** The gold rule of frames and dividers. */
    let rule: Color
    /** The primary button: crimson with parchment lettering in both modes. */
    let button: Color
    let onButton: Color
    /** A right answer's wash and a wrong one's, behind ink that stays readable. */
    let rightWash: Color
    let wrongWash: Color

    static let day = GameInk(
        ground: GameColors.parchment, raised: GameColors.parchmentShade, ink: GameColors.sepiaInk, muted: GameColors.sepia,
        rubric: GameColors.crimson, rule: GameColors.goldDeep, button: GameColors.crimson, onButton: GameColors.parchment,
        rightWash: GameColors.gold.opacity(0.22), wrongWash: GameColors.crimson.opacity(0.08)
    )

    static let night = GameInk(
        ground: GameColors.vellumNight, raised: GameColors.vellumNightRaised, ink: GameColors.onNight, muted: GameColors.onNightMuted,
        rubric: GameColors.crimsonOnNight, rule: GameColors.gold, button: GameColors.crimson, onButton: GameColors.parchment,
        rightWash: GameColors.gold.opacity(0.14), wrongWash: GameColors.crimsonOnNight.opacity(0.10)
    )
}

extension AgapeTheme {
    /** The game's inks for the current mode. */
    var gameInk: GameInk { colors.isDark ? .night : .day }
}

/** A panel of the page: a raised leaf with a thin gold rule, growing with what is in it. */
struct GamePanel<Content: View>: View {
    @Environment(\.agape) private var theme
    var padding: CGFloat = 16
    @ViewBuilder let content: () -> Content

    var body: some View {
        let ink = theme.gameInk
        VStack(alignment: .leading, spacing: 6) { content() }
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ink.raised, in: GameBorders.panel)
            .overlay(GameBorders.panel.strokeBorder(ink.rule.opacity(0.6), lineWidth: GameBorders.hairline))
            .contentShape(GameBorders.panel)
    }
}

/** The page's main button: crimson with parchment lettering. Its height grows with large text. */
struct GameButton: View {
    @Environment(\.agape) private var theme
    @Environment(\.isEnabled) private var enabled
    let text: String
    let minHeight: CGFloat
    let action: () -> Void

    init(_ text: String, minHeight: CGFloat = 52, action: @escaping () -> Void) {
        self.text = text
        self.minHeight = minHeight
        self.action = action
    }

    var body: some View {
        let ink = theme.gameInk
        Button(action: action) {
            Text(text).gameText(GameType.lead.weight(600)).multilineTextAlignment(.center)
                .foregroundStyle(enabled ? ink.onButton : ink.muted)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .background(enabled ? ink.button : ink.raised, in: GameBorders.plaque)
                .overlay(GameBorders.plaque.strokeBorder(GameColors.gold.opacity(enabled ? 0.7 : 0.3), lineWidth: GameBorders.hairline))
                .contentShape(GameBorders.plaque)
        }
        .buttonStyle(PressableStyle())
    }
}

/** A second way on: gold-ruled, with rubric lettering. Its height grows with large text. */
struct GameOutlineButton: View {
    @Environment(\.agape) private var theme
    let text: String
    let action: () -> Void

    init(_ text: String, action: @escaping () -> Void) {
        self.text = text
        self.action = action
    }

    var body: some View {
        let ink = theme.gameInk
        Button(action: action) {
            Text(text).gameText(GameType.lead).multilineTextAlignment(.center)
                .foregroundStyle(ink.rubric)
                .padding(.horizontal, 20).padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 52)
                .overlay(GameBorders.plaque.strokeBorder(ink.rule, lineWidth: GameBorders.hairline))
                .contentShape(GameBorders.plaque)
        }
        .buttonStyle(PressableStyle())
    }
}

/** A small capital heading over a section, in rubric red, as in a manuscript. */
struct GameCaption: View {
    @Environment(\.agape) private var theme
    let text: String
    var color: Color?

    init(_ text: String, color: Color? = nil) {
        self.text = text
        self.color = color
    }

    var body: some View {
        Text(text.uppercased()).gameText(GameType.caption).foregroundStyle(color ?? theme.gameInk.rubric)
    }
}
