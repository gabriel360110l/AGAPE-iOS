import CryptoKit
import Foundation
import Observation
import Security

enum AuthState: Equatable {
    case loading
    case signedOut
    case signedIn(userId: String, email: String?, isLocalDev: Bool)

    var isSignedIn: Bool { if case .signedIn = self { true } else { false } }
}

/**
 * The project keys for real accounts, from `AGAPE/Supabase.plist` (not committed; copy `Supabase.example.plist`).
 * Without them the app uses a local development account, as the Android app does, so every screen still works.
 */
struct SupabaseConfig {
    let url: URL
    let anonKey: String

    static let current: SupabaseConfig? = {
        guard let file = Bundle.main.url(forResource: "Supabase", withExtension: "plist"),
              let dict = NSDictionary(contentsOf: file) as? [String: String],
              let raw = dict["URL"], let url = URL(string: raw), url.host != nil,
              let key = dict["AnonKey"], !key.isEmpty, !key.hasPrefix("YOUR")
        else { return nil }
        return SupabaseConfig(url: url, anonKey: key)
    }()
}

enum AuthError: LocalizedError {
    case server(String)
    case generic

    var errorDescription: String? {
        switch self {
        case let .server(message): message
        case .generic: nil
        }
    }
}

/**
 * Accounts through Supabase Auth (e-mail and password, Google, and Sign in with Apple), talking to its REST API
 * directly so the app needs no third-party package. Google goes through Supabase's own sign-in page in a web
 * authentication session; Apple hands its identity token to Supabase. The session is kept in the Keychain and refreshed when it expires. The same Supabase project
 * and tables as the Android app (supabase/migrations in that repository).
 */
@MainActor
@Observable
final class AuthStore {
    private(set) var state: AuthState = .loading
    @ObservationIgnored private let config = SupabaseConfig.current
    @ObservationIgnored private var session: Session?

    /** False when no Supabase keys are configured and a local development account is used instead. */
    var isConfigured: Bool { config != nil }

    private struct Session: Codable {
        var accessToken: String
        var refreshToken: String
        var expiresAt: Date
        var userId: String
        var email: String?
    }

    private static let devEmailKey = "agape_dev_auth_email"

    init() {
        if config == nil {
            if let email = UserDefaults.standard.string(forKey: Self.devEmailKey) {
                state = .signedIn(userId: "local-dev", email: email, isLocalDev: true)
            } else {
                state = .signedOut
            }
            return
        }
        if let data = Keychain.read(), let saved = try? JSONDecoder().decode(Session.self, from: data) {
            session = saved
            // Offline-first: a stored session counts as signed in; it is refreshed when the network allows.
            state = .signedIn(userId: saved.userId, email: saved.email, isLocalDev: false)
            Task { try? await refreshIfNeeded() }
        } else {
            state = .signedOut
        }
    }

    // MARK: Actions

    func signIn(email: String, password: String) async throws {
        guard config != nil else { return signInLocally(email) }
        let body = ["email": email.trimmingCharacters(in: .whitespaces), "password": password]
        let json = try await post("auth/v1/token?grant_type=password", body)
        try adopt(json)
    }

    /** Returns true when the account still needs e-mail confirmation. */
    func signUp(email: String, password: String) async throws -> Bool {
        guard config != nil else { signInLocally(email); return false }
        let body = ["email": email.trimmingCharacters(in: .whitespaces), "password": password]
        let json = try await post("auth/v1/signup", body)
        if json["access_token"] != nil {
            try adopt(json)
            return false
        }
        return true
    }

    /** Where Supabase sends the browser back after Google; add it to the project's Redirect URLs. */
    static let callbackScheme = "agape"
    static let callbackURL = "agape://auth-callback"

    /**
     * The page that signs in with Google, for a web authentication session; nil without Supabase keys. PKCE: the callback
     * carries only a one-time code, useless without `verifier` (43 to 128 letters and digits), which never leaves the app.
     */
    func googleSignInURL(verifier: String) -> URL? {
        guard let config else { return nil }
        var parts = URLComponents(url: config.url.appendingPathComponent("auth/v1/authorize"), resolvingAgainstBaseURL: false)
        parts?.queryItems = [
            URLQueryItem(name: "provider", value: "google"), URLQueryItem(name: "redirect_to", value: Self.callbackURL),
            URLQueryItem(name: "code_challenge", value: Self.pkceChallenge(verifier)), URLQueryItem(name: "code_challenge_method", value: "s256"),
        ]
        return parts?.url
    }

    /** SHA-256 in base64url without padding (RFC 7636). */
    nonisolated static func pkceChallenge(_ verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }

