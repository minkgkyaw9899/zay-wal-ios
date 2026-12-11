import Observation

@Observable
final class LoginViewModel {
    var email = ""
    var password = ""
    private(set) var error: AuthError?
    private(set) var isLoading = false

    private let repository: any AuthRepository
    private let onSignedIn: (AuthSession) -> Void

    init(repository: any AuthRepository, onSignedIn: @escaping (AuthSession) -> Void) {
        self.repository = repository
        self.onSignedIn = onSignedIn
    }

    var canSubmit: Bool { Email.isValid(Email.normalized(email)) && !password.isEmpty }

    func clearError() { error = nil }

    /// After a password reset the old password is wrong, so start clean.
    func resetPassword() { password = ""; error = nil }

    func login() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            onSignedIn(try await repository.login(email: Email.normalized(email), password: password))
            error = nil
        } catch let failure as AuthError {
            error = failure
        } catch {
            self.error = .server
        }
    }
}
