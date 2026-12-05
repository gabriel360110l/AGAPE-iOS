import SwiftUI
import UIKit

// The Bible Journey's own style, in one place (GameStyle.kt): the colours of an illuminated manuscript (gold leaf, deep
// red, parchment, sepia ink), its frames, lettering and the pace of its motion. Screens and figures take their values
// from here, so the game keeps one calm, churchly look, and later art can be tuned to the same tokens.

/** A colour as plain sRGB numbers (0 to 1), so the game's colour rules can be computed and tested without a screen. */
struct GameRGB: Equatable {
    var r: Double
    var g: Double
    var b: Double
    var a: Double = 1

    init(r: Double, g: Double, b: Double, a: Double = 1) {
        self.r = r; self.g = g; self.b = b; self.a = a
    }

    /** 0xAARRGGBB, as in the Android code. */
    init(argb: UInt32) {
        r = Double((argb >> 16) & 0xFF) / 255
        g = Double((argb >> 8) & 0xFF) / 255
        b = Double(argb & 0xFF) / 255
        a = Double((argb >> 24) & 0xFF) / 255
    }

    var color: Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }

    /** A straight blend toward `other`, as Compose's lerp. */
    func lerp(_ other: GameRGB, _ t: Double) -> GameRGB {
        GameRGB(r: r + (other.r - r) * t, g: g + (other.g - g) * t, b: b + (other.b - b) * t, a: a + (other.a - a) * t)
    }

    /** HSL saturation, 0 to 1. */
    var saturation: Double {
        let mx = max(r, g, b), mn = min(r, g, b)
        let d = mx - mn
        if d == 0 { return 0 }
        let l = (mx + mn) / 2
        return d / (1 - abs(2 * l - 1))
    }

    /** From hue (degrees), saturation and lightness, as Compose's Color.hsl. */
    static func hsl(_ h: Double, _ s: Double, _ l: Double, _ a: Double = 1) -> GameRGB {
        let c = (1 - abs(2 * l - 1)) * s
        let x = c * (1 - abs((h / 60).truncatingRemainder(dividingBy: 2) - 1))
        let m = l - c / 2
        let (r, g, b): (Double, Double, Double)
        switch h {
        case ..<60: (r, g, b) = (c, x, 0)
        case ..<120: (r, g, b) = (x, c, 0)
        case ..<180: (r, g, b) = (0, c, x)
        case ..<240: (r, g, b) = (0, x, c)
        case ..<300: (r, g, b) = (x, 0, c)
        default: (r, g, b) = (c, 0, x)
        }
        return GameRGB(r: r + m, g: g + m, b: b + m, a: a)
    }
}

/** The game's colours. They belong to the pictures, so they are the same in every app style. */
enum GameColors {
    // Gold leaf, as on an icon's frame.
    static let gold = Color(argb: 0xFFE9B949)
    static let goldLight = Color(argb: 0xFFFBE39B)
    static let goldDeep = Color(argb: 0xFFA77A1E)
    /** Gold dark enough to be read as text on parchment. */
    static let goldInk = Color(argb: 0xFF7A5512)
    /** Lapis lazuli, the blue of icon skies: a night with stars (Abraham's promise, Jacob's dream). Always solid. */
    static let lapis = Color(argb: 0xFF1F2F6B)

    // Deep red, the colour of a rubric and of a martyr's mantle.
    static let crimson = Color(argb: 0xFF8E1F1B)
    static let crimsonDeep = Color(argb: 0xFF5C1210)

    // Parchment and its shaded fold.
    static let parchment = Color(argb: 0xFFF4E9D0)
    static let parchmentShade = Color(argb: 0xFFE9D9B4)

    // Sepia ink: the drawing line, body text and its quieter grade.
    static let sepiaInk = Color(argb: 0xFF3B2618)
    static let sepia = Color(argb: 0xFF6E4E30)

    // Night vellum, for the game's panels in dark mode, with its own inks.
    static let vellumNight = Color(argb: 0xFF1E1813)
    static let vellumNightRaised = Color(argb: 0xFF2A221B)
    static let onNight = Color(argb: 0xFFF1E4C6)
    static let onNightMuted = Color(argb: 0xFFC9B590)
    static let crimsonOnNight = Color(argb: 0xFFE07A6A)

