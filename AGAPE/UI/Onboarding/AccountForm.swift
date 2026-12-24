import Accessibility
import AuthenticationServices
import CryptoKit
import SwiftUI
import UIKit

/** What the account form asks for. The last two follow an e-mail with a code. */
enum AccountStep: CaseIterable {
    case create, signIn, confirm, reset

    var titleKey: String {
        switch self {
        case .create: "auth_title_create"
        case .signIn: "auth_title_signin"
        case .confirm: "auth_title_confirm"
        case .reset: "auth_title_reset"
        }
    }

    var actionKey: String {
        switch self {
        case .create: "auth_create"
        case .signIn: "auth_signin"
        case .confirm: "auth_confirm"
        case .reset: "auth_reset"
        }
    }

    var asksCode: Bool { self == .confirm || self == .reset }
    var asksPassword: Bool { self != .confirm }

    /** The text for the first thing that is wrong with what was filled in, or nil when it can be sent. */
    func inputError(email: String, password: String, code: String, consent: Bool) -> String? {
        if !Self.isEmail(email) { return "auth_email_invalid" }
        if asksCode, code.allSatisfy(\.isWhitespace) { return "auth_code_missing" }
        if asksPassword, password.count < 8 { return "auth_password_short" }
        if self == .create, !consent { return Self.consentMissing }
        return nil
    }

    static let consentMissing = "auth_consent_missing"

    static func isEmail(_ text: String) -> Bool {
        let email = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let at = email.firstIndex(of: "@") else { return false }
        return at != email.startIndex && !email.hasSuffix("@")
    }
}

/**
 * Create an account or sign in with e-mail, Google or Apple (AccountForm.kt). On the first launch it is the last step and
 * can be passed over (`onWithoutAccount`): the app works fully without an account. From the profile it is opened to switch
 * on sync later (`showStep` false, nothing to pass over). A new account and a forgotten password are both confirmed with a
 * code from an e-mail, typed here, so no link has to find its way back to the app. With no Supabase keys in the build a
 * local test account is used, as on Android.
 */
struct AccountForm: View {
    @Environment(AppModel.self) private var model
    @Environment(\.agape) private var theme
    @Environment(\.webAuthenticationSession) private var webAuth
    @Binding var step: AccountStep
    var showStep = true
    var onWithoutAccount: (() -> Void)?

    private enum Field { case email, code, password }

    @State private var email = ""
    @State private var password = ""
    @State private var code = ""
    @State private var consent = false
    @State private var showsPrivacy = false
    @State private var busy = false
    /** The keys of the texts under the fields: what happens now, and what went wrong. */
    @State private var message: String?
    @State private var error: String?
    @FocusState private var focus: Field?
    /** The nonce of the Apple request in progress; Apple gets its SHA-256, Supabase the original. */
    @State private var appleNonce = ""

