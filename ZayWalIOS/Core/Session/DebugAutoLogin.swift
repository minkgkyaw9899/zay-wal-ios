#if DEBUG
import Foundation

/// Debug builds only. Lets a person or an agent sign in a fake account without typing.
/// The credentials come from the launch environment, never from the source, for example:
/// `SIMCTL_CHILD_ZAYWAL_DEBUG_EMAIL=demo@example.com SIMCTL_CHILD_ZAYWAL_DEBUG_PASSWORD=... xcrun simctl launch booted <bundle id>`
/// Without both variables it does nothing. The whole file is compiled out of Release.
enum DebugAutoLogin {
    @MainActor
    static func run(_ session: SessionStore) async {
        let environment = ProcessInfo.processInfo.environment
        guard let email = environment["ZAYWAL_DEBUG_EMAIL"], !email.isEmpty,
              let password = environment["ZAYWAL_DEBUG_PASSWORD"], !password.isEmpty else { return }
        // Always start from a clean state so the chosen account is the one signed in.
        if session.state != .signedOut { await session.signOut() }
        guard let signedIn = try? await session.repository.login(email: email, password: password) else { return }
        session.signIn(signedIn)
    }
}
#endif
