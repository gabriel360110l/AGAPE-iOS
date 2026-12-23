import Foundation
import Observation

/** The copy of the progress in the account, one per user. */
@MainActor
protocol SnapshotStore {
    /** Nil when the account has no copy yet. */
    func load(userId: String) async throws -> ProgressStore.Remote?
    func save(userId: String, _ progress: ProgressStore.Remote) async throws
}

/** The copies in the table `user_snapshots`, the same ones the Android app reads and writes. */
struct SupabaseSnapshotStore: SnapshotStore {
    let config: SupabaseConfig
    let auth: AuthStore

    private struct Row: Codable {
        var user_id: String?
        let data: ProgressStore.Remote?
    }

    func load(userId: String) async throws -> ProgressStore.Remote? {
        let rows = try await send("rest/v1/user_snapshots?user_id=eq.\(userId)&select=data", method: "GET")
        return try JSONDecoder().decode([Row].self, from: rows).first?.data
    }

    func save(userId: String, _ progress: ProgressStore.Remote) async throws {
        let row = try JSONEncoder().encode(Row(user_id: userId, data: progress))
        _ = try await send("rest/v1/user_snapshots?on_conflict=user_id", method: "POST", body: row,
                           prefer: "resolution=merge-duplicates,return=minimal")
    }

    private func send(_ path: String, method: String, body: Data? = nil, prefer: String? = nil) async throws -> Data {
        guard let token = try await auth.accessToken(), var request = config.request(path, method: method, bearer: token, body: body)
        else { throw URLError(.userAuthenticationRequired) }
        if let prefer { request.setValue(prefer, forHTTPHeaderField: "Prefer") }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw URLError(.badServerResponse) }
        return data
    }
}

/**
 * Keeps progress in the account (SyncRepository.kt). Progress lives on the device first; after sign-in the account's copy
 * is merged in, and every change is sent a few seconds later. Nothing is sent before the account's copy was read and
 * merged: a push replaces the whole copy, so progress from another device would be lost.
 */
@MainActor
final class SyncService {
    private let store: SnapshotStore?
    private let progress: ProgressStore
    private let userId: @MainActor () -> String?
    private let delay: Duration
    /** The account whose copy has been merged into this device since the app started. */
    private var mergedFor: String?
    /** A change waiting to be sent. */
    private var pending: Task<Void, Never>?
    /** The latest exchange with the account; the next one starts when it is done, so that two never cross. */
    private var latest: Task<Bool, Never>?

    /** `store` is nil without Supabase keys; `userId` gives the account signed in to now. */
    init(store: SnapshotStore?, progress: ProgressStore, delay: Duration = .seconds(3), userId: @escaping @MainActor () -> String?) {
        self.store = store
        self.progress = progress
        self.delay = delay
        self.userId = userId
        progress.onChange = { [weak self] in self?.pushSoon() }
    }

    /** On sign-in and when the app comes back: merges in what the account has by now, then sends the result. */
    @discardableResult
    func pull() async -> Bool { await exchange(reading: true) }

    /** Sends the progress, after merging the account's copy in when that has not happened yet. False when that failed. */
    @discardableResult
    func push() async -> Bool { await exchange(reading: false) }

    /** The account's progress has gone from this device: its copy has to be read again before anything is sent. */
    func forget() { mergedFor = nil }

    private func exchange(reading: Bool) async -> Bool {
        let before = latest
        // In a task of its own, so whoever asked for it can stop waiting without breaking it off halfway.
        let work = Task { () -> Bool in
            _ = await before?.value
            return await mergeAndSend(reading: reading)
        }
        latest = work
        return await work.value
    }

    private func mergeAndSend(reading: Bool) async -> Bool {
        // The account's copy is merged into what this device has, so that is read first.
        await progress.load()
        guard let store, let id = userId() else {
            mergedFor = nil
            return true
        }
        do {
            if reading || mergedFor != id {
                let copy = try await store.load(userId: id)
                // Signed out while the copy was on its way: it no longer belongs on this device.
                guard userId() == id else { return true }
                if let copy { progress.merge(copy) }
                mergedFor = id
            }
            // Everything up to now goes along; a later change is sent after this.
            pending?.cancel()
            pending = nil
            try await store.save(userId: id, progress.exportRemote())
            return true
        } catch {
            return false
        }
    }

    private func pushSoon() {
        guard store != nil, userId() != nil else { return }
        pending?.cancel()
        pending = Task { [weak self, delay] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            await self?.push()
        }
    }
}
