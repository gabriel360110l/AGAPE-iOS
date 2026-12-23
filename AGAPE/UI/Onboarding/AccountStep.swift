import AuthenticationServices
import CryptoKit
import SwiftUI
import UIKit

/**
 * Create an account or sign in with e-mail, Google or Apple. On the first launch it is the last step and can be passed
 * over (`onWithoutAccount`): the app works fully without an account. From the profile it is opened to switch on sync
 * later (`showStep` false, nothing to pass over). With no Supabase keys in the build a local test account is used, as on
 * Android (AccountForm).
 */
struct AccountStep: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.webAuthenticationSession) private var webAuth
    var showStep = true
    var onWithoutAccount: (() -> Void)?

    private enum Field { case email, password }

    @State private var createMode = true
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @State private var message: String?
    @State private var error: String?
    @FocusState private var focus: Field?
    /** The nonce of the Apple request in progress; Apple gets its SHA-256, Supabase the original. */
    @State private var appleNonce = ""

    var body: some View {
        let c = theme.colors
        let auth = model.auth
        ScrollView {
            VStack(spacing: 0) {
                if showStep {
                    Kicker(theme.t("onboarding_step", 3, 4)).frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 16)
                }
                Ornament(width: 140)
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

                HStack(spacing: 12) {
                    Rectangle().fill(c.line).frame(height: 1)
                    Text(theme.t("auth_or")).textRole(theme.type.labelMedium).foregroundStyle(c.inkFaint)
                    Rectangle().fill(c.line).frame(height: 1)
                }
                .padding(.vertical, 14)

                Button(action: google) {
                    HStack(spacing: 10) {
                        Text("G").font(.system(size: 18, weight: .bold)).foregroundStyle(c.primary)
                        Text(theme.t("auth_google")).textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                    }
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .agapeGlass(.surface, in: Capsule(), interactive: true)
                }
                .buttonStyle(PressableStyle())
                .disabled(busy)

                SignInWithAppleButton(createMode ? .signUp : .signIn) { request in
                    appleNonce = Self.randomNonce()
                    request.requestedScopes = [.email]
                    request.nonce = Self.sha256(appleNonce)
                } onCompletion: { result in
                    apple(result)
                }
                .signInWithAppleButtonStyle(c.isDark ? .white : .black)
                .frame(height: 50)
                .clipShape(Capsule())
                .padding(.top, 10)
                .disabled(busy)

                Button(theme.t(createMode ? "auth_have_account" : "auth_need_account")) {
                    withAnimation(.snappy) { createMode.toggle() }
                    error = nil
                    message = nil
                }
                .buttonStyle(.borderless).tint(c.primary).padding(.top, 16)
            }
            .padding(.horizontal, 24).padding(.top, showStep ? 60 : 24).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        // Always in view on the first launch; out of the way while typing.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let onWithoutAccount, focus == nil { withoutAccount(onWithoutAccount) }
        }
    }

    private func withoutAccount(_ action: @escaping () -> Void) -> some View {
        let c = theme.colors
        return VStack(alignment: .leading, spacing: 10) {
            Text(theme.t("auth_without_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: action) {
                Text(theme.t("auth_without_account")).textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                    .frame(maxWidth: .infinity).frame(height: 50)
                    .agapeGlass(.surface, in: Capsule(), interactive: true)
            }
            .buttonStyle(PressableStyle())
            .disabled(busy)
        }
        .padding(.horizontal, 24).padding(.vertical, 12)
        .background { c.surfaceSunken.ignoresSafeArea(edges: .bottom) }
        .overlay(alignment: .top) { Hairline() }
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

    private func google() {
        guard let url = model.auth.googleSignInURL else { return model.auth.signInLocallyWith("google") }
        run {
            do {
                let callback = try await webAuth.authenticate(using: url, callbackURLScheme: AuthStore.callbackScheme,
                                                              preferredBrowserSession: nil)
                try await model.auth.completeGoogleSignIn(callback)
            } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
                // Closing the sign-in page is not an error.
            }
        }
    }

    private func apple(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case let .failure(error):
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            self.error = theme.t("auth_error_generic")
        case let .success(authorization):
            guard model.auth.isConfigured else { return model.auth.signInLocallyWith("apple") }
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let data = credential.identityToken, let token = String(data: data, encoding: .utf8) else {
                error = theme.t("auth_error_generic")
                return
            }
            let nonce = appleNonce
            run { try await model.auth.signInWithApple(idToken: token, nonce: nonce) }
        }
    }

    private static func randomNonce() -> String {
        let chars = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String((0..<32).map { _ in chars[Int.random(in: 0..<chars.count)] })
    }

    private static func sha256(_ text: String) -> String {
        SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined()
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
