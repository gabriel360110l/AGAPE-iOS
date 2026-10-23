import SwiftUI

/**
 * Applies the chosen style, theme mode, text size and language to the whole app. Onboarding (Welcome → Terms →
 * Church → Style → Sign in) will sit in front of the tabs here; until it is ported the app opens on Home with the
 * defaults, and Church and style can be changed from the gear on Home.
 */
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let s = model.settings
        let dark = isDark
        let theme = AgapeTheme(style: s.currentStyle, dark: dark, fontScale: s.fontScale, language: s.language)
        MainTabView()
            .environment(\.agape, theme)
            .environment(\.locale, s.language.locale)
            .tint(theme.colors.primary)
            .preferredColorScheme(s.themeMode == .system ? nil : (dark ? .dark : .light))
    }

    private var isDark: Bool {
        switch model.settings.themeMode {
        case .system: systemScheme == .dark
        case .light: false
        case .dark: true
        }
    }
}
