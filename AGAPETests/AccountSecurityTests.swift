import XCTest
@testable import AGAPE

/** Google sign-in with PKCE, and nothing personal left in the settings after signing out. */
final class AccountSecurityTests: XCTestCase {
    /** The example of RFC 7636, appendix B. */
    func testPkceChallenge() {
        XCTAssertEqual(AuthStore.pkceChallenge("dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk"),
                       "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM")
    }

    func testClearPersonalIsKeptAfterARestart() {
        let defaults = UserDefaults(suiteName: "account-security-test-\(UUID().uuidString)")!
        let settings = SettingsStore(defaults: defaults)
        settings.prayerIntentions = ["1|LIVING|Anna"]
        settings.addRecentSearch("hope")
        settings.lastPosition = ReadingPosition(book: "JHN", chapter: 3, verse: 16)
        settings.clearPersonal()
        let reopened = SettingsStore(defaults: defaults)
        XCTAssertTrue(reopened.prayerIntentions.isEmpty)
        XCTAssertTrue(reopened.recentSearches.isEmpty)
        XCTAssertNil(reopened.lastPosition)
    }
}
