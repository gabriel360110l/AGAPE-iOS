import XCTest
@testable import AGAPE

/** What the account form asks at each step, and the words it has for what goes wrong. */
final class AccountFormTests: XCTestCase {
    private func check(_ step: AccountStep, email: String = "a@b.nl", password: String = "12345678", code: String = "123456",
                       consent: Bool = true) -> String? {
        step.inputError(email: email, password: password, code: code, consent: consent)
    }

    func testCompleteInputCanBeSent() {
        for step in AccountStep.allCases { XCTAssertNil(check(step), "\(step)") }
    }

    func testANewAccountNeedsConsentAndSigningInDoesNot() {
        XCTAssertEqual(check(.create, consent: false), "auth_consent_missing")
        XCTAssertNil(check(.signIn, consent: false))
    }

    func testEachStepAsksOnlyForWhatItNeeds() {
        XCTAssertEqual(check(.reset, code: " "), "auth_code_missing")
        XCTAssertEqual(check(.confirm, code: ""), "auth_code_missing")
        XCTAssertNil(check(.create, code: ""))
        XCTAssertEqual(check(.reset, password: "1234567"), "auth_password_short")
        XCTAssertNil(check(.confirm, password: ""))
        for email in ["", "a", "@b", "@@b", "a@"] { XCTAssertEqual(check(.signIn, email: email), "auth_email_invalid", email) }
        XCTAssertNil(check(.signIn, email: " a@b.nl "))
    }

    func testAnswersOfTheServerGetTheirOwnWords() {
        XCTAssertEqual(AuthProblem(AuthError.refused(status: 403, code: "otp_expired")), .wrongCode)
        XCTAssertEqual(AuthProblem(AuthError.refused(status: 400, code: "invalid_credentials")), .wrongLogin)
        XCTAssertEqual(AuthProblem(AuthError.refused(status: 500, code: nil)), .other)
        XCTAssertEqual(AuthProblem(URLError(.notConnectedToInternet)), .other)
    }

    func testEveryStepAndEveryProblemHasItsTextInBothLanguages() {
        let steps = AccountStep.allCases.flatMap { [$0.titleKey, $0.actionKey] }
        for key in steps + AuthProblem.allCases.map(\.messageKey) + ["auth_consent_missing", "auth_code_missing", "auth_password_short"] {
            for language in AppLanguage.allCases { XCTAssertNotEqual(L(key, language), key, "\(key) \(language)") }
        }
    }
}
