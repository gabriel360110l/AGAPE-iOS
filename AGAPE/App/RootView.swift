import SwiftUI

/**
 * Applies the chosen style, theme mode, text size and language to the whole app, and shows onboarding (Welcome →
 * Terms → Church → Style → Sign in) until it is complete and the person is signed in.
 */
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme

    var body: some View {
        let s = model.settings
        let dark = isDark
        let theme = AgapeTheme(style: model.previewStyle ?? s.currentStyle, dark: dark, fontScale: s.fontScale, language: s.language)
        let inApp = s.readyForSignIn && model.auth.state.isSignedIn
        ZStack {
            if inApp {
                MainTabView().transition(.opacity)
            } else if model.auth.state != .loading {
                OnboardingView().transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: inApp)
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
