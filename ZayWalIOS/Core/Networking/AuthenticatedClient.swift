import Foundation

/// What `AuthenticatedClient` needs from the signed-in session.
protocol AccessTokenProvider: Sendable {
    func storedAccessToken() async -> String?
    /// Single-flight refresh. Returns the new access token.
    func refreshedAccessToken() async throws -> String
    /// The server rejected the session for good. Clear it locally.
    func sessionEnded() async
}

extension SessionStore: AccessTokenProvider {
    func storedAccessToken() async -> String? { currentAccessToken() }
    func refreshedAccessToken() async throws -> String { try await refreshSession().accessToken }
    func sessionEnded() async { endSession() }
}

/// Adds the bearer token to protected calls. On a 401 it refreshes once and
/// retries once. If the refresh is refused, the session ends. Network and
/// server failures never sign the user out.
nonisolated struct AuthenticatedClient: Sendable {
    let client: APIClient
    let tokens: any AccessTokenProvider

    func get<Response: Decodable>(_ path: String) async throws -> Response {
        try await run { token in try await client.get(path, accessToken: token) }
    }

    func send<Response: Decodable>(_ path: String, body: some Encodable) async throws -> Response {
        try await run { token in try await client.send(path, body: body, accessToken: token) }
    }

    private func run<Response>(_ operation: (String) async throws -> Response) async throws -> Response {
        let first: String
        if let current = await tokens.storedAccessToken() {
            first = current
        } else {
            first = try await refreshOrEnd()
        }
        do {
            return try await operation(first)
        } catch AuthError.tokenInvalid {
            // The session is dead. Refreshing would only fail, so sign out now.
            await tokens.sessionEnded()
            throw AuthError.unauthorized
        } catch AuthError.unauthorized {
            let second = try await refreshOrEnd()
            do {
                return try await operation(second)
            } catch AuthError.unauthorized, AuthError.tokenInvalid {
                // A second 401 on the retry means sign out.
                await tokens.sessionEnded()
                throw AuthError.unauthorized
            }
        }
    }

    private func refreshOrEnd() async throws -> String {
        do {
            return try await tokens.refreshedAccessToken()
        } catch let failure as AuthError where failure == .unauthorized || failure == .sessionExpired {
            await tokens.sessionEnded()
            throw AuthError.unauthorized
        }
    }
}
