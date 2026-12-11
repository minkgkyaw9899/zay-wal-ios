import Foundation

/// View models depend on this protocol, never on the network.
protocol AuthRepository: Sendable {
    func startRegistration(email: String) async throws -> OTPChallenge
    func verifyRegistration(email: String, code: String) async throws -> VerificationToken
    func completeRegistration(
        token: VerificationToken, displayName: String, password: String, language: AppLanguage
    ) async throws -> AuthSession

    func login(email: String, password: String) async throws -> AuthSession

    func startPasswordReset(email: String) async throws -> OTPChallenge
    func verifyPasswordReset(email: String, code: String) async throws -> VerificationToken
    func resetPassword(token: VerificationToken, newPassword: String) async throws

    func refresh(refreshToken: String) async throws -> AuthSession
    func logout(refreshToken: String) async throws
}