    /** A soft cast shadow under figures and seals. */
    static let shadow = Color(argb: 0x33000000)

    // The path on the Journey map. The stop to play is a deep vermilion, so its white icon is clearly seen; the
    // icons on the stones are darkened for the same reason.
    static let pathWalked = Color(argb: 0xFFF2C14E)
    static let pathWalkedGlow = Color(argb: 0x66FFE08A)
    static let pathCurrent = Color(argb: 0xFFC4532F)
    static let pathCurrentDeep = Color(argb: 0xFFB2452A)
    static let onPathCurrent = Color(argb: 0xFFFFFFFF)
    static let pathIconDone = Color(argb: 0xFF6B4A0E)
    static let pathIconIdle = Color(argb: 0xFF736A5A)
    static let pathGoldDeep = Color(argb: 0xFFC98E1C)
    static let pathStone = Color(argb: 0xFFE6DFD2)
    static let pathStoneDeep = Color(argb: 0xFFBDB3A2)

    /** The same colours as numbers, for the contrast test (GameStyleTest). */
    enum ARGB {
        static let gold: UInt32 = 0xFFE9B949
        static let goldLight: UInt32 = 0xFFFBE39B
        static let goldDeep: UInt32 = 0xFFA77A1E
        static let goldInk: UInt32 = 0xFF7A5512
        static let crimson: UInt32 = 0xFF8E1F1B
        static let crimsonDeep: UInt32 = 0xFF5C1210
        static let parchment: UInt32 = 0xFFF4E9D0
        static let parchmentShade: UInt32 = 0xFFE9D9B4
        static let sepiaInk: UInt32 = 0xFF3B2618
        static let sepia: UInt32 = 0xFF6E4E30
        static let vellumNight: UInt32 = 0xFF1E1813
        static let vellumNightRaised: UInt32 = 0xFF2A221B
        static let onNight: UInt32 = 0xFFF1E4C6
        static let onNightMuted: UInt32 = 0xFFC9B590
        static let crimsonOnNight: UInt32 = 0xFFE07A6A
        static let pathWalked: UInt32 = 0xFFF2C14E
        static let pathCurrent: UInt32 = 0xFFC4532F
        static let onPathCurrent: UInt32 = 0xFFFFFFFF
        static let pathIconDone: UInt32 = 0xFF6B4A0E
        static let pathIconIdle: UInt32 = 0xFF736A5A
        static let pathStone: UInt32 = 0xFFE6DFD2
    }
}

/**
 * How saturated a medallion's colours may be at most (HSL saturation, 0 to 1). Mantles and skies are painted in earth
 * pigments on parchment, not in screen colours, so they sit with the gold, the deep red and the sepia ink.
 */
let iconSaturation = 0.42

/**
 * `color` as an earth pigment for the medallions: its saturation brought down to at most `iconSaturation` and the
 * whole warmed a little toward parchment (`warmth`, 0 to 1). Hue and lightness stay, so a blue mantle is still blue.
 */
func iconTone(_ color: GameRGB, warmth: Double = 0.12) -> GameRGB {
    var parchment = GameRGB(argb: GameColors.ARGB.parchment)
    parchment.a = color.a
    let warmed = color.lerp(parchment, warmth)
    let r = warmed.r, g = warmed.g, b = warmed.b
    let mx = max(r, g, b), mn = min(r, g, b)
    let l = (mx + mn) / 2
    let d = mx - mn
    if d == 0 { return warmed }
    let s = d / (1 - abs(2 * l - 1))
    var h: Double
    if mx == r {
        h = 60 * ((g - b) / d).truncatingRemainder(dividingBy: 6)
    } else if mx == g {
        h = 60 * ((b - r) / d + 2)
    } else {
        h = 60 * ((r - g) / d + 4)
    }
    if h < 0 { h += 360 }
    return GameRGB.hsl(h, min(min(s, iconSaturation), 1), min(max(l, 0), 1), color.a)
}

/** `iconTone` straight from 0xAARRGGBB to a colour to draw with. */
func iconTone(argb: UInt32, warmth: Double = 0.12) -> Color { iconTone(GameRGB(argb: argb), warmth: warmth).color }

