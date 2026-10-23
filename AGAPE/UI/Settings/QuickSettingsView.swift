import SwiftUI

/**
 * Church, style, light or dark, language and text size, opened from the gear on Home. The full profile and settings
 * screen (account, notifications, saved, achievements) replaces it once ported.
 */
struct QuickSettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.dismiss) private var dismiss
    @State private var confirmDelete = false
    @State private var openDoc: String?

    var body: some View {
        @Bindable var settings = model.settings
        NavigationStack {
            Form {
                Section(theme.t("settings_church")) {
                    Picker(theme.t("settings_church"), selection: Binding(get: { settings.currentTradition }, set: { settings.tradition = $0 })) {
                        ForEach(Tradition.allCases) { Text(theme.t($0.nameKey)).tag($0) }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }
                Section(theme.t("settings_style")) {
                    Picker(theme.t("settings_style"), selection: Binding(get: { settings.currentStyle }, set: { settings.style = $0 })) {
                        ForEach(VisualStyle.allCases) { style in
                            HStack(spacing: 12) {
                                Swatch(style: style)
                                Text(theme.t(style.nameKey))
                            }
                            .tag(style)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                    Picker(theme.t("theme_system"), selection: $settings.themeMode) {
                        ForEach(ThemeMode.allCases) { Text(theme.t($0.nameKey)).tag($0) }
                    }
                    .pickerStyle(.segmented)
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
                }
                Section(theme.t("settings_more")) {
                    Button(theme.t("legal_terms")) { openDoc = "terms" }
                    Button(theme.t("legal_privacy")) { openDoc = "privacy" }
                }
                Section {
                    if case let .signedIn(_, email, _) = model.auth.state, let email {
                        Text(email).foregroundStyle(theme.colors.inkMuted)
                    }
                    Button(theme.t("me_sign_out")) {
                        Task { await model.auth.signOut() }
                    }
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
        .alert(theme.t("settings_delete_account"), isPresented: $confirmDelete) {
            Button(theme.t("settings_delete_confirm"), role: .destructive) {
                Task { try? await model.auth.deleteAccount() }
            }
            Button(theme.t("cancel"), role: .cancel) {}
        } message: {
            Text(theme.t("settings_delete_text"))
        }
        .sheet(item: Binding(get: { openDoc.map(LegalDoc.init) }, set: { openDoc = $0?.id })) { LegalSheet(doc: $0.id) }
    }

    private struct LegalDoc: Identifiable { let id: String }
}

/** The three colours of a style, as a small round sample. */
private struct Swatch: View {
    let style: VisualStyle
    var body: some View {
        let light = Palettes.of(style, dark: false)
        HStack(spacing: -6) {
            Circle().fill(light.background).overlay(Circle().stroke(light.line))
            Circle().fill(light.primary)
            Circle().fill(light.accent)
        }
        .frame(height: 22)
        .frame(width: 54)
    }
}