    var body: some View {
        let c = theme.colors
        ScrollView {
            VStack(spacing: 0) {
                heading
                if !model.auth.isConfigured {
                    AgapeCard {
                        Text(devNotice).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                    }
                    .padding(.top, 24)
                }
                fields.padding(.top, 24)
                underFields
                if let error, error != AccountStep.consentMissing { note(error, c.danger) }
                if let message { note(message, c.primary) }
                PrimaryButton(title: theme.t(step.actionKey), busy: busy, action: submit).padding(.top, 16)
                if !step.asksCode { otherWays }
                Button(theme.t(otherStepKey)) { if !busy { go(step == .signIn ? .create : .signIn) } }
                    .quietButton().padding(.top, 16)
                // On Android this stands with the button at the foot; here that would hide the button of Apple.
                if onWithoutAccount != nil {
                    Text(theme.t("auth_without_hint")).textRole(theme.type.bodySmall).foregroundStyle(c.inkMuted)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 24)
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        // Always in view on the first launch; out of the way while typing.
        .footBar(side: 24, shown: onWithoutAccount != nil && focus == nil) { withoutAccount }
        .sheet(isPresented: $showsPrivacy) { LegalSheet(doc: "privacy") }
        .onChange(of: consent) { if error == AccountStep.consentMissing { error = nil } }
        .onChange(of: error) { _, key in announce(key) }
        .onChange(of: message) { _, key in announce(key) }
        .onChange(of: step) { old, _ in
            // Away from a code there is only one way, back to signing in; the arrow at the top of the first steps goes there too.
            guard old.asksCode else { return }
            code = ""
            error = nil
            message = nil
        }
    }

    // MARK: Parts

    /** On the first launch as at every other step, else with an ornament over it. */
    @ViewBuilder
    private var heading: some View {
        let title = theme.t(step.titleKey)
        let subtitle = step.asksCode
            ? theme.t("auth_code_subtitle", email.trimmingCharacters(in: .whitespacesAndNewlines)) : theme.t("auth_subtitle")
        if showStep {
            StepHeading(step: 3, title: title, subtitle: subtitle)
        } else {
            Ornament(width: 140).padding(.top, 24)
            Text(title).textRole(theme.type.headlineLarge).foregroundStyle(theme.colors.ink)
                .multilineTextAlignment(.center).accessibilityAddTraits(.isHeader).padding(.top, 16)
            Text(subtitle).textRole(theme.type.bodyMedium).foregroundStyle(theme.colors.inkMuted)
                .multilineTextAlignment(.center).padding(.top, 8)
        }
    }

    private var otherStepKey: String {
        switch step {
        case .create: "auth_have_account"
        case .signIn: "auth_need_account"
        case .confirm, .reset: "auth_back_to_signin"
        }
    }

    private var fields: some View {
        VStack(spacing: 12) {
            if step.asksCode {
                field {
                    // iOS offers the code itself as soon as the e-mail is in.
                    TextField(theme.t("auth_code"), text: $code)
                        .textContentType(.oneTimeCode).keyboardType(.numberPad)
                        .focused($focus, equals: .code)
                }
            } else {
                field {
                    TextField(theme.t("auth_email"), text: $email)
                        .textContentType(.username).keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                        .focused($focus, equals: .email).submitLabel(.next)
                        .onSubmit { focus = .password }
                }
            }
            if step.asksPassword {
                field {
                    SecureField(theme.t(step == .reset ? "auth_password_new" : "auth_password"), text: $password)
                        .textContentType(step == .signIn ? UITextContentType.password : UITextContentType.newPassword)
                        .focused($focus, equals: .password).submitLabel(.go)
                        .onSubmit(submit)
                }
            }
        }
    }

    @ViewBuilder
    private var underFields: some View {
        switch step {
        case .create: consentRow.padding(.top, 14)
        case .signIn: trailing("auth_forgot", action: sendReset)
        case .reset: trailing("auth_code_again", action: sendReset)
        case .confirm:
            trailing("auth_code_again") {
                run {
                    try await model.auth.resendConfirmation(email: email)
                    message = "auth_confirm_sent"
                }
            }
        }
    }

    private func trailing(_ key: String, action: @escaping () -> Void) -> some View {
        Button(theme.t(key)) { if !busy { action() } }
            .quietButton()
            .frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 8)
    }

    /**
     * Asked before an account is made: what is kept there can show someone's faith, which the privacy law (GDPR, article
     * 9) only allows with explicit consent, and in the Netherlands that takes an age of 16.
     */
    private var consentRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $consent) {
                Text(theme.t("auth_consent")).textRole(theme.type.bodySmall).foregroundStyle(theme.colors.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .toggleStyle(TickBox())
            Button(theme.t("terms_read_privacy")) { showsPrivacy = true }.quietButton()
            if error == AccountStep.consentMissing { note(AccountStep.consentMissing, theme.colors.danger, gap: 0) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func note(_ key: String, _ color: Color, gap: CGFloat = 8) -> some View {
        Text(theme.t(key)).textRole(theme.type.bodySmall).foregroundStyle(color)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading).padding(.top, gap)
    }

    /** Google and Apple. They make an account when there is none yet, so the same question belongs there. */
    private var otherWays: some View {
        let c = theme.colors
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Rectangle().fill(c.line).frame(height: 1)
                Text(theme.t("auth_or")).textRole(theme.type.labelMedium).foregroundStyle(c.inkFaint)
                Rectangle().fill(c.line).frame(height: 1)
            }
            .padding(.vertical, 14)
            if step == .signIn { consentRow.padding(.bottom, 14) }
            Button { if consent { google() } else { error = AccountStep.consentMissing } } label: {
                HStack(spacing: 10) {
                    Text("G").font(.system(size: 18, weight: .bold)).foregroundStyle(c.primary)
                    Text(theme.t("auth_google")).textRole(theme.type.labelLarge).foregroundStyle(c.ink)
                }
                .frame(maxWidth: .infinity).frame(height: 50)
                .agapeGlass(.surface, in: Capsule(), interactive: true)
            }
            .buttonStyle(PressableStyle())
            .disabled(busy)
            SignInWithAppleButton(step == .create ? .signUp : .signIn) { request in
                appleNonce = Self.randomNonce()
                request.requestedScopes = [.email]
                request.nonce = Self.sha256(appleNonce)
            } onCompletion: { result in
                apple(result)
            }
            .signInWithAppleButtonStyle(c.isDark ? .white : .black)
            // Its words are fixed once it is made.
            .id(step)
            .frame(height: 50)
            .clipShape(Capsule())
            .disabled(busy)
            // Apple's button starts by itself; without consent this one takes the tap.
            .accessibilityHidden(!consent)
            .overlay {
                if !consent {
                    Button { error = AccountStep.consentMissing } label: { Color.clear.contentShape(Capsule()) }
                        .buttonStyle(.plain)
                        .accessibilityLabel(theme.t("auth_google").replacingOccurrences(of: "Google", with: "Apple"))
                }
            }
            .padding(.top, 10)
        }
    }