/** A text colour on a ground, and the contrast it must keep (4.5:1 for text, 3:1 for large text and ornaments). */
struct GameContrastPair {
    let name: String
    let text: UInt32
    let ground: UInt32
    let min: Double
}

/** Every text colour the game uses on each of its grounds; a unit test keeps them all at WCAG AA. */
let gameContrastPairs: [GameContrastPair] = {
    typealias A = GameColors.ARGB
    return [
        GameContrastPair(name: "sepiaInk/parchment", text: A.sepiaInk, ground: A.parchment, min: 4.5),
        GameContrastPair(name: "sepiaInk/parchmentShade", text: A.sepiaInk, ground: A.parchmentShade, min: 4.5),
        GameContrastPair(name: "sepia/parchment", text: A.sepia, ground: A.parchment, min: 4.5),
        GameContrastPair(name: "sepia/parchmentShade", text: A.sepia, ground: A.parchmentShade, min: 4.5),
        GameContrastPair(name: "crimson/parchment", text: A.crimson, ground: A.parchment, min: 4.5),
        GameContrastPair(name: "crimson/parchmentShade", text: A.crimson, ground: A.parchmentShade, min: 4.5),
        GameContrastPair(name: "goldInk/parchment", text: A.goldInk, ground: A.parchment, min: 4.5),
        GameContrastPair(name: "goldInk/parchmentShade", text: A.goldInk, ground: A.parchmentShade, min: 4.5),
        GameContrastPair(name: "parchment/crimson", text: A.parchment, ground: A.crimson, min: 4.5),
        GameContrastPair(name: "goldLight/crimson", text: A.goldLight, ground: A.crimson, min: 4.5),
        GameContrastPair(name: "parchment/crimsonDeep", text: A.parchment, ground: A.crimsonDeep, min: 4.5),
        GameContrastPair(name: "goldLight/crimsonDeep", text: A.goldLight, ground: A.crimsonDeep, min: 4.5),
        GameContrastPair(name: "sepiaInk/gold", text: A.sepiaInk, ground: A.gold, min: 4.5),
        GameContrastPair(name: "onNight/vellumNight", text: A.onNight, ground: A.vellumNight, min: 4.5),
        GameContrastPair(name: "onNight/vellumNightRaised", text: A.onNight, ground: A.vellumNightRaised, min: 4.5),
        GameContrastPair(name: "onNightMuted/vellumNight", text: A.onNightMuted, ground: A.vellumNight, min: 4.5),
        GameContrastPair(name: "onNightMuted/vellumNightRaised", text: A.onNightMuted, ground: A.vellumNightRaised, min: 4.5),
        GameContrastPair(name: "gold/vellumNight", text: A.gold, ground: A.vellumNight, min: 4.5),
        GameContrastPair(name: "gold/vellumNightRaised", text: A.gold, ground: A.vellumNightRaised, min: 4.5),
        GameContrastPair(name: "crimsonOnNight/vellumNight", text: A.crimsonOnNight, ground: A.vellumNight, min: 4.5),
        GameContrastPair(name: "crimsonOnNight/vellumNightRaised", text: A.crimsonOnNight, ground: A.vellumNightRaised, min: 4.5),
        // Gold rules and ornaments on parchment only need to be seen, not read.
        GameContrastPair(name: "goldDeep/parchment (ornament)", text: A.goldDeep, ground: A.parchment, min: 3.0),
        // The icons on the path's stones: white on the stop to play is held to the text level, the others are icons.
        GameContrastPair(name: "onPathCurrent/pathCurrent", text: A.onPathCurrent, ground: A.pathCurrent, min: 4.5),
        GameContrastPair(name: "pathIconDone/pathWalked (icon)", text: A.pathIconDone, ground: A.pathWalked, min: 3.0),
        GameContrastPair(name: "pathIconIdle/pathStone (icon)", text: A.pathIconIdle, ground: A.pathStone, min: 3.0),
    ]
}()

