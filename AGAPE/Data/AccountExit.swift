import Foundation

/**
 * Leaving an account, by signing out or by deleting it (AccountExit.kt). Personal data on this device is only wiped once
 * it is safe elsewhere, or the person said that it may go.
 */
@MainActor
struct AccountExit {
    /** Sends the last progress to the account; false when that failed. */
    let push: @MainActor () async -> Bool
    /** Ends the session on this device, also without a connection. */
    let endSession: @MainActor () async -> Void
    /** Throws when the server did not delete the account. */
    let deleteAccount: @MainActor () async throws -> Void
    let clearLocal: @MainActor () -> Void

    /**
     * Signs out and removes the account's data from this device. False, with nothing changed, when the last progress could
     * not be saved in the account; `discardUnsaved` signs out all the same.
     */
    func signOut(discardUnsaved: Bool = false) async -> Bool {
        guard await push() || discardUnsaved else { return false }
        await endSession()
        clearLocal()
        return true
    }

    /** Deletes the account. False, with nothing wiped here, when the server did not confirm it. */
    func delete() async -> Bool {
        do { try await deleteAccount() } catch { return false }
        clearLocal()
        return true
    }
}
