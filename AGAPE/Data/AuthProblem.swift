import Foundation

/** What went wrong with an account, for a message in the reader's own language (AuthProblem.kt). */
enum AuthProblem: CaseIterable {
    case wrongLogin, notConfirmed, wrongCode, alreadyExists, weakPassword, invalidEmail, tooManyTries, other

    init(_ error: Error) {
        guard let refusal = error as? AuthError, case let .refused(_, code) = refusal else { self.init(code: nil); return }
        self.init(code: code)
    }

    /** From Supabase's own name for the reason (`error_code`). */
    init(code: String?) {
        self = switch code {
        case "invalid_credentials": .wrongLogin
        case "email_not_confirmed": .notConfirmed
        case "otp_expired": .wrongCode
        case "user_already_exists", "email_exists": .alreadyExists
        case "weak_password": .weakPassword
        case "email_address_invalid", "validation_failed": .invalidEmail
        case "over_request_rate_limit", "over_email_send_rate_limit": .tooManyTries
        default: .other
        }
    }

    var messageKey: String {
        switch self {
        case .wrongLogin: "auth_error_login"
        case .notConfirmed: "auth_confirm_sent"
        case .wrongCode: "auth_error_code"
        case .alreadyExists: "auth_error_exists"
        case .weakPassword: "auth_error_weak"
        case .invalidEmail: "auth_email_invalid"
        case .tooManyTries: "auth_error_wait"
        case .other: "auth_error_generic"
        }
    }
}
