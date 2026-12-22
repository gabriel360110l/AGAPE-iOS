import SwiftUI
import WidgetKit

/**
 * Applies the chosen style, theme mode, text size and language to the whole app, and shows onboarding (Welcome →
 * Terms → Church → Style → Sign in) until it is complete and the person is signed in.
 */
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    /** The opening, once per launch (AgapeOpening). */
    @State private var showIntro = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /** The church whose transition is running (the eagle for the Eastern Orthodox). */
    @State private var sacredTo: Tradition?
    /**
     * Whether the first-launch opening plays (once, on the very first launch, or when asked for again in Settings). Decided at start, because `openingSeen` is saved as soon as it begins.
     */
    @State private var playOpening: Bool?
    /** Long on a Sunday or feast of the reader's Church, once that day; short otherwise. Chosen once per launch. */
    @State private var introVersion: OpeningVersion?
    /** Home's data (progress, the Church's prayer book, today's saints) has been read in the background. */
    @State private var warmedUp = false
    /** The app's content, which fades in again after a language change (AgapeRoot's fade). */
    @State private var contentFade = 1.0

    private var accountId: String {
        if case let .signedIn(id, _, _) = model.auth.state { return id }
        return ""
    }

    var body: some View {
        let s = model.settings
        let dark = isDark
        let theme = AgapeTheme(style: model.previewStyle ?? s.currentStyle, dark: dark, fontScale: s.fontScale, language: s.language, glass: s.liquidGlass)
        let inApp = s.readyForSignIn && model.auth.state.isSignedIn
        let opening = playOpening ?? s.showsOpening
        ZStack {
            Group {
                if inApp {
                    MainTabView().transition(.opacity)
                } else if model.auth.state != .loading {
                    OnboardingView().transition(.opacity)
                }
            }
            .opacity(contentFade)
            if showIntro && !opening {
                let version = introVersion ?? OpeningChoice.version(firstOrReplay: false, tradition: s.tradition, date: CivilDate(),
                                                                    lastLongDay: s.lastLongOpening)
                // It fades itself away once Home is ready and is then taken off.
                AgapeOpening(version: version, tradition: s.tradition, ready: warmedUp) { showIntro = false }
                    .onAppear {
                        introVersion = version
                        if version == .long { model.settings.lastLongOpening = CivilDate().julianDay }
                    }
                    .zIndex(1)
            }
            // The very first launch (and "Play the opening again") always has the long one; it then reveals the page.
            if opening {
                AgapeOpening(version: .long, tradition: s.tradition, ready: true) {
                    showIntro = false
                    playOpening = false
                }
                .onAppear {
                    // Saved as it starts: an opening cut short (the app closed) does not come back on the next start.
                    playOpening = true
                    model.settings.openingSeen = true
                    model.settings.openingReplay = false
                    model.settings.lastLongOpening = CivilDate().julianDay
                }
                .zIndex(3)
            }
            switch sacredTo {
            case .easternOrthodox: EagleTransition(onSwap: { applySwitch() }, onDone: { sacredTo = nil }).zIndex(2)
            case .orientalOrthodox: StaffTransition(onSwap: { applySwitch() }, onDone: { sacredTo = nil }).zIndex(2)
            case .catholic: PortaSantaTransition(onSwap: { applySwitch() }, onDone: { sacredTo = nil }).zIndex(2)
            case nil: EmptyView()
            }
        }
        // A church chosen in Settings: its transition covers the screen and the app switches underneath. With Reduce
        // Motion, the app switches with a short fade.
        // A language change in the app is a short fade, as on Android, rather than a jump.
        // Asked for again in Settings: play it once more, even when it already played in this launch.
        .onChange(of: s.openingReplay) { _, replay in
            if replay { playOpening = true }
        }
        .onChange(of: s.language) {
            guard inApp, !reduceMotion else { return }
            contentFade = 0
            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.32)) { contentFade = 1 }
        }
        .onChange(of: model.switchingTo) { _, new in
            guard let new else { return }
            Task {
                // The new Church's content is read off the main thread while the Settings sheet slides away, and the
                // transition (which swaps the Church after a fraction of a second) waits for it, so the new Church
                // never opens on a half-read prayer book or a main-thread read.
                async let ready: Void = model.prepareSwitch(to: new)
                try? await Task.sleep(for: .milliseconds(350))
                await ready
                guard model.switchingTo == new else { return }
                if !reduceMotion {
                    sacredTo = new
                } else {
                    withAnimation(.easeInOut(duration: 0.35)) { applySwitch() }
                }
            }
        }
        // The clock would not be readable on every opening and transition (light on parchment, dark on the night).
        .statusBarHidden(showIntro || opening || sacredTo != nil)
        .animation(.easeInOut(duration: 0.45), value: inApp)
        .onAppear { if let held = LaunchArguments.holdChurch { sacredTo = held } }
        // On sign-in (and on start, when already signed in), the account's copy of the progress is merged in.
        .task(id: accountId) { await model.sync.pull() }
        // While the intro plays, Home's data is read in the background, so Home opens without a hitch.
        .task {
            await model.warmUp()
            warmedUp = true
        }
        // The widgets follow the Church, language and style of the app when the App Group is set up.
        .task(id: "\(s.currentTradition.rawValue)|\(s.language.rawValue)|\(s.currentStyle.rawValue)") {
            WidgetShare.save(tradition: s.currentTradition, language: s.language, style: s.currentStyle)
            WidgetCenter.shared.reloadAllTimelines()
        }
        .onChange(of: s.tradition) { old, new in
            // The first Church picked during onboarding: its prayer book is read while the rest of onboarding runs.
            if old == nil, let new { Task { await model.content.preloadPrayerBook(new) } }
            // Replays on a switch between churches, not when the first one is picked during onboarding.
            guard old != nil, let new, old != new else { return }
            Task {
                // Read in the background (usually already done during the transition).
                await model.content.preloadPrayerBook(new)
                // The hours differ per church: reminders start over at the new prayer book's default hours.
                if !s.hourReminders.isEmpty, let book = model.content.loadedPrayerBook(new) {
                    s.hourReminders = HourReminder.defaults(book.hours)
                }
                Reminders.reschedule(settings: s, content: model.content)
            }
        }
        .environment(\.agape, theme)
        .environment(\.openingDone, !showIntro && !opening)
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

    private func applySwitch() {
        guard let new = model.switchingTo else { return }
        model.settings.tradition = new
        model.switchingTo = nil
    }
}
