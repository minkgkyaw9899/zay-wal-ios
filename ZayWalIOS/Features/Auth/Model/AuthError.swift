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
    case conflict
    case unavailable
    case sessionExpired
    /// Access token rejected on a protected route (HTTP 401). The client refreshes once.
    case unauthorized
    /// HTTP 401 `token_invalid`: the session is dead (logout, reset, reuse). Never refresh, sign out.
    case tokenInvalid
    /// A server error code this layer does not know. Feature errors map it themselves.
    case rejected(code: String)
    case network
    case server
    case notConfigured

    var isRateLimited: Bool {
        if case .rateLimited = self { return true }
        return false
    }

    /// Builds an error from the server's error envelope (`error.code`, `error.details`).
    init(code: String, retryAfter: Int?, attemptsLeft: Int?, status: Int) {
        switch code {
        case "otp_expired": self = .otpExpired
        case "otp_invalid": self = .otpInvalid(attemptsLeft: attemptsLeft)
        case "otp_locked": self = .otpLocked
        case "rate_limited": self = .rateLimited(retryAfter: retryAfter)
        case "invalid_credentials": self = .invalidCredentials
        case "weak_password": self = .weakPassword
        case "validation_failed": self = .validationFailed
        case "conflict": self = .conflict
        case "unavailable": self = .unavailable
        case "token_invalid": self = status == 401 ? .tokenInvalid : .sessionExpired
        case "token_expired": self = status == 401 ? .unauthorized : .sessionExpired
        case "internal_error": self = .server
        default: self = .rejected(code: code)
        }
    }
}
