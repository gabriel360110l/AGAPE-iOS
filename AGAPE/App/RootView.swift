import SwiftUI
import WidgetKit

/**
 * Applies the chosen style, theme mode, text size and language to the whole app, and shows onboarding (Welcome →
 * Terms → Church → Style → Account) until it is complete. Every start goes from the logo straight into the app, at the
 * place where it was closed; only the very first one plays the opening.
 */
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.dynamicTypeSize) private var phoneTextSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var solidBars
    /** The logo at the start (SplashView). It fades away once the app is `revealed`, and is then taken off. */
    @State private var splash = true
    @State private var revealed = false
    /** The church whose transition is running (the eagle for the Eastern Orthodox). */
    @State private var sacredTo: Tradition?
    /**
     * Whether the opening plays: on the very first launch, or when asked for again in Settings. Kept from the start of
     * the app, because `openingSeen` is saved as soon as it begins.
     */
    @State private var playOpening: Bool?
    /** The app's content, which fades in again after a language change (AgapeRoot's fade). */
    @State private var contentFade = 1.0

    private var opening: Bool { playOpening ?? model.settings.showsOpening }
    private var inApp: Bool { model.settings.opensApp(signedIn: model.auth.state.isSignedIn) }

    /** The logo gives way as soon as this is true: Home filled in and the last open pages put back, or else the welcome page. */
    private var firstScreenReady: Bool { opening || !inApp || (model.homeReady && model.placed) }
    /** Pages may hide the tab bar from here on. Where they are only put back now, there is no waiting for them (TabBarStrip). */
    private var openingDone: Bool {
        !opening && (revealed || firstScreenReady || (model.homeReady && TabBarStrip.stays(solidBars)))
    }

    var body: some View {
        let s = model.settings
        let dark = isDark
        let theme = AgapeTheme(style: model.previewStyle ?? s.currentStyle, dark: dark,
                               fontScale: AgapeTheme.fontScale(chosen: s.fontScale, phone: phoneTextSize),
                               phoneScale: AgapeTheme.phoneScale(phoneTextSize), language: s.language, glass: s.liquidGlass)
        ZStack {
            Group {
                if inApp {
                    MainTabView().transition(.opacity)
                } else if model.auth.state != .loading {
                    OnboardingView().transition(.opacity)
                }
            }
            .opacity(contentFade)
            switch sacredTo {
            case .easternOrthodox: EagleTransition(onSwap: { applySwitch() }, onDone: { sacredTo = nil }).zIndex(2)
            case .orientalOrthodox: StaffTransition(onSwap: { applySwitch() }, onDone: { sacredTo = nil }).zIndex(2)
            case .catholic: PortaSantaTransition(onSwap: { applySwitch() }, onDone: { sacredTo = nil }).zIndex(2)
            case nil: EmptyView()
            }
            // Its time starts when the logo gives way; on the very first launch it then reveals the welcome page.
            if opening && revealed {
                AgapeOpening(tradition: s.tradition) { playOpening = false }
                    .onAppear {
                        // Saved as it starts: an opening cut short (the app closed) does not come back on the next start.
                        playOpening = true
                        model.settings.openingSeen = true
                        model.settings.openingReplay = false
                    }
                    .zIndex(3)
            }
            if splash { SplashView(leaving: revealed).zIndex(4) }
        }
        // Asked for again in Settings: play it once more, even when it already played in this launch.
        .onChange(of: s.openingReplay) { _, replay in
            if replay { playOpening = true }
        }
        // A language change in the app is a short fade, as on Android, rather than a jump.
        .onChange(of: s.language) {
            guard inApp, !reduceMotion else { return }
            contentFade = 0
            withAnimation(.timingCurve(0.4, 0, 0.2, 1, duration: 0.32)) { contentFade = 1 }
        }
        // A church chosen in Settings: its transition covers the screen and the app switches underneath. With Reduce
        // Motion, the app switches with a short fade.
        .onChange(of: model.switchingTo) { _, new in
            guard let new else { return }
            Task {
                // The new Church's content is read off the main thread while the Settings sheet slides away, and the
                // transition (which swaps the Church after a fraction of a second) waits for it, so the new Church
                // never opens on a half-read prayer book or a main-thread read.
                async let ready: Void = model.loadHome(new, s.language, CivilDate())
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
        .statusBarHidden((opening && revealed) || sacredTo != nil)
        .animation(.easeInOut(duration: 0.45), value: inApp)
        .onAppear { if let held = LaunchArguments.holdChurch { sacredTo = held } }
        // On sign-in (and on start, when already signed in), the account's copy of the progress is merged in.
        .task(id: model.auth.state.syncedUserId) { await model.sync.pull() }
        // Someone who signed in before the account became optional counts as past that step, so signing out keeps the app open.
        .onChange(of: model.auth.state.isSignedIn, initial: true) { _, signedIn in
            if signedIn, !s.accountStepDone { s.accountStepDone = true }
        }
        .task { await model.prepareHome() }
        .task { await reveal() }
        // The widgets follow the Church, language and style of the app when the App Group is set up.
        .task(id: "\(s.currentTradition.rawValue)|\(s.language.rawValue)|\(s.currentStyle.rawValue)") {
            guard WidgetShare.save(tradition: s.currentTradition, language: s.language, style: s.currentStyle) else { return }
            // Off the main thread: it can wait on the system's widget service, and the first screen must not.
            DispatchQueue.global(qos: .utility).async { WidgetCenter.shared.reloadAllTimelines() }
        }
        .onChange(of: s.tradition) { old, new in
            // The first Church picked during onboarding: Home is prepared for it while the rest of onboarding runs.
            if old == nil, let new { Task { await model.loadHome(new, s.language, CivilDate()) } }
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
        .environment(\.openingDone, openingDone)
        .environment(\.covered, !revealed || opening || sacredTo != nil)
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

    /**
     * Takes the logo away once it has played and the first screen is whole. Everything the other pages need is read a
     * moment later, so the app's first frames run undisturbed.
     */
    private func reveal() async {
        let start = Date()
        while LaunchArguments.holdSplashMs != nil || !SplashTimeline.mayLeave(Date().timeIntervalSince(start) * 1000, ready: firstScreenReady) {
            do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
        }
        revealed = true
        // A little longer than the fade itself, which starts on the next frame.
        try? await Task.sleep(for: .milliseconds(Int(SplashTimeline.fadeMs) + 60))
        splash = false
        LaunchArguments.logoIsGone()
        try? await Task.sleep(for: .milliseconds(SplashTimeline.restDelayMs))
        await model.content.readTheRest()
    }

    private func applySwitch() {
        guard let new = model.switchingTo else { return }
        model.settings.tradition = new
        model.switchingTo = nil
    }
}
