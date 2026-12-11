import Foundation
import Observation

/// Holds who is signed in. The refresh token and user live in the Keychain.
/// The access token stays in memory only.
@Observable
final class SessionStore {
    enum State: Equatable {
        case restoring
        case signedOut
        case signedIn(AuthUser)
    }

    /// What is written to the Keychain. No access token.
    private struct SavedSession: Codable {
        let refreshToken: String
        let user: AuthUser
    }

    private(set) var state: State = .restoring
    let repository: any AuthRepository
    private let keychain: KeychainStore
    private let key = "session.v2"
    private var refreshToken: String?
    /// Kept for the first protected endpoint. Never persisted or logged.
    private var accessToken: String?
    /// One refresh at a time. A second parallel refresh with the same token
    /// looks like token theft to the server and revokes the whole session.
    private var refreshTask: Task<AuthSession, Error>?

    init(repository: any AuthRepository, keychain: KeychainStore = KeychainStore()) {
        self.repository = repository
        self.keychain = keychain
    }

    /// Runs once at launch. Refreshes the saved session. If the server cannot be
    /// reached or is busy, the saved session is kept (offline start). If the
    /// server says the token is dead, the session is cleared.
    func restore() async {
        guard state == .restoring else { return }
        try? keychain.delete("session")  // v1 format held the access token
        guard let data = try? keychain.load(key),
              let saved = try? JSONDecoder().decode(SavedSession.self, from: data) else {
            state = .signedOut
            return
        }
        refreshToken = saved.refreshToken
        do {
            _ = try await refreshSession()
        } catch let failure as AuthError where failure.keepsSavedSession {
            state = .signedIn(saved.user)
        } catch {
            clear()
        }
    }

    /// Single-flight refresh. The new pair is written to the Keychain before
    /// any caller can use it, and the old refresh token is replaced.
    @discardableResult
    func refreshSession() async throws -> AuthSession {
        if let refreshTask { return try await refreshTask.value }
        guard let token = refreshToken else { throw AuthError.sessionExpired }
        let task = Task { [repository] in
            let session = try await repository.refresh(refreshToken: token)
            self.signIn(session)
            return session
        }
        refreshTask = task
        defer { refreshTask = nil }
        return try await task.value
    }

    /// Current access token, or nil right after an offline start (refresh first).
    func currentAccessToken() -> String? { accessToken }

    /// Ends the session on this device without calling the server (it already rejected us).
    func endSession() { clear() }

    func signIn(_ session: AuthSession) {
        refreshToken = session.refreshToken
        accessToken = session.accessToken
        let saved = SavedSession(refreshToken: session.refreshToken, user: session.user)
        if let data = try? JSONEncoder().encode(saved) {
            try? keychain.save(data, for: key)
        }
        state = .signedIn(session.user)
    }

    /// Calls the server, then always deletes local tokens, whatever the result.
    func signOut() async {
        if let token = refreshToken {
            try? await repository.logout(refreshToken: token)
        }
        clear()
    }

    private func clear() {
        refreshToken = nil
        accessToken = nil
        try? keychain.delete(key)
        state = .signedOut
    }
}

extension AuthError {
    /// Failures that say nothing about the token itself, so the user stays signed in.
    var keepsSavedSession: Bool {
        switch self {
        case .network, .unavailable, .server, .rateLimited: true
        default: false
        }
    }
}
