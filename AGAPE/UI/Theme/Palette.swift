import SwiftUI

extension Color {
    /** 0xAARRGGBB, as in the Android palette, so the colours can be copied one to one. */
    init(argb: UInt32) {
        self.init(.sRGB,
                  red: Double((argb >> 16) & 0xFF) / 255,
                  green: Double((argb >> 8) & 0xFF) / 255,
                  blue: Double(argb & 0xFF) / 255,
                  opacity: Double((argb >> 24) & 0xFF) / 255)
    }
}

/** The colour tokens every screen draws from (Palette.kt). */
struct AgapeColors: Equatable {
    let background: Color
    let surface: Color
    let surfaceRaised: Color
    let surfaceSunken: Color
    let ink: Color
    let inkMuted: Color
    let inkFaint: Color
    let primary: Color
    let onPrimary: Color
    let accent: Color
    let onAccent: Color
    let line: Color
    let danger: Color
    /** Verse highlight colours, in a fixed order so a stored index means the same hue in every style. */
    let highlights: [Color]
    let isDark: Bool
    /** The accent as text (kickers, verse numbers): at least 4.5:1 against every surface (WCAG AA). */
    var accentInk: Color? = nil

    /** The accent for text; the accent itself where the palette needs no darker one. */
    var accentText: Color { accentInk ?? accent }

    /**
     * The dark palette on real black, for prayer in the dark: the page and sunken areas black, cards a little lifted so
     * they still read as cards (trueBlack in Palette.kt). A light palette is returned as it is.
     */
    func trueBlack() -> AgapeColors {
        guard isDark else { return self }
        return AgapeColors(
            background: .black, surface: Color.black.mix(with: surface, by: 0.6), surfaceRaised: Color.black.mix(with: surfaceRaised, by: 0.75),
            surfaceSunken: .black, ink: ink, inkMuted: inkMuted, inkFaint: inkFaint, primary: primary, onPrimary: onPrimary,
            accent: accent, onAccent: onAccent, line: line, danger: danger, highlights: highlights, isDark: isDark, accentInk: accentInk)
    }
}

/**
 * The three styles, each with a light and a dark mode, with exactly the Android values. Dark modes are deep and warm
 * rather than grey, with gold carrying the accents. Every style meets WCAG AA in light and dark (PaletteContrastTest).
 */
enum Palettes {
    // Style 1 — Modern Navy + Cream: warm cream, deep navy ink, thin gold details.
    static let navyLight = AgapeColors(
        background: Color(argb: 0xFFFAF6EE), surface: Color(argb: 0xFFFFFDF8), surfaceRaised: Color(argb: 0xFFFFFFFF),
        surfaceSunken: Color(argb: 0xFFF1EADC), ink: Color(argb: 0xFF12203D), inkMuted: Color(argb: 0xFF4B5670),
        inkFaint: Color(argb: 0xFF61687B), primary: Color(argb: 0xFF14244A), onPrimary: Color(argb: 0xFFFAF6EE),
        accent: Color(argb: 0xFFA4803A), onAccent: Color(argb: 0xFFFFFDF8), line: Color(argb: 0xFFE6DCC8), danger: Color(argb: 0xFFA23B3B),
        highlights: [Color(argb: 0x66E8C77A), Color(argb: 0x5591B4D9), Color(argb: 0x55A9C9A0), Color(argb: 0x55E3A6A0)], isDark: false, accentInk: Color(argb: 0xFF80642D))
    static let navyDark = AgapeColors(
        background: Color(argb: 0xFF0A0F19), surface: Color(argb: 0xFF111827), surfaceRaised: Color(argb: 0xFF172036),
        surfaceSunken: Color(argb: 0xFF070B13), ink: Color(argb: 0xFFF1EBDD), inkMuted: Color(argb: 0xFFA9B0BF),
        inkFaint: Color(argb: 0xFF81899B), primary: Color(argb: 0xFFE0B865), onPrimary: Color(argb: 0xFF0A0F19),
        accent: Color(argb: 0xFFE0B865), onAccent: Color(argb: 0xFF0A0F19), line: Color(argb: 0xFF243048), danger: Color(argb: 0xFFE08A84),
        highlights: [Color(argb: 0x55B8963F), Color(argb: 0x554F78A8), Color(argb: 0x55628A5C), Color(argb: 0x55A35E58)], isDark: true)

