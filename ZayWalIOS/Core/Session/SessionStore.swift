import Foundation
import Observation

/// Holds who is signed in. Tokens are persisted in the Keychain only.
@Observable
final class SessionStore {
    enum State: Equatable {
        case restoring
        case signedOut
        case signedIn(AuthUser)
    }

    private(set) var state: State = .restoring
    let repository: any AuthRepository
    private let keychain: KeychainStore
    private let key = "session"
    private var session: AuthSession?

    init(repository: any AuthRepository, keychain: KeychainStore = KeychainStore()) {
        self.repository = repository
        self.keychain = keychain
    }

    /// Runs once at launch. Refreshes the saved session, and keeps it if the
    /// server cannot be reached (offline start).
    func restore() async {
        guard state == .restoring else { return }
        guard let data = try? keychain.load(key),
              let saved = try? JSONDecoder().decode(AuthSession.self, from: data) else {
            state = .signedOut
            return
        }
        do {
            signIn(try await repository.refresh(refreshToken: saved.refreshToken))
        } catch AuthError.network {
            session = saved
            state = .signedIn(saved.user)
        } catch {
            clear()
        }
    }

    func signIn(_ session: AuthSession) {
        self.session = session
        if let data = try? JSONEncoder().encode(session) {
            try? keychain.save(data, for: key)
        }
        state = .signedIn(session.user)
    }

    func signOut() async {
        if let token = session?.refreshToken {
            try? await repository.logout(refreshToken: token)
        }
        clear()
    }

    private func clear() {
        session = nil
        try? keychain.delete(key)
        state = .signedOut
    }
}
