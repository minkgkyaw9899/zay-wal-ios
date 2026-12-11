import Foundation

/// Typed auth failures. Views map each case to a message that says what
/// happened and what to do.
nonisolated enum AuthError: Error, Equatable, Sendable {
    case otpExpired
    case otpInvalid(attemptsLeft: Int?)
    case otpLocked
    case rateLimited(retryAfter: Int?)
    case invalidCredentials
    case weakPassword
    case validationFailed
    case sessionExpired
    case network
    case server
    case notConfigured

    /// Builds an error from the server's error envelope (`error.code`, `error.details`).
    init(code: String, retryAfter: Int?, attemptsLeft: Int?) {
        switch code {
        case "otp_expired": self = .otpExpired
        case "otp_invalid": self = .otpInvalid(attemptsLeft: attemptsLeft)
        case "otp_locked": self = .otpLocked
        case "rate_limited": self = .rateLimited(retryAfter: retryAfter)
        case "invalid_credentials": self = .invalidCredentials
        case "weak_password": self = .weakPassword
        case "validation_failed": self = .validationFailed
        case "token_invalid", "token_expired": self = .sessionExpired
        default: self = .server
        }
    }
}
