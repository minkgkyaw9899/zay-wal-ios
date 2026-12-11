import Foundation

nonisolated enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case burmese = "my"
    case english = "en"
    case vietnamese = "vi"
}

nonisolated struct AuthUser: Codable, Equatable, Sendable {
    let id: String
    let displayName: String
    let language: AppLanguage
}

nonisolated struct AuthSession: Codable, Equatable, Sendable {
    let accessToken: String
    let refreshToken: String
    let user: AuthUser
}

/// Server reply after an OTP is sent. Durations come from the server so the
/// 2 minute expiry lives in one place (server config).
nonisolated struct OTPChallenge: Codable, Equatable, Sendable {
    let expiresIn: Int
    let resendAfter: Int
}

/// Single-use token proving the email was verified (register or reset).
nonisolated struct VerificationToken: Codable, Equatable, Sendable {
    let token: String
}

nonisolated enum Email {
    /// Light client check only. The server is the authority.
    static func isValid(_ value: String) -> Bool {
        let parts = value.split(separator: "@", omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, parts[1].contains("."),
              !parts[1].hasPrefix("."), !parts[1].hasSuffix("."),
              !value.contains(" ") else { return false }
        return true
    }

    static func normalized(_ value: String) -> String {
        value.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

nonisolated enum Password {
    static let minimumLength = 8

    static func isValid(_ value: String) -> Bool {
        value.count >= minimumLength
    }
}