    /** Without Supabase keys, Google and Apple sign in to a local test account, as on Android. */
    func signInLocallyWith(_ provider: String) { signInLocally("\(provider)-dev@agape.local") }

    /** The URL Supabase returned to: `agape://auth-callback?code=…`, or with an `error_description`. */
    func completeGoogleSignIn(_ callback: URL, verifier: String) async throws {
        var fields: [String: String] = [:]
        for part in [callback.fragment, URLComponents(url: callback, resolvingAgainstBaseURL: false)?.query].compactMap({ $0 }) {
            for pair in part.split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1).map { String($0).removingPercentEncoding ?? String($0) }
                if kv.count == 2 { fields[kv[0]] = kv[1] }
            }
        }
        if let message = fields["error_description"] ?? fields["error"] {
            throw AuthError.server(message.replacingOccurrences(of: "+", with: " "))
        }
        guard let code = fields["code"] else { throw AuthError.generic }
        try adopt(try await post("auth/v1/token?grant_type=pkce", ["auth_code": code, "code_verifier": verifier]))
    }

    /** Apple's identity token and the raw nonce whose SHA-256 went into the Apple request. */
    func signInWithApple(idToken: String, nonce: String) async throws {
        let json = try await post("auth/v1/token?grant_type=id_token", ["provider": "apple", "id_token": idToken, "nonce": nonce])
        try adopt(json)
    }

    func sendPasswordReset(email: String) async throws {
        guard config != nil else { return }
        _ = try await post("auth/v1/recover", ["email": email.trimmingCharacters(in: .whitespaces)])
    }

    func signOut() async {
        if config != nil, let token = session?.accessToken {
            _ = try? await post("auth/v1/logout", [:], bearer: token)
        }
        clear()
    }

    /** Deletes the account and, by cascade, its synced data (the `delete_my_account` function on the server). */
    func deleteAccount() async throws {
        if config != nil {
            try await refreshIfNeeded()
            guard let token = session?.accessToken else { throw AuthError.generic }
            _ = try await post("rest/v1/rpc/delete_my_account", [:], bearer: token)
        }
        clear()
    }

    /** A valid access token for API calls (sync), refreshed first if needed. */
    func accessToken() async throws -> String? {
        try await refreshIfNeeded()
        return session?.accessToken
    }

    // MARK: Session

    private func signInLocally(_ email: String) {
        let trimmed = email.trimmingCharacters(in: .whitespaces)
        UserDefaults.standard.set(trimmed, forKey: Self.devEmailKey)
        state = .signedIn(userId: "local-dev", email: trimmed, isLocalDev: true)
    }

    private func clear() {
        session = nil
        Keychain.delete()
        UserDefaults.standard.removeObject(forKey: Self.devEmailKey)
        state = .signedOut
    }

    private func refreshIfNeeded() async throws {
        guard let current = session, current.expiresAt.timeIntervalSinceNow < 60 else { return }
        do {
            let json = try await post("auth/v1/token?grant_type=refresh_token", ["refresh_token": current.refreshToken])
            try adopt(json)
        } catch AuthError.server {
            // The refresh token was revoked or has expired: the person has to sign in again.
            clear()
        }
    }

    private func adopt(_ json: [String: Any]) throws {
        guard let access = json["access_token"] as? String,
              let refresh = json["refresh_token"] as? String,
              let user = json["user"] as? [String: Any],
              let id = user["id"] as? String
        else { throw AuthError.generic }
        let expiresIn = (json["expires_in"] as? Double) ?? 3600
        let new = Session(accessToken: access, refreshToken: refresh, expiresAt: Date().addingTimeInterval(expiresIn),
                          userId: id, email: user["email"] as? String)
        session = new
        if let data = try? JSONEncoder().encode(new) { Keychain.save(data) }
        state = .signedIn(userId: id, email: new.email, isLocalDev: false)
    }

    private func post(_ path: String, _ body: [String: String], bearer: String? = nil) async throws -> [String: Any] {
        guard let config else { throw AuthError.generic }
        let base = config.url.absoluteString.hasSuffix("/") ? String(config.url.absoluteString.dropLast()) : config.url.absoluteString
        guard let url = URL(string: base + "/" + path) else { throw AuthError.generic }
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(bearer ?? config.anonKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (data, response) = try await URLSession.shared.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let message = (json["error_description"] ?? json["msg"] ?? json["message"]) as? String
            throw message.map { AuthError.server($0) } ?? AuthError.generic
        }
        return json
    }
}

/** The session, stored in the Keychain for this device only. */
private enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "agape.app.auth",
        kSecAttrAccount as String: "session",
    ]

    static func save(_ data: Data) {
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    static func read() -> Data? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? out as? Data : nil
    }

    static func delete() {
        SecItemDelete(query as CFDictionary)
    }
}
