import Foundation

nonisolated struct LiveAuthRepository: AuthRepository {
    let client: APIClient

    private struct EmailBody: Encodable { let email: String }
    private struct VerifyBody: Encodable { let email: String; let otp: String }
    private struct TokenReply: Decodable { let registrationToken: String?; let resetToken: String? }
    private struct CompleteBody: Encodable {
        let registrationToken: String
        let displayName: String
        let password: String
        let language: AppLanguage
    }
    private struct LoginBody: Encodable { let email: String; let password: String }
    private struct ResetBody: Encodable { let resetToken: String; let newPassword: String }
    private struct RefreshBody: Encodable { let refreshToken: String }

    func startRegistration(email: String) async throws -> OTPChallenge {
        try await client.send("v1/auth/register/start", body: EmailBody(email: email))
    }

    func verifyRegistration(email: String, code: String) async throws -> VerificationToken {
        let reply: TokenReply = try await client.send(
            "v1/auth/register/verify", body: VerifyBody(email: email, otp: code))
        guard let token = reply.registrationToken else { throw AuthError.server }
        return VerificationToken(token: token)
    }

    func completeRegistration(
        token: VerificationToken, displayName: String, password: String, language: AppLanguage
    ) async throws -> AuthSession {
        try await client.send(
            "v1/auth/register/complete",
            body: CompleteBody(
                registrationToken: token.token, displayName: displayName,
                password: password, language: language))
    }

    func login(email: String, password: String) async throws -> AuthSession {
        try await client.send("v1/auth/login", body: LoginBody(email: email, password: password))
    }

    func startPasswordReset(email: String) async throws -> OTPChallenge {
        try await client.send("v1/auth/password/forgot", body: EmailBody(email: email))
    }

    func verifyPasswordReset(email: String, code: String) async throws -> VerificationToken {
        let reply: TokenReply = try await client.send(
            "v1/auth/password/verify", body: VerifyBody(email: email, otp: code))
        guard let token = reply.resetToken else { throw AuthError.server }
        return VerificationToken(token: token)
    }

    func resetPassword(token: VerificationToken, newPassword: String) async throws {
        try await client.sendDiscardingResponse(
            "v1/auth/password/reset",
            body: ResetBody(resetToken: token.token, newPassword: newPassword))
    }

    func refresh(refreshToken: String) async throws -> AuthSession {
        try await client.send("v1/auth/token/refresh", body: RefreshBody(refreshToken: refreshToken))
    }

    func logout(refreshToken: String) async throws {
        try await client.sendDiscardingResponse(
            "v1/auth/logout", body: RefreshBody(refreshToken: refreshToken))
    }
}
