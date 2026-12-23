import SwiftUI
import UIKit

/**
 * The profile, opened from the gear on Home (MeScreen.kt and SettingsScreen.kt): the streak and its numbers, medals,
 * activity, saved verses and prayers, help, then Church, style, light or dark, language, text size, reminders and the
 * account.
 */
struct QuickSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(Navigation.self) private var nav
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var confirmSignOut = false
    @State private var showsAbout = LaunchArguments.about != nil
    /** The Church picked in the list, waiting for the reader to confirm the change (as on Android). */
    @State private var pendingChurch: Tradition?

    private var sheetScheme: ColorScheme {
        switch model.settings.themeMode {
        case .light: .light
        case .dark: .dark
        // The screen's own trait is the phone's setting, whatever the app window was forced to.
        case .system: UIScreen.main.traitCollection.userInterfaceStyle == .dark ? .dark : .light
        }
    }

    var body: some View {
        @Bindable var settings = model.settings
        NavigationStack {
            Form {
                Section {
                    StreakCard()
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                Group {
                    Section {
                        NavigationLink { AchievementsView() } label: { Label(theme.t("me_achievements"), systemImage: "trophy") }
                        NavigationLink { ActivityView() } label: { Label(theme.t("me_activity"), systemImage: "clock.arrow.circlepath") }
                        NavigationLink { SavedView(open: openRoute) } label: { Label(theme.t("me_saved"), systemImage: "bookmark") }
                        NavigationLink { HelpView() } label: { Label(theme.t("me_help"), systemImage: "questionmark.circle") }
                        if let feedback = Support.mail(subject: "AGAPE feedback (iOS \(Support.version))") {
                            Link(destination: feedback) {
                                // In the same ink as the rows above it, where a link would take the style's colour.
                                Label { Text(theme.t("me_feedback")).foregroundStyle(Color.primary) } icon: { Image(systemName: "envelope") }
                            }
                        }
                    }
                    Section(theme.t("settings_church")) {
                        Picker(theme.t("settings_church"), selection: Binding(get: { settings.currentTradition }, set: { new in
                            // The church changes under its transition, once this sheet has closed (RootView).
                            guard new != settings.currentTradition else { return }
                            pendingChurch = new
                        })) {
                            ForEach(Tradition.allCases) { Text(theme.t($0.nameKey)).tag($0) }
                        }
                        .pickerStyle(.inline)
                        .labelsHidden()
                    }
                    Section(theme.t("settings_style")) {
                        // Six tappable tiles; a tap applies the style live, behind this sheet too.
                        StyleGrid(selected: settings.currentStyle) { new in withAnimation(.easeInOut) { settings.style = new } }
                            .padding(.vertical, 4)
                        Picker(theme.t("theme_system"), selection: $settings.themeMode) {
                            ForEach(ThemeMode.allCases) { Text(theme.t($0.nameKey)).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        Toggle(isOn: $settings.prayerTrueBlack) {
                            Text(theme.t("settings_true_black"))
                            Text(theme.t("settings_true_black_hint"))
                        }
                        Toggle(isOn: Binding(get: { settings.liquidGlass }, set: { on in withAnimation(.easeInOut) { settings.liquidGlass = on } })) {
                            Text(theme.t("settings_liquid_glass"))
                            Text(theme.t("settings_liquid_glass_hint"))
                        }
                    }
                    Section(theme.t("settings_language")) {
                        Picker(theme.t("settings_language"), selection: $settings.language) {
                            ForEach(AppLanguage.allCases) { Text($0.displayName).tag($0) }
                        }
                        .pickerStyle(.segmented)
                    }
                    Section(theme.t("settings_font_size")) {
                        Slider(value: $settings.fontScale, in: 0.85...1.6, step: 0.05)
                        Text(theme.t("settings_font_preview")).textRole(theme.type.scripture)
                        Toggle(isOn: $settings.readerIllustrations) {
                            Text(theme.t("settings_reader_art"))
                            Text(theme.t("settings_reader_art_hint"))
                        }
                    }
                    Section(theme.t("settings_notifications")) {
                        Toggle(isOn: Binding(get: { settings.prayerNotifications }, set: { on in
                            Task { await Reminders.setHours(on, settings: settings, content: model.content) }
                        })) {
                            Text(theme.t("settings_notify_hours"))
                            Text(theme.t("settings_notify_hours_hint"))
                        }
                        Toggle(isOn: Binding(get: { settings.inactivityReminders }, set: { on in
                            settings.inactivityReminders = on
                            Reminders.reschedule(settings: settings, content: model.content)
                        })) {
                            Text(theme.t("settings_notify_inactive"))
                            Text(theme.t("settings_notify_inactive_hint"))
                        }
                        NavigationLink {
                            ReminderSettingsView()
                        } label: {
                            Label(theme.t("day_title"), systemImage: "bell")
                        }
                    }
                    Section {
                        Button { showsAbout = true } label: {
                            HStack {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(theme.t("about_title")).foregroundStyle(theme.colors.ink)
                                        Text(theme.t("about_hint")).font(.footnote).foregroundStyle(theme.colors.inkMuted)
                                    }
                                    .multilineTextAlignment(.leading)
                                } icon: {
                                    Image(systemName: "info.circle")
                                }
                                Spacer(minLength: 8)
                                Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(.tertiary)
                            }
                        }
                    }
                    Section(theme.t("settings_more")) {
                        Button(theme.t("settings_replay_tour")) { model.settings.tourSeen = [] }
                        Button(theme.t("settings_replay_opening")) {
                            // The opening plays over the app, so the sheet slides away first.
                            dismiss()
                            Task { @MainActor in
                                try? await Task.sleep(for: .milliseconds(400))
                                model.settings.openingReplay = true
                            }
                        }
                    }
                    Section {
                        if case let .signedIn(_, email, _) = model.auth.state {
                            if let email { Text(email).foregroundStyle(theme.colors.inkMuted) }
                            Button(theme.t("me_sign_out")) { confirmSignOut = true }
                            Button(theme.t("settings_delete_account"), role: .destructive) { confirmDelete = true }
                        } else {
                            // The app works fully without an account; signing in only adds sync between devices.
                            NavigationLink { SignInView() } label: {
                                Label {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(theme.t("me_sign_in"))
                                        Text(theme.t("me_sign_in_hint")).font(.footnote).foregroundStyle(theme.colors.inkMuted)
                                    }
                                } icon: {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                }
                            }
                        }
                    }
                }
                .listRowBackground(theme.colors.surface)
            }
            .scrollContentBackground(.hidden)
            .background(AmbientBackground())
            .navigationTitle(theme.t("home_profile"))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(isPresented: $showsAbout) { AboutView() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Image(systemName: "checkmark") }
                }
            }
        }
        .softTopEdge()
        .presentationDetents([.large])
        // A sheet keeps the colour scheme it opened with; this makes it follow Light, Dark or Automatic at once.
        .preferredColorScheme(sheetScheme)
        .overlay {
            if !model.settings.tourSeen.contains(TourStop.me.rawValue) { TourOverlay(stop: .me) }
        }
        .alert(theme.t("settings_change_church"), isPresented: Binding(get: { pendingChurch != nil }, set: { if !$0 { pendingChurch = nil } })) {
            Button(theme.t("settings_change_church")) {
                guard let new = pendingChurch else { return }
                pendingChurch = nil
                model.switchingTo = new
                dismiss()
            }
            Button(theme.t("cancel"), role: .cancel) { pendingChurch = nil }
        } message: {
            Text(theme.t("settings_change_church_text", theme.t(pendingChurch?.nameKey ?? "")))
        }
        .alert(theme.t("me_sign_out"), isPresented: $confirmSignOut) {
            Button(theme.t("me_sign_out"), role: .destructive) {
                Task {
                    // What is not yet in the account goes there first; then this device forgets it.
                    await model.sync.signOut()
                    await model.auth.signOut()
                    model.progress.clear()
                    model.settings.clearPersonal()
                }
            }
            Button(theme.t("cancel"), role: .cancel) {}
        } message: {
            Text(theme.t("me_sign_out_text"))
        }
        .alert(theme.t("settings_delete_account"), isPresented: $confirmDelete) {
            Button(theme.t("settings_delete_confirm"), role: .destructive) {
                Task {
                    try? await model.auth.deleteAccount()
                    guard !model.auth.state.isSignedIn else { return }
                    model.progress.clear()
                    model.settings.clearPersonal()
                }
            }
            Button(theme.t("cancel"), role: .cancel) {}
        } message: {
            Text(theme.t("settings_delete_text"))
        }
    }

    /** From a saved item: close the profile, then open the page on the tab underneath. */
    private func openRoute(_ route: Route) {
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            nav.open(route)
        }
    }
}

