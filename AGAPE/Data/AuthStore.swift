import Foundation
import Observation
import Security

enum AuthState: Equatable {
    case loading
    case signedOut
    case signedIn(userId: String, email: String?, isLocalDev: Bool)

    var isSignedIn: Bool { if case .signedIn = self { true } else { false } }

    /** The account that keeps the progress; nil when signed out, and for the local test account. */
    var syncedUserId: String? {
        if case let .signedIn(id, _, isLocalDev) = self, !isLocalDev { id } else { nil }
    }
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

    /** A request to the project; `bearer` is the token of whoever is signed in. */
    func request(_ path: String, method: String, bearer: String? = nil, body: Data? = nil) -> URLRequest? {
        let base = url.absoluteString.hasSuffix("/") ? String(url.absoluteString.dropLast()) : url.absoluteString
        guard let address = URL(string: base + "/" + path) else { return nil }
        var request = URLRequest(url: address, timeoutInterval: 15)
        request.httpMethod = method
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(bearer ?? anonKey)", forHTTPHeaderField: "Authorization")
        return request
    }
}

/** What the account's server answered when it did not do what was asked; AuthProblem has the words for it. */
enum AuthError: Error {
    /** `code` is Supabase's own name for the reason. */
    case refused(status: Int, code: String?)
    case unexpected
}

/**
 * Accounts through Supabase Auth (e-mail and password, Google, and Sign in with Apple), talking to its REST API
 * directly so the app needs no third-party package (AuthRepository.kt). A new account and a forgotten password are
 * confirmed with a code from an e-mail. Google goes through Supabase's own sign-in page in a web authentication session;
 * Apple hands its identity token to Supabase. The session is kept in the Keychain and refreshed when it expires. The same
 * Supabase project and tables as the Android app (supabase/migrations in that repository).
 */
@MainActor
@Observable
final class AuthStore {
    private(set) var state: AuthState = .loading
    @ObservationIgnored private let config: SupabaseConfig?
    @ObservationIgnored private let network: URLSession
    @ObservationIgnored private let keychain: Keychain
    @ObservationIgnored private var session: Session?
    /** One refresh at a time: the server takes a refresh token only once. */
    @ObservationIgnored private var refreshing: Task<Void, Error>?
    /** What a right code opened, until the new password is set: when that one is refused, the same code still counts. */
    @ObservationIgnored private var recovery: (email: String, code: String, session: [String: Any])?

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

