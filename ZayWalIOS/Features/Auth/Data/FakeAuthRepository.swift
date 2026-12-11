#if DEBUG
import Foundation

/// In-memory stand-in until the server ships. Fake data only.
/// Mirrors the spec: 6-digit code, expiry, 5 attempts, resend cooldown.
/// The code is always `123456`. Use `expiresIn: 5` to test expiry quickly.
final class FakeAuthRepository: AuthRepository, @unchecked Sendable {
    // @unchecked Sendable: all mutable state is guarded by `lock`.
    private let lock = NSLock()
    private struct Pending { var issuedAt: Date; var attempts: Int; var locked: Bool }
    private var pending: [String: Pending] = [:]
    private var sessions: [String: AuthUser] = [:]
    private var accounts: [String: (password: String, user: AuthUser)] = [:]

    private let expiresIn: Int
    private let resendAfter: Int
    private let maxAttempts = 5
    static let code = "123456"

    init(expiresIn: Int = 120, resendAfter: Int = 60) {
        self.expiresIn = expiresIn
        self.resendAfter = resendAfter
    }

    func startRegistration(email: String) async throws -> OTPChallenge {
        try await delay()
        return issue(for: email)
    }

    func verifyRegistration(email: String, code: String) async throws -> VerificationToken {
        try await delay()
        try check(code: code, for: email)
        return VerificationToken(token: "fake-registration-\(Email.normalized(email))")
    }

    func completeRegistration(
        token: VerificationToken, displayName: String, password: String, language: AppLanguage
    ) async throws -> AuthSession {
        try await delay()
        guard Password.isValid(password) else { throw AuthError.weakPassword }
        let email = String(token.token.dropFirst("fake-registration-".count))
        let user = AuthUser(id: UUID().uuidString, displayName: displayName, language: language)
        lock.withLock { accounts[email] = (password, user) }
        return session(for: user)
    }

    func login(email: String, password: String) async throws -> AuthSession {
        try await delay()
        let account = lock.withLock { accounts[Email.normalized(email)] }
        guard let account, account.password == password else { throw AuthError.invalidCredentials }
        return session(for: account.user)
    }

    func startPasswordReset(email: String) async throws -> OTPChallenge {
        try await delay()
        return issue(for: email)  // same reply for unknown emails
    }

    func verifyPasswordReset(email: String, code: String) async throws -> VerificationToken {
        try await delay()
        try check(code: code, for: email)
        return VerificationToken(token: "fake-reset-\(Email.normalized(email))")
    }

    func resetPassword(token: VerificationToken, newPassword: String) async throws {
        try await delay()
        guard Password.isValid(newPassword) else { throw AuthError.weakPassword }
        let email = String(token.token.dropFirst("fake-reset-".count))
        lock.withLock {
            if let old = accounts[email] { accounts[email] = (newPassword, old.user) }
        }
    }

    func refresh(refreshToken: String) async throws -> AuthSession {
        // Unknown token (for example after an app relaunch, memory is gone):
        // behave like an unreachable server so the saved session is kept.
        guard let user = lock.withLock({ sessions[refreshToken] }) else { throw AuthError.network }
        return session(for: user)
    }

    func logout(refreshToken: String) async throws {}

    // MARK: Helpers

    private func delay() async throws {
        try await Task.sleep(for: .milliseconds(400))
    }

    private func issue(for email: String) -> OTPChallenge {
        lock.withLock {
            pending[Email.normalized(email)] = Pending(issuedAt: .now, attempts: 0, locked: false)
        }
        return OTPChallenge(expiresIn: expiresIn, resendAfter: resendAfter)
    }

    private func check(code: String, for email: String) throws {
        let key = Email.normalized(email)
        let result: AuthError? = lock.withLock {
            guard var entry = pending[key] else { return .otpExpired }
            if entry.locked { return .otpLocked }
            if Date.now.timeIntervalSince(entry.issuedAt) > Double(expiresIn) {
                pending[key] = nil
                return .otpExpired
            }
            if code == Self.code {
                pending[key] = nil
                return nil
            }
            entry.attempts += 1
            entry.locked = entry.attempts >= maxAttempts
            pending[key] = entry
            return entry.locked ? .otpLocked : .otpInvalid(attemptsLeft: maxAttempts - entry.attempts)
        }
        if let result { throw result }
    }

    private func session(for user: AuthUser) -> AuthSession {
        let refresh = "fake-refresh-\(UUID().uuidString)"
        lock.withLock { sessions[refresh] = user }
        return AuthSession(accessToken: "fake-access-\(UUID().uuidString)",
                           refreshToken: refresh, user: user)
    }
}
#endif
