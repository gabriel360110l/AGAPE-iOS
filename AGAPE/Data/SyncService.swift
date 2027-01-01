import Foundation
import Observation

/**
 * Keeps progress in the account (SyncRepository.kt). Progress lives on the device first; after sign-in the account's
 * copy in `user_snapshots` is merged in, and every change is pushed a few seconds later. Nothing is pushed for an
 * account until its copy has been read, so a new phone never overwrites what is already there.
 */
@MainActor
@Observable
final class SyncService {
    private(set) var lastSynced: Date?
    @ObservationIgnored private let auth: AuthStore
    @ObservationIgnored private let progress: ProgressStore
    @ObservationIgnored private let config = SupabaseConfig.current
    /** The account whose copy has been merged in; pushes go only to that account. */
    @ObservationIgnored private var pulledFor: String?
    @ObservationIgnored private var pending: Task<Void, Never>?

    private static let table = "user_snapshots"

    init(auth: AuthStore, progress: ProgressStore) {
        self.auth = auth
        self.progress = progress
        progress.onChange = { [weak self] in self?.schedulePush() }
    }

    /** The signed-in Supabase account, if any (not the local test account). */
    private var userId: String? {
        if case let .signedIn(id, _, isLocalDev) = auth.state, !isLocalDev { return id }
        return nil
    }

    /** On sign-in and when the app comes back: merge the account's copy, then send the result back. */
    func pull() async {
        // The account's copy is merged into what this device has, so that is read first.
        await progress.load()
        guard let id = userId, config != nil else { pulledFor = nil; return }
        do {
            let rows = try await request("rest/v1/\(Self.table)?user_id=eq.\(id)&select=data", method: "GET", body: nil)
            // Signed out while the copy was on its way: it no longer belongs on this device.
            guard userId == id else { return }
            if let list = try JSONSerialization.jsonObject(with: rows) as? [[String: Any]],
               let data = list.first?["data"], JSONSerialization.isValidJSONObject(data) {
                let json = try JSONSerialization.data(withJSONObject: data)
                progress.merge(try JSONDecoder().decode(ProgressStore.Remote.self, from: json))
            }
            pulledFor = id
            await push()
        } catch {
            // Offline or the server refused: try again next time.
        }
    }

    func push() async {
        pending?.cancel()
        pending = nil
        guard let id = userId, id == pulledFor else { return }
        do {
            let data = try JSONSerialization.jsonObject(with: JSONEncoder().encode(progress.exportRemote()))
            let body = try JSONSerialization.data(withJSONObject: ["user_id": id, "data": data])
            _ = try await request("rest/v1/\(Self.table)?on_conflict=user_id", method: "POST", body: body,
                                  prefer: "resolution=merge-duplicates,return=minimal")
            lastSynced = Date()
        } catch {
            // Kept locally; the next change or pull sends it.
        }
    }

    /** Before signing out: send what is left, then forget the account here. */
    func signOut() async {
        await push()
        pulledFor = nil
    }

    private func schedulePush() {
        guard userId != nil else { return }
        pending?.cancel()
        pending = Task { [weak self] in
            try? await Task.sleep(for: .seconds(3))
            guard !Task.isCancelled else { return }
            await self?.push()
        }
    }

    private func request(_ path: String, method: String, body: Data?, prefer: String? = nil) async throws -> Data {
        guard let config, let token = try await auth.accessToken() else { throw URLError(.userAuthenticationRequired) }
        let base = config.url.absoluteString.hasSuffix("/") ? String(config.url.absoluteString.dropLast()) : config.url.absoluteString
        guard let url = URL(string: base + "/" + path) else { throw URLError(.badURL) }
        var r = URLRequest(url: url, timeoutInterval: 20)
        r.httpMethod = method
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue(config.anonKey, forHTTPHeaderField: "apikey")
        r.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let prefer { r.setValue(prefer, forHTTPHeaderField: "Prefer") }
        r.httpBody = body
        let (data, response) = try await URLSession.shared.data(for: r)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