/** Frames: the thin gold rule of a manuscript page, a panel's frame and the heavier rim of a seal or medallion. */
enum GameBorders {
    static let hairline: CGFloat = 1
    static let frame: CGFloat = 2
    static let rim: CGFloat = 3

    static let radiusSmall: CGFloat = 6
    static let radiusPanel: CGFloat = 14
    static let radiusPlaque: CGFloat = 22

    static var small: RoundedRectangle { RoundedRectangle(cornerRadius: radiusSmall, style: .continuous) }
    static var panel: RoundedRectangle { RoundedRectangle(cornerRadius: radiusPanel, style: .continuous) }
    static var plaque: RoundedRectangle { RoundedRectangle(cornerRadius: radiusPlaque, style: .continuous) }
}

/** Line weights of the game's own drawings, in units of a 100-unit box (so they scale with the picture). */
enum GameLines {
    static let outline: CGFloat = 1.3
    static let line: CGFloat = 1.0
    static let detail: CGFloat = 0.8
    static let hatch: CGFloat = 0.6
}

/**
 * The game's lettering: Cinzel capitals for titles and seals, EB Garamond for running text. The sizes are points at
 * the default text size and grow with the reader's Dynamic Type setting (see `gameText`).
 */
struct GameTextStyle {
    let family: AgapeFont
    let size: CGFloat
    let weight: CGFloat
    let lineHeight: CGFloat
    var tracking: CGFloat = 0
    var uppercase = false

    func sized(_ size: CGFloat, lineHeight: CGFloat? = nil) -> GameTextStyle {
        GameTextStyle(family: family, size: size, weight: weight, lineHeight: lineHeight ?? size * (self.lineHeight / self.size), tracking: tracking * size / self.size, uppercase: uppercase)
    }

    func weight(_ weight: CGFloat) -> GameTextStyle {
        GameTextStyle(family: family, size: size, weight: weight, lineHeight: lineHeight, tracking: tracking, uppercase: uppercase)
    }
}

enum GameType {
    static let sizeCaption: CGFloat = 12
    static let sizeBody: CGFloat = 16
    static let sizeLead: CGFloat = 18
    static let sizeTitle: CGFloat = 22
    static let sizeDisplay: CGFloat = 30
    /** A drop capital at the head of a chapter's card. */
    static let sizeInitial: CGFloat = 44

    // Letter spacing as Android's em: 0.04 em of 30 pt is 1.2 pt.
    static let display = GameTextStyle(family: .cinzel, size: sizeDisplay, weight: 600, lineHeight: 38, tracking: 0.04 * sizeDisplay)
    static let title = GameTextStyle(family: .cinzel, size: sizeTitle, weight: 600, lineHeight: 28, tracking: 0.03 * sizeTitle)
    static let caption = GameTextStyle(family: .cinzel, size: sizeCaption, weight: 500, lineHeight: 16, tracking: 0.12 * sizeCaption)
    static let lead = GameTextStyle(family: .ebGaramond, size: sizeLead, weight: 400, lineHeight: 26)
    static let body = GameTextStyle(family: .ebGaramond, size: sizeBody, weight: 400, lineHeight: 24)
    /** The small body line under a panel's heading (Android: body at 14 sp, 20 sp lines). */
    static let small = GameTextStyle(family: .ebGaramond, size: 14, weight: 400, lineHeight: 20)
}

/** UIKit's content size for SwiftUI's Dynamic Type size, so the game's fonts can scale as UIFontMetrics does. */
private func contentSize(_ size: DynamicTypeSize) -> UIContentSizeCategory {
    switch size {
    case .xSmall: .extraSmall
    case .small: .small
    case .medium: .medium
    case .large: .large
    case .xLarge: .extraLarge
    case .xxLarge: .extraExtraLarge
    case .xxxLarge: .extraExtraExtraLarge
    case .accessibility1: .accessibilityMedium
    case .accessibility2: .accessibilityLarge
    case .accessibility3: .accessibilityExtraLarge
    case .accessibility4: .accessibilityExtraExtraLarge
    case .accessibility5: .accessibilityExtraExtraExtraLarge
    @unknown default: .large
    }
}

