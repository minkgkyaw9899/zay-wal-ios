import Observation

@Observable
final class ForgotPasswordViewModel {
    enum Step { case email, code, newPassword }

    private(set) var step: Step = .email
    var email = ""
    var newPassword = ""
    private(set) var otp: OTPViewModel?
    private(set) var error: AuthError?
    private(set) var isLoading = false

    private let repository: any AuthRepository
    private let onFinished: () -> Void
    private var token: VerificationToken?

    init(repository: any AuthRepository, onFinished: @escaping () -> Void) {
        self.repository = repository
        self.onFinished = onFinished
    }

    var normalizedEmail: String { Email.normalized(email) }
    var canSendCode: Bool { Email.isValid(normalizedEmail) }
    var canReset: Bool { Password.isValid(newPassword) }

    func sendCode() async {
        guard canSendCode, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let address = normalizedEmail
            let challenge = try await repository.startPasswordReset(email: address)
            otp = OTPViewModel(
                challenge: challenge,
                verify: { [weak self] code in
                    guard let self else { return }
                    self.token = try await self.repository.verifyPasswordReset(email: address, code: code)
                    self.step = .newPassword
                },
                resend: { [repository] in try await repository.startPasswordReset(email: address) })
            error = nil
            step = .code
        } catch let failure as AuthError {
            error = failure
        } catch {
            self.error = .server
        }
    }

    var isRateLimited: Bool { error?.isRateLimited == true }

    /// Typing must not clear a rate limit, only the countdown ending does.
    func clearError() { if !isRateLimited { error = nil } }

    func endRateLimit() { if isRateLimited { error = nil } }

    func editEmail() {
        otp = nil
        error = nil
        step = .email
    }

    func reset() async {
        guard canReset, let token, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            try await repository.resetPassword(token: token, newPassword: newPassword)
            onFinished()
        } catch let failure as AuthError {
            error = failure
            if failure == .sessionExpired { editEmail() }
        } catch {
            self.error = .server
        }
    }
}
