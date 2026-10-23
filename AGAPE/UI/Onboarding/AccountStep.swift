import SwiftUI
import UIKit

/**
 * Step 3 of 4: create an account or sign in with e-mail. With no Supabase keys in the build a local test account is
 * used, as on Android. Sign in with Google (and, for the App Store, Sign in with Apple) follows.
 */
struct AccountStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme

    private enum Field { case email, password }

    @State private var createMode = true
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var message: String?
    @State private var error: String?
    @FocusState private var focus: Field?

    var body: some View {
        let c = theme.colors
        let auth = model.auth
        ScrollView {
            VStack(spacing: 0) {
                Kicker(theme.t("onboarding_step", 3, 4)).frame(maxWidth: .infinity, alignment: .leading)
                Ornament(width: 140).padding(.top, 16)
                Text(theme.t(createMode ? "auth_title_create" : "auth_title_signin"))
                    .textRole(theme.type.headlineLarge).foregroundStyle(c.ink).multilineTextAlignment(.center).padding(.top, 16)
                Text(theme.t("auth_subtitle")).textRole(theme.type.bodyMedium).foregroundStyle(c.inkMuted)
                    .multilineTextAlignment(.center).padding(.top, 8)

                if !auth.isConfigured {
                    AgapeCard {
                        Text(devNotice).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                    .padding(.top, 24)
                }

                VStack(spacing: 12) {
                    field {
                        TextField(theme.t("auth_email"), text: $email)
                            .textContentType(.emailAddress).keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never).autocorrectionDisabled()
                            .focused($focus, equals: .email).submitLabel(.next)
                            .onSubmit { focus = .password }
                    }
                    field {
                        SecureField(theme.t("auth_password"), text: $password)
                            .textContentType(createMode ? UITextContentType.newPassword : UITextContentType.password)
                            .focused($focus, equals: .password).submitLabel(.go)
                            .onSubmit(submit)
                    }
                }
                .padding(.top, 24)

                if !createMode {
                    Button(theme.t("auth_forgot")) { forgot() }
                        .buttonStyle(.borderless).tint(c.primary)
                        .frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 8)
                }
                if let error {
                    Text(error).textRole(theme.type.bodySmall).foregroundStyle(c.danger)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                }
                if let message {
                    Text(message).textRole(theme.type.bodySmall).foregroundStyle(c.primary)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8)
                }

                PrimaryButton(title: theme.t(createMode ? "auth_create" : "auth_signin"), busy: busy, action: submit)
                    .padding(.top, 16)

                Button(theme.t(createMode ? "auth_have_account" : "auth_need_account")) {
                    withAnimation(.snappy) { createMode.toggle() }
                    error = nil
                    message = nil
                }
                .buttonStyle(.borderless).tint(c.primary).padding(.top, 16)
            }
            .padding(.horizontal, 24).padding(.top, 60).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
    }

    private var devNotice: String {
        theme.language == .dutch
            ? "Ontwikkelversie: er zijn geen Supabase-sleutels ingesteld, dus er wordt een lokaal testaccount gebruikt. Kopieer Supabase.example.plist naar AGAPE/Supabase.plist om echte accounts te gebruiken."
            : "Development build: no Supabase keys are configured, so a local test account is used. Copy Supabase.example.plist to AGAPE/Supabase.plist to use real accounts."
    }

    private func field<F: View>(@ViewBuilder _ content: () -> F) -> some View {
        content()
            .textRole(theme.type.bodyLarge)
            .foregroundStyle(theme.colors.ink)
            .padding(.horizontal, 16).padding(.vertical, 14)
            .agapeGlass(.surface, in: theme.cardShape)
    }

    private func submit() {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || !trimmed.contains("@") { error = theme.t("auth_email_invalid"); return }
        if password.count < 8 { error = theme.t("auth_password_short"); return }
        run {
            if createMode {
                if try await model.auth.signUp(email: trimmed, password: password) { message = theme.t("auth_check_email") }
            } else {
                try await model.auth.signIn(email: trimmed, password: password)
            }
        }
    }

    private func forgot() {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        guard trimmed.contains("@") else { error = theme.t("auth_email_invalid"); return }
        run {
            try await model.auth.sendPasswordReset(email: trimmed)
            message = theme.t("auth_reset_sent")
        }
    }

    private func run(_ block: @escaping () async throws -> Void) {
        busy = true
        error = nil
        message = nil
        focus = nil
        Task {
            do { try await block() } catch {
                let text = (error as? LocalizedError)?.errorDescription
                self.error = text.flatMap { $0.count < 160 ? $0 : nil } ?? theme.t("auth_error_generic")
            }
            busy = false
        }
    }
}