/** A point size grown with Dynamic Type, as the body text style grows. */
func gameScaled(_ size: CGFloat, _ dynamicType: DynamicTypeSize) -> CGFloat {
    UIFontMetrics(forTextStyle: .body).scaledValue(for: size, compatibleWith: UITraitCollection(preferredContentSizeCategory: contentSize(dynamicType)))
}

private struct GameText: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicType
    let style: GameTextStyle

    func body(content: Content) -> some View {
        let k = gameScaled(style.size, dynamicType) / style.size
        let size = style.size * k
        content
            .font(style.family.font(size: size, weight: style.weight))
            .lineSpacing(max(0, style.lineHeight * k - size * 1.2))
            .tracking(style.tracking * k)
            .textCase(style.uppercase ? .uppercase : nil)
    }
}

extension View {
    /** The game's lettering, grown with the reader's text size (Dynamic Type), as Android's sp. */
    func gameText(_ style: GameTextStyle) -> some View { modifier(GameText(style: style)) }
}

/**
 * The pace of the game's motion, in milliseconds. Everything is slow and quiet; nothing bounces for show.
 */
enum GameDurations {
    /** A tap's answer: a button pressing in, a choice lighting up. */
    static let tap = 120
    /** A small change of state: a heart filling, a star landing. */
    static let short = 240
    /** A panel or a figure coming in. */
    static let medium = 420
    /** A scene changing, a gate opening. */
    static let long = 800
    /** One breath of a resting loop, such as the current stop on the path. */
    static let breath = 1100
    /** The pause between items that come in one after another, such as the stars of a result. */
    static let stagger = 180
    /** The most a change may take when the reader has asked for less motion. */
    static let reducedMax = 150
}

/** What a piece of motion is for; it decides what happens to it when animations are reduced. */
enum MotionKind {
    /** Tells the reader something happened (a right answer, a heart lost): kept, but short and without movement. */
    case feedback
    /** Something comes in or changes place: becomes a short fade, or nothing. */
    case transition
    /** Plays for itself in a loop (breathing, swaying, drifting clouds): does not play at all. */
    case ambient
}

/**
 * The game's motion, following iOS's Reduce Motion (Android: "remove animations"). With `reduced` set, ambient loops
 * stop, transitions and feedback are cut to at most `GameDurations.reducedMax` milliseconds, and staggers fall away.
 * SwiftUI reads Reduce Motion from the environment, so turning it on takes effect at once.
 */
struct GameMotion: Equatable {
    let reduced: Bool

    static let full = GameMotion(reduced: false)
    static let reducedMotion = GameMotion(reduced: true)

    /** How long a piece of motion of `base` milliseconds takes; 0 means it simply jumps to its end. */
    func duration(_ base: Int, _ kind: MotionKind = .transition) -> Int {
        if !reduced { return base }
        if kind == .ambient { return 0 }
        return min(base, GameDurations.reducedMax)
    }

    /** The pause before the `index`th item of a row that comes in one after another, in milliseconds. */
    func stagger(_ index: Int) -> Int { reduced ? 0 : GameDurations.stagger * index }

    /** Whether ambient loops play. */
    var loops: Bool { !reduced }

    /** Playback speed for an animation file: normal, or none at all when reduced (the still frame is shown). */
    var speed: Double { reduced ? 0 : 1 }

    /** The frame an animation file rests on when it does not play: its end, where the picture is complete. */
    var stillProgress: Double { 1 }

    /** An animation of `base` milliseconds of `kind` motion; nil (no animation, the change simply happens) when none is left. */
    func animation(_ base: Int, _ kind: MotionKind = .transition) -> Animation? {
        let ms = duration(base, kind)
        guard ms > 0 else { return nil }
        return reduced ? .linear(duration: Double(ms) / 1000) : .easeInOut(duration: Double(ms) / 1000)
    }

    /** A slow back-and-forth loop of `base` milliseconds each way; nil when loops do not play. */
    func breathing(_ base: Int) -> Animation? {
        loops ? .easeInOut(duration: Double(base) / 1000).repeatForever(autoreverses: true) : nil
    }
}

extension EnvironmentValues {
    /** The game's motion for this screen, from Reduce Motion. */
    var gameMotion: GameMotion { GameMotion(reduced: accessibilityReduceMotion) }
}
