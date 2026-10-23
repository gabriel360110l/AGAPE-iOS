import SwiftUI

/** Everything a screen needs to draw in the current style: colours, type, shapes and the app language. */
struct AgapeTheme {
    let style: VisualStyle
    let colors: AgapeColors
    let type: AgapeType
    let language: AppLanguage

    init(style: VisualStyle, dark: Bool, fontScale: CGFloat, language: AppLanguage) {
        self.style = style
        self.colors = Palettes.of(style, dark: dark)
        self.type = AgapeType(style: style, scale: fontScale)
        self.language = language
    }

    /** Card corners per style, as on Android: soft, classical, or round and warm. */
    var cardRadius: CGFloat {
        switch style {
        case .navyCream: 24
        case .classicSacred: 14
        case .warmTerracotta: 28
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

private struct AgapeThemeKey: EnvironmentKey {
    static let defaultValue = AgapeTheme.preview
}

extension EnvironmentValues {
    var agape: AgapeTheme {
        get { self[AgapeThemeKey.self] }
        set { self[AgapeThemeKey.self] = newValue }
    }
}
