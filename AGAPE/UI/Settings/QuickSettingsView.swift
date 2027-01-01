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
    @State private var deleteFailed = false
    @State private var openDoc: String?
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
                Section {
                    NavigationLink { AchievementsView() } label: { Label(theme.t("me_achievements"), systemImage: "trophy") }
                    NavigationLink { ActivityView() } label: { Label(theme.t("me_activity"), systemImage: "clock.arrow.circlepath") }
                    NavigationLink { SavedView(open: openRoute) } label: { Label(theme.t("me_saved"), systemImage: "bookmark") }
                    NavigationLink { HelpView() } label: { Label(theme.t("me_help"), systemImage: "questionmark.circle") }
                    if let feedback = Support.mail(subject: "AGAPE feedback (iOS \(Support.version))") {
                        Link(destination: feedback) { Label(theme.t("me_feedback"), systemImage: "envelope") }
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
                    NavigationLink {
                        ReminderSettingsView()
                    } label: {
                        Label(theme.t("day_title"), systemImage: "bell")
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
                    Button(theme.t("legal_terms")) { openDoc = "terms" }
                    Button(theme.t("legal_fonts")) { openDoc = "fonts" }
                    Button(theme.t("legal_privacy")) { openDoc = "privacy" }
                }
                Section {
                    if case let .signedIn(_, email, _) = model.auth.state, let email {
                        Text(email).foregroundStyle(theme.colors.inkMuted)
                    }
                    Button(theme.t("me_sign_out")) { confirmSignOut = true }
                    Button(theme.t("settings_delete_account"), role: .destructive) { confirmDelete = true }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AmbientBackground())
            .navigationTitle(theme.t("home_profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button { dismiss() } label: { Image(systemName: "checkmark") }
                }
            }
        }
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
            Text(theme.t("me_sign_out_text") + (model.settings.prayerIntentions.isEmpty ? "" : " " + theme.t("me_sign_out_intentions")))
        }
        .alert(theme.t("settings_delete_account"), isPresented: $confirmDelete) {
            Button(theme.t("settings_delete_confirm"), role: .destructive) {
                Task {
                    do { try await model.auth.deleteAccount() } catch { deleteFailed = true; return }
                    model.progress.clear()
                    model.settings.clearPersonal()
                }
            }
            Button(theme.t("cancel"), role: .cancel) {}
        } message: {
            Text(theme.t("settings_delete_text"))
        }
        .alert(theme.t("settings_delete_failed"), isPresented: $deleteFailed) {
            Button("OK", role: .cancel) {}
        }
        .sheet(item: Binding(get: { openDoc.map(LegalDoc.init) }, set: { openDoc = $0?.id })) { LegalSheet(doc: $0.id) }
    }

    private struct LegalDoc: Identifiable { let id: String }

    /** From a saved item: close the profile, then open the page on the tab underneath. */
    private func openRoute(_ route: Route) {
        dismiss()
        Task {
            try? await Task.sleep(for: .milliseconds(350))
            nav.open(route)
        }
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
