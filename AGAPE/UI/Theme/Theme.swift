import SwiftUI

/** Everything a screen needs to draw in the current style: colours, type, shapes and the app language. */
struct AgapeTheme {
    let style: VisualStyle
    var colors: AgapeColors
    let type: AgapeType
    /** How large the letters are; 1 is the usual size. */
    let fontScale: CGFloat
    /** The same for the few small ones that the size chosen in the app leaves alone, as on Android: only the phone's own size counts. */
    let phoneScale: CGFloat
    let language: AppLanguage
    /** Whether glass surfaces are drawn as Liquid Glass (the switch in Settings) or as calm solid surfaces. */
    var glass: Bool = true

    init(style: VisualStyle, dark: Bool, fontScale: CGFloat, phoneScale: CGFloat = 1, language: AppLanguage, glass: Bool = true) {
        self.glass = glass
        self.style = style
        self.colors = Palettes.of(style, dark: dark)
        self.fontScale = fontScale
        self.phoneScale = phoneScale
        self.type = AgapeType(style: style, scale: fontScale, phone: phoneScale)
        self.language = language
    }

    /**
     * The text size chosen in the app, times the one of the phone itself (as Android's `sp` does), and no smaller or larger
     * than the app can be set to.
     */
    static func fontScale(chosen: Double, phone: DynamicTypeSize) -> CGFloat {
        let both = chosen * phone.points / DynamicTypeSize.large.points
        return CGFloat(min(max(both, SettingsStore.fontScales.lowerBound), SettingsStore.fontScales.upperBound))
    }

    /** The phone's own size for words that are small already: never smaller, and no larger than fits above a card. */
    static func phoneScale(_ phone: DynamicTypeSize) -> CGFloat {
        CGFloat(min(max(phone.points / DynamicTypeSize.large.points, 1), 1.35))
    }

    /**
     * How large something with words in it has to be: `size` as it is drawn, and with larger letters as much more as the
     * words need. `share` is the part of it that the words take, where the rest is a picture.
     */
    func room(_ size: CGFloat, _ share: CGFloat = 1) -> CGFloat { size * (1 + max(0, fontScale - 1) * share) }

    /** Card corners per style, as on Android: soft (Navy, Olive), classical (Sacred, Plum), round and warm, or tight (Cloister). */
    var cardRadius: CGFloat {
        switch style {
        case .navyCream: 24
        case .classicSacred: 14
        case .warmTerracotta: 28
        case .oliveGold: 24
        case .royalPlum: 14
        case .cloisterSilver: 8
        }
    }

    var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: cardRadius, style: .continuous) }

    /** The gold hairline around cards, like the border of a printed page; Classic Sacred draws it a little stronger. */
    var goldEdge: Double {
        if style == .classicSacred { return colors.isDark ? 0.38 : 0.45 }
        return colors.isDark ? 0.24 : 0.32
    }

    func t(_ key: String, _ args: CVarArg...) -> String {
        args.isEmpty ? Strings.shared.text(key, language) : Strings.shared.format(key, language, args)
    }

    /** A count with its noun, from Android's plurals (`days#one`, `days#other`). */
    func plural(_ key: String, _ count: Int) -> String {
        t(count == 1 ? "\(key)#one" : "\(key)#other", count)
    }

    static let preview = AgapeTheme(style: .navyCream, dark: false, fontScale: 1, language: .english)
}

private extension DynamicTypeSize {
    /** The size of iOS's own reading text at this setting; `large` is the usual one. */
    var points: Double {
        switch self {
        case .xSmall: 14
        case .small: 15
        case .medium: 16
        case .large: 17
        case .xLarge: 19
        case .xxLarge: 21
        case .xxxLarge: 23
        case .accessibility1: 28
        case .accessibility2: 33
        case .accessibility3: 40
        case .accessibility4: 47
        case .accessibility5: 53
        @unknown default: 17
        }
    }
}

/**
 * Real black under the prayer screens when the person asked for it and the theme is dark, so that praying at night the
 * screen gives off as little light as possible (TrueBlack in Theme.kt). In light mode nothing changes.
 */
struct PrayerBlack: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    func body(content: Content) -> some View {
        if model.settings.prayerTrueBlack && theme.colors.isDark {
            var black = theme
            black.colors = theme.colors.trueBlack()
            return AnyView(content.environment(\.agape, black).background(Color.black.ignoresSafeArea()))
        }
        return AnyView(content)
    }
}

extension View {
    func prayerBlack() -> some View { modifier(PrayerBlack()) }
}

private struct OpeningDoneKey: EnvironmentKey {
    static let defaultValue = true
}

private struct CoveredKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /** Whether the first screen is whole and no opening covers it (RootView). */
    var openingDone: Bool {
        get { self[OpeningDoneKey.self] }
        set { self[OpeningDoneKey.self] = newValue }
    }

    /** Whether the logo, the opening or the transition to another Church lies over the app right now (RootView). */
    var covered: Bool {
        get { self[CoveredKey.self] }
        set { self[CoveredKey.self] = newValue }
    }
}

private struct AgapeThemeKey: EnvironmentKey {
    static let defaultValue = AgapeTheme.preview
}

extension EnvironmentValues {
    var agape: AgapeTheme {
        get { self[AgapeThemeKey.self] }
        set { self[AgapeThemeKey.self] = newValue }
    }
}