    // Style 2 — Classic Sacred: parchment, deep burgundy and gold; Byzantine and reverent.
    static let sacredLight = AgapeColors(
        background: Color(argb: 0xFFF5EDDC), surface: Color(argb: 0xFFFBF6EA), surfaceRaised: Color(argb: 0xFFFFFAEF),
        surfaceSunken: Color(argb: 0xFFEDE2CA), ink: Color(argb: 0xFF2A1612), inkMuted: Color(argb: 0xFF684C40),
        inkFaint: Color(argb: 0xFF736052), primary: Color(argb: 0xFF6E1A26), onPrimary: Color(argb: 0xFFFBF6EA),
        accent: Color(argb: 0xFF9E7B2F), onAccent: Color(argb: 0xFFFFFAEF), line: Color(argb: 0xFFDCC9A2), danger: Color(argb: 0xFF9E2B2B),
        highlights: [Color(argb: 0x66E2BE6A), Color(argb: 0x558FA9C9), Color(argb: 0x559DBB8E), Color(argb: 0x55D99A93)], isDark: false, accentInk: Color(argb: 0xFF7B6025))
    static let sacredDark = AgapeColors(
        background: Color(argb: 0xFF110A0B), surface: Color(argb: 0xFF1C1214), surfaceRaised: Color(argb: 0xFF26191B),
        surfaceSunken: Color(argb: 0xFF0B0607), ink: Color(argb: 0xFFF3E7CF), inkMuted: Color(argb: 0xFFC4AE8F),
        inkFaint: Color(argb: 0xFF9A8070), primary: Color(argb: 0xFFD6B062), onPrimary: Color(argb: 0xFF1C1214),
        accent: Color(argb: 0xFFCBA455), onAccent: Color(argb: 0xFF1C1214), line: Color(argb: 0xFF3A2725), danger: Color(argb: 0xFFE28A80),
        highlights: [Color(argb: 0x55B08A3A), Color(argb: 0x55506E92), Color(argb: 0x55607F52), Color(argb: 0x559A4B4B)], isDark: true)

    // Style 3 — Warm Terracotta: soft beige, terracotta and soft gold; warm and inviting.
    static let terracottaLight = AgapeColors(
        background: Color(argb: 0xFFFAF1E7), surface: Color(argb: 0xFFFFFAF4), surfaceRaised: Color(argb: 0xFFFFFDF9),
        surfaceSunken: Color(argb: 0xFFF2E4D4), ink: Color(argb: 0xFF45291E), inkMuted: Color(argb: 0xFF7A5F51),
        inkFaint: Color(argb: 0xFF786159), primary: Color(argb: 0xFF9F4F33), onPrimary: Color(argb: 0xFFFFF8F1),
        accent: Color(argb: 0xFFA27C38), onAccent: Color(argb: 0xFF45291E), line: Color(argb: 0xFFECDAC6), danger: Color(argb: 0xFFA63A2E),
        highlights: [Color(argb: 0x66EBC982), Color(argb: 0x5598B6CF), Color(argb: 0x55AFC79A), Color(argb: 0x55E6A592)], isDark: false, accentInk: Color(argb: 0xFF7E612C))
    static let terracottaDark = AgapeColors(
        background: Color(argb: 0xFF191310), surface: Color(argb: 0xFF231B17), surfaceRaised: Color(argb: 0xFF2D241F),
        surfaceSunken: Color(argb: 0xFF130E0C), ink: Color(argb: 0xFFF4E8DA), inkMuted: Color(argb: 0xFFBFAA99),
        inkFaint: Color(argb: 0xFF9B8B7E), primary: Color(argb: 0xFFE39472), onPrimary: Color(argb: 0xFF231A15),
        accent: Color(argb: 0xFFD9B672), onAccent: Color(argb: 0xFF231A15), line: Color(argb: 0xFF3A2F28), danger: Color(argb: 0xFFE38F80),
        highlights: [Color(argb: 0x55B9944A), Color(argb: 0x55577A96), Color(argb: 0x55688758), Color(argb: 0x55A2594A)], isDark: true)

    static func of(_ style: VisualStyle, dark: Bool) -> AgapeColors {
        switch style {
        case .navyCream: dark ? navyDark : navyLight
        case .classicSacred: dark ? sacredDark : sacredLight
        case .warmTerracotta: dark ? terracottaDark : terracottaLight
        }
    }
}
