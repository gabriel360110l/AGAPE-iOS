import SwiftUI
import WidgetKit

/**
 * Applies the chosen style, theme mode, text size and language to the whole app, and shows onboarding (Welcome →
 * Terms → Church → Style → Sign in) until it is complete and the person is signed in.
 */
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    @State private var showIntro = true
    /** Bumped when the tradition changes, so the intro starts over with the new cross. */
    @State private var introRun = 0

    private var accountId: String {
        if case let .signedIn(id, _, _) = model.auth.state { return id }
        return ""
    }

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
            if showIntro {
                StartupIntro(tradition: s.tradition) {
                    withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.45)) { showIntro = false }
                }
                .id(introRun)
                .transition(.asymmetric(insertion: .opacity.animation(.linear(duration: 0.15)), removal: .opacity))
                .zIndex(1)
            }
        }
        .animation(.easeInOut(duration: 0.45), value: inApp)
        // On sign-in (and on start, when already signed in), the account's copy of the progress is merged in.
        .task(id: accountId) { await model.sync.pull() }
        // The widgets follow the Church, language and style of the app when the App Group is set up.
        .task(id: "\(s.currentTradition.rawValue)|\(s.language.rawValue)|\(s.currentStyle.rawValue)") {
            WidgetShare.save(tradition: s.currentTradition, language: s.language, style: s.currentStyle)
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: s.tradition) { old, new in
            // Replays on a switch between churches, not when the first one is picked during onboarding.
            guard old != nil, let new, old != new else { return }
            // The hours differ per church: reminders start over at the new prayer book's default hours.
            if !s.hourReminders.isEmpty, let book = model.content.prayerBook(new) {
                s.hourReminders = HourReminder.defaults(book.hours)
            }
            Reminders.reschedule(settings: s, content: model.content)
            introRun += 1
            withAnimation(.linear(duration: 0.15)) { showIntro = true }
        }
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