/**
 * Signing in after starting without an account (SignInScreen.kt). The progress made on this phone stays and is merged into
 * the account; the page closes itself once the sign-in succeeds.
 */
private struct SignInView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AccountStep(showStep: false)
            .background(AmbientBackground())
            .navigationTitle(theme.t("me_sign_in"))
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: model.auth.state.isSignedIn) { _, signedIn in if signedIn { dismiss() } }
    }
}

/** The streak and what it is made of: days in a row, the longest run, chapters, hours and quizzes (MeScreen.kt). */
private struct StreakCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    var body: some View {
        let c = theme.colors
        let p = model.progress
        AgapeCard {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Kicker(theme.t("me_streak"))
                    Text(theme.plural("days", p.currentStreak)).textRole(theme.type.displaySmall).foregroundStyle(c.primary)
                    Text(theme.t("me_longest", p.longestStreak)).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                }
                Spacer()
                Flame(size: 44)
            }
            HStack(alignment: .top) {
                stat(p.chaptersRead, "me_stat_chapters")
                Spacer()
                stat(p.hoursPrayed, "me_stat_hours")
                Spacer()
                stat(p.quizzesPassed, "me_stat_quizzes")
                Spacer()
                stat(Achievement.earnedCount(p), "me_stat_medals")
            }
            .padding(.top, 16)
        }
    }

    private func stat(_ value: Int, _ key: String) -> some View {
        VStack(spacing: 2) {
            Text("\(value)").textRole(theme.type.headlineSmall).foregroundStyle(theme.colors.ink)
            Text(theme.t(key)).textRole(theme.type.labelSmall).foregroundStyle(theme.colors.inkMuted).multilineTextAlignment(.center)
        }
    }
}
