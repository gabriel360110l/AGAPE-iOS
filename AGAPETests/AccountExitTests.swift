import XCTest
@testable import AGAPE

/** Signing out and deleting an account never wipe the phone while the data is not safe, or the account still there. */
@MainActor
final class AccountExitTests: XCTestCase {
    private final class Steps { var taken: [String] = [] }

    private func account(online: Bool, _ steps: Steps) -> AccountExit {
        AccountExit(push: { online }, endSession: { steps.taken.append("signOut") }, deleteAccount: {
            if !online { throw URLError(.notConnectedToInternet) }
            steps.taken.append("delete")
        }) { steps.taken.append("clear") }
    }

    func testAFailedDeletionWipesNothing() async {
        let steps = Steps()
        let left = await account(online: false, steps).delete()
        XCTAssertFalse(left)
        XCTAssertEqual(steps.taken, [])
    }

    func testADeletedAccountIsWipedFromThePhoneAfterwards() async {
        let steps = Steps()
        let left = await account(online: true, steps).delete()
        XCTAssertTrue(left)
        XCTAssertEqual(steps.taken, ["delete", "clear"])
    }

    func testSigningOutWaitsWhenTheProgressCannotBeSaved() async {
        let steps = Steps()
        let left = await account(online: false, steps).signOut()
        XCTAssertFalse(left)
        XCTAssertEqual(steps.taken, [])
    }

    func testSigningOutAnywayWorksWithoutAConnection() async {
        let steps = Steps()
        let left = await account(online: false, steps).signOut(discardUnsaved: true)
        XCTAssertTrue(left)
        XCTAssertEqual(steps.taken, ["signOut", "clear"])
    }
}
