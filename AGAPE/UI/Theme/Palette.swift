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
 * Six styles, each with a light and a dark mode, with exactly the Android values: the first three from the EOC-church
 * style references, then Olive & Gold, Royal Plum and Cloister & Silver. Dark modes are deep and warm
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

    // Style 4 — Olive & Gold: warm ivory, deep olive green, antique gold; calm and readable.
    static let oliveLight = AgapeColors(
        background: Color(argb: 0xFFF8F5EA), surface: Color(argb: 0xFFFDFBF3), surfaceRaised: Color(argb: 0xFFFFFFFB),
        surfaceSunken: Color(argb: 0xFFEFEADA), ink: Color(argb: 0xFF1E2A1A), inkMuted: Color(argb: 0xFF4F5A45),
        inkFaint: Color(argb: 0xFF5E6555), primary: Color(argb: 0xFF3F5328), onPrimary: Color(argb: 0xFFF8F5EA),
        accent: Color(argb: 0xFFA07F35), onAccent: Color(argb: 0xFFFFFFFB), line: Color(argb: 0xFFE3DCC6), danger: Color(argb: 0xFFA23B3B),
        highlights: [Color(argb: 0x66E6C676), Color(argb: 0x5591B4D9), Color(argb: 0x55A9C9A0), Color(argb: 0x55E3A6A0)], isDark: false, accentInk: Color(argb: 0xFF7A6128))
    static let oliveDark = AgapeColors(
        background: Color(argb: 0xFF0E120C), surface: Color(argb: 0xFF151B12), surfaceRaised: Color(argb: 0xFF1C2418),
        surfaceSunken: Color(argb: 0xFF090C07), ink: Color(argb: 0xFFEEF0E2), inkMuted: Color(argb: 0xFFB0B8A0),
        inkFaint: Color(argb: 0xFF8C957E), primary: Color(argb: 0xFFB5C98F), onPrimary: Color(argb: 0xFF0E120C),
        accent: Color(argb: 0xFFD4B567), onAccent: Color(argb: 0xFF0E120C), line: Color(argb: 0xFF2A3324), danger: Color(argb: 0xFFE08A84),
        highlights: [Color(argb: 0x55B39446), Color(argb: 0x554F78A8), Color(argb: 0x55628A5C), Color(argb: 0x55A35E58)], isDark: true)

    // Style 5 — Royal Plum: warm parchment, deep liturgical purple, warm gold; classic and festive.
    static let plumLight = AgapeColors(
        background: Color(argb: 0xFFF6EFE2), surface: Color(argb: 0xFFFBF7EE), surfaceRaised: Color(argb: 0xFFFFFCF5),
        surfaceSunken: Color(argb: 0xFFEEE4D1), ink: Color(argb: 0xFF2A1530), inkMuted: Color(argb: 0xFF5E4A63),
        inkFaint: Color(argb: 0xFF6B5A6C), primary: Color(argb: 0xFF4E1F5C), onPrimary: Color(argb: 0xFFFBF7EE),
        accent: Color(argb: 0xFF9C772F), onAccent: Color(argb: 0xFFFFFCF5), line: Color(argb: 0xFFDDCDB4), danger: Color(argb: 0xFF9E2B2B),
        highlights: [Color(argb: 0x66E2BE6A), Color(argb: 0x558FA9C9), Color(argb: 0x559DBB8E), Color(argb: 0x55D99A93)], isDark: false, accentInk: Color(argb: 0xFF7C5F26))
    static let plumDark = AgapeColors(
        background: Color(argb: 0xFF120B15), surface: Color(argb: 0xFF1B1220), surfaceRaised: Color(argb: 0xFF25192B),
        surfaceSunken: Color(argb: 0xFF0B060D), ink: Color(argb: 0xFFF2E8D6), inkMuted: Color(argb: 0xFFC3B0C4),
        inkFaint: Color(argb: 0xFF9E8AA0), primary: Color(argb: 0xFFCDAADB), onPrimary: Color(argb: 0xFF1B1220),
        accent: Color(argb: 0xFFD2AE5E), onAccent: Color(argb: 0xFF1B1220), line: Color(argb: 0xFF382A3D), danger: Color(argb: 0xFFE28A80),
        highlights: [Color(argb: 0x55B08A3A), Color(argb: 0x55506E92), Color(argb: 0x55607F52), Color(argb: 0x559A4B4B)], isDark: true)

    // Style 6 — Cloister & Silver: alabaster by day, night slate by night, cool slate blue and soft steel silver.
    static let cloisterLight = AgapeColors(
        background: Color(argb: 0xFFF4F5F3), surface: Color(argb: 0xFFFAFAF8), surfaceRaised: Color(argb: 0xFFFFFFFF),
        surfaceSunken: Color(argb: 0xFFE9EBE8), ink: Color(argb: 0xFF1C2430), inkMuted: Color(argb: 0xFF4A5361),
        inkFaint: Color(argb: 0xFF59616D), primary: Color(argb: 0xFF34495E), onPrimary: Color(argb: 0xFFFAFAF8),
        accent: Color(argb: 0xFF6E7F92), onAccent: Color(argb: 0xFFFFFFFF), line: Color(argb: 0xFFD9DDE0), danger: Color(argb: 0xFFA23B3B),
        highlights: [Color(argb: 0x66E8C77A), Color(argb: 0x5591B4D9), Color(argb: 0x55A9C9A0), Color(argb: 0x55E3A6A0)], isDark: false, accentInk: Color(argb: 0xFF4F6075))
    static let cloisterDark = AgapeColors(
        background: Color(argb: 0xFF0F1318), surface: Color(argb: 0xFF161B22), surfaceRaised: Color(argb: 0xFF1D232C),
        surfaceSunken: Color(argb: 0xFF0A0D11), ink: Color(argb: 0xFFE8ECF0), inkMuted: Color(argb: 0xFFA9B3BF),
        inkFaint: Color(argb: 0xFF8792A0), primary: Color(argb: 0xFF9DB4CC), onPrimary: Color(argb: 0xFF0F1318),
        accent: Color(argb: 0xFFB8C3CF), onAccent: Color(argb: 0xFF0F1318), line: Color(argb: 0xFF28303A), danger: Color(argb: 0xFFE08A84),
        highlights: [Color(argb: 0x55B8963F), Color(argb: 0x554F78A8), Color(argb: 0x55628A5C), Color(argb: 0x55A35E58)], isDark: true)

    static func of(_ style: VisualStyle, dark: Bool) -> AgapeColors {
        switch style {
        case .navyCream: dark ? navyDark : navyLight
        case .classicSacred: dark ? sacredDark : sacredLight
        case .warmTerracotta: dark ? terracottaDark : terracottaLight
        case .oliveGold: dark ? oliveDark : oliveLight
        case .royalPlum: dark ? plumDark : plumLight
        case .cloisterSilver: dark ? cloisterDark : cloisterLight
        }
    }
}