    /** A test brings a server and a Keychain place of its own. */
    init(config: SupabaseConfig? = SupabaseConfig.current, network: URLSession = .shared, keychain: Keychain = Keychain()) {
        self.config = config
        self.network = network
        self.keychain = keychain
        if config == nil {
            if let email = UserDefaults.standard.string(forKey: Self.devEmailKey) {
                state = .signedIn(userId: "local-dev", email: email, isLocalDev: true)
            } else {
                state = .signedOut
            }
            return
        }
        if let data = keychain.read(), let saved = try? JSONDecoder().decode(Session.self, from: data) {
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
        try adopt(await post("auth/v1/token?grant_type=password", ["email": Self.trimmed(email), "password": password]))
    }

    /** Returns true when the account still needs e-mail confirmation. */
    func signUp(email: String, password: String) async throws -> Bool {
        guard config != nil else { signInLocally(email); return false }
        let json = try await post("auth/v1/signup", ["email": Self.trimmed(email), "password": password])
        guard json["access_token"] != nil else { return true }
        try adopt(json)
        return false
    }

    /** Confirms a new account with the code from the e-mail, and signs in. */
    func confirmSignUp(email: String, code: String) async throws {
        guard config != nil else { return signInLocally(email) }
        try adopt(await verify("signup", email: email, code: code))
    }

    func resendConfirmation(email: String) async throws {
        guard config != nil else { return }
        _ = try await post("auth/v1/resend", ["type": "signup", "email": Self.trimmed(email)])
    }

    /** Sends an e-mail with a code for `resetPassword`. */
    func sendPasswordReset(email: String) async throws {
        guard config != nil else { return }
        _ = try await post("auth/v1/recover", ["email": Self.trimmed(email)])
    }

    /**
     * Sets a new password with the code from the e-mail, and signs in. The code alone already opens a session on the
     * server, but the app only opens once the password is set.
     */
    func resetPassword(email: String, code: String, newPassword: String) async throws {
        guard config != nil else { return signInLocally(email) }
        if recovery?.email != email || recovery?.code != code {
            let opened = try await verify("recovery", email: email, code: code)
            recovery = (email, code, opened)
        }
        guard let opened = recovery?.session, let token = opened["access_token"] as? String else { throw AuthError.unexpected }
        do {
            _ = try await send("auth/v1/user", method: "PUT", body: ["password": newPassword], bearer: token)
        } catch AuthError.refused(_, "same_password") {
            // The "new" password is the one the account already had: then it is set, and the code proved who it is.
        }
        try adopt(opened)
    }

    private func verify(_ type: String, email: String, code: String) async throws -> [String: Any] {
        try await post("auth/v1/verify", ["type": type, "email": Self.trimmed(email), "token": code.filter { !$0.isWhitespace }])
    }

    /** Where Supabase sends the browser back after Google; add it to the project's Redirect URLs. */
    static let callbackScheme = "agape"
    static let callbackURL = "agape://auth-callback"

    /** The page that signs in with Google, for a web authentication session; nil without Supabase keys. */
    var googleSignInURL: URL? {
        guard let config else { return nil }
        var parts = URLComponents(url: config.url.appendingPathComponent("auth/v1/authorize"), resolvingAgainstBaseURL: false)
        parts?.queryItems = [URLQueryItem(name: "provider", value: "google"), URLQueryItem(name: "redirect_to", value: Self.callbackURL)]
        return parts?.url
    }

    /** Without Supabase keys, Google and Apple sign in to a local test account, as on Android. */
    func signInLocallyWith(_ provider: String) { signInLocally("\(provider)-dev@agape.local") }

    /** The URL Supabase returned to: `agape://auth-callback#access_token=…&refresh_token=…&expires_in=…`. */
    func completeGoogleSignIn(_ callback: URL) async throws {
        var fields: [String: String] = [:]
        for part in [callback.fragment, URLComponents(url: callback, resolvingAgainstBaseURL: false)?.query].compactMap({ $0 }) {
            for pair in part.split(separator: "&") {
                let kv = pair.split(separator: "=", maxSplits: 1).map { String($0).removingPercentEncoding ?? String($0) }
                if kv.count == 2 { fields[kv[0]] = kv[1] }
            }
        }
        if let error = fields["error"] {
            // Turned back on Google's own page, which is not an error either.
            if error == "access_denied", fields["error_code"] == nil { return }
            throw AuthError.refused(status: 400, code: fields["error_code"])
        }
        guard let access = fields["access_token"], let refresh = fields["refresh_token"] else { throw AuthError.unexpected }
        let user = try await get("auth/v1/user", bearer: access)
        try adopt(["access_token": access, "refresh_token": refresh, "user": user,
                   "expires_in": Double(fields["expires_in"] ?? "") ?? 3600])
    }

    /** Apple's identity token and the raw nonce whose SHA-256 went into the Apple request. */
    func signInWithApple(idToken: String, nonce: String) async throws {
        let json = try await post("auth/v1/token?grant_type=id_token", ["provider": "apple", "id_token": idToken, "nonce": nonce])
        try adopt(json)
    }

    /**
     * Always ends signed out on this device, also without a connection, when the server cannot be told. Other devices
     * stay signed in.
     */
    func signOut() async {
        if let token = session?.accessToken { _ = try? await post("auth/v1/logout?scope=local", [:], bearer: token) }
        clear()
    }

    /**
     * Deletes the account and, by cascade, its synced data (the `delete_my_account` function on the server), and signs
     * out. Throws, and changes nothing here, when the server did not delete it.
     */
    func deleteAccount() async throws {
        if config != nil {
            guard let token = try await accessToken() else { throw AuthError.unexpected }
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

    private static func trimmed(_ email: String) -> String { email.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func signInLocally(_ email: String) {
        UserDefaults.standard.set(Self.trimmed(email), forKey: Self.devEmailKey)
        state = .signedIn(userId: "local-dev", email: Self.trimmed(email), isLocalDev: true)
    }

    private func clear() {
        session = nil
        keychain.delete()
        UserDefaults.standard.removeObject(forKey: Self.devEmailKey)
        state = .signedOut
    }

    private func refreshIfNeeded() async throws {
        if refreshing == nil {
            guard let current = session, current.expiresAt.timeIntervalSinceNow < 60 else { return }
            refreshing = Task {
                defer { refreshing = nil }
                try await refresh(current)
            }
        }
        try await refreshing?.value
    }

    private func refresh(_ current: Session) async throws {
        do {
            let json = try await post("auth/v1/token?grant_type=refresh_token", ["refresh_token": current.refreshToken])
            // Someone who signed out in the meantime stays signed out.
            if session?.refreshToken == current.refreshToken { try adopt(json) }
        } catch let AuthError.refused(status, _) where (400..<500).contains(status) && status != 408 && status != 429 {
            // The session has ended on the server: the person has to sign in again. A server that is only down or busy
            // signs nobody out.
            if session?.refreshToken == current.refreshToken { clear() }
        }
    }

    private func adopt(_ json: [String: Any]) throws {
        guard let access = json["access_token"] as? String,
              let refresh = json["refresh_token"] as? String,
              let user = json["user"] as? [String: Any],
              let id = user["id"] as? String
        else { throw AuthError.unexpected }
        let expiresIn = (json["expires_in"] as? Double) ?? 3600
        let new = Session(accessToken: access, refreshToken: refresh, expiresAt: Date().addingTimeInterval(expiresIn),
                          userId: id, email: user["email"] as? String)
        session = new
        recovery = nil
        if let data = try? JSONEncoder().encode(new) { keychain.save(data) }
        state = .signedIn(userId: id, email: new.email, isLocalDev: false)
    }

    private func post(_ path: String, _ body: [String: String], bearer: String? = nil) async throws -> [String: Any] {
        try await send(path, method: "POST", body: body, bearer: bearer)
    }

    private func get(_ path: String, bearer: String) async throws -> [String: Any] {
        try await send(path, method: "GET", body: nil, bearer: bearer)
    }

    private func send(_ path: String, method: String, body: [String: String]?, bearer: String?) async throws -> [String: Any] {
        let data = try body.map { try JSONSerialization.data(withJSONObject: $0) }
        guard let request = config?.request(path, method: method, bearer: bearer, body: data) else { throw AuthError.unexpected }
        let (answer, response) = try await network.data(for: request)
        let json = (try? JSONSerialization.jsonObject(with: answer)) as? [String: Any] ?? [:]
        guard let http = response as? HTTPURLResponse else { throw AuthError.unexpected }
        guard (200..<300).contains(http.statusCode) else {
            throw AuthError.refused(status: http.statusCode, code: json["error_code"] as? String)
        }
        return json
    }
}

/** The session, stored in the Keychain for this device only. */
struct Keychain {
    var service = "agape.app.auth"

    private var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: "session"]
    }

    func save(_ data: Data) {
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    func read() -> Data? {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: CFTypeRef?
        return SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess ? out as? Data : nil
    }

    func delete() {
        SecItemDelete(query as CFDictionary)
    }
}