    private var withoutAccount: some View {
        Button { onWithoutAccount?() } label: {
            Text(theme.t("auth_without_account")).textRole(theme.type.labelLarge).foregroundStyle(theme.colors.ink)
                .frame(maxWidth: .infinity).frame(height: 50)
                .agapeGlass(.surface, in: Capsule(), interactive: true)
        }
        .buttonStyle(PressableStyle())
        .disabled(busy)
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

    // MARK: What the buttons do

    private func go(_ next: AccountStep, saying note: String? = nil) {
        if next == .reset { password = "" }
        code = ""
        error = nil
        message = note
        withAnimation(.snappy) { step = next }
    }

    private func submit() {
        if busy { return }
        if let wrong = step.inputError(email: email, password: password, code: code, consent: consent) { error = wrong; return }
        let auth = model.auth
        run {
            switch step {
            case .create:
                if try await auth.signUp(email: email, password: password) { go(.confirm, saying: "auth_confirm_sent") }
            case .signIn: try await auth.signIn(email: email, password: password)
            case .confirm: try await auth.confirmSignUp(email: email, code: code)
            case .reset: try await auth.resetPassword(email: email, code: code, newPassword: password)
            }
        }
    }

    private func sendReset() {
        guard AccountStep.isEmail(email) else { error = "auth_email_invalid"; return }
        run {
            try await model.auth.sendPasswordReset(email: email)
            go(.reset, saying: "auth_reset_sent")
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
            self.error = AuthProblem.other.messageKey
        case let .success(authorization):
            guard model.auth.isConfigured else { return model.auth.signInLocallyWith("apple") }
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let data = credential.identityToken, let token = String(data: data, encoding: .utf8) else {
                error = AuthProblem.other.messageKey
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
                let problem = AuthProblem(error)
                if problem == .notConfirmed {
                    go(.confirm, saying: problem.messageKey)
                    // The first code may be long gone; when a new one is refused (too soon), the old one still works.
                    try? await model.auth.resendConfirmation(email: email)
                } else {
                    self.error = problem.messageKey
                }
            }
            busy = false
        }
    }

    /** VoiceOver reads out what appears under the fields. */
    private func announce(_ key: String?) {
        if let key { AccessibilityNotification.Announcement(theme.t(key)).post() }
    }
}
