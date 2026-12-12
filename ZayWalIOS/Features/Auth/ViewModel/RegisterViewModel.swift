import Foundation
import Observation

@Observable
final class RegisterViewModel {
    enum Step { case email, code, details }

    private(set) var step: Step = .email
    var email = ""
    var displayName = ""
    var password = ""
    let language: AppLanguage
    private(set) var otp: OTPViewModel?
    private(set) var error: AuthError?
    private(set) var isLoading = false

    private let repository: any AuthRepository
    private let onSignedIn: (AuthSession) -> Void
    private var token: VerificationToken?

    init(
        repository: any AuthRepository,
        language: AppLanguage = .english,
        onSignedIn: @escaping (AuthSession) -> Void
    ) {
        self.repository = repository
        self.language = language
        self.onSignedIn = onSignedIn
    }

    var normalizedEmail: String { Email.normalized(email) }
    var canSendCode: Bool { Email.isValid(normalizedEmail) }
    var canComplete: Bool {
        !displayName.trimmingCharacters(in: .whitespaces).isEmpty && Password.isValid(password)
    }

    func sendCode() async {
        guard canSendCode, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let address = normalizedEmail
            let challenge = try await repository.startRegistration(email: address)
            otp = OTPViewModel(
                challenge: challenge,
                verify: { [weak self] code in
                    guard let self else { return }
                    self.token = try await self.repository.verifyRegistration(email: address, code: code)
                    self.step = .details
                },
                resend: { [repository] in try await repository.startRegistration(email: address) })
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

    /// Back from the code step, so the user can fix a mistyped email.
    func editEmail() {
        otp = nil
        error = nil
        step = .email
    }

    func complete() async {
        guard canComplete, let token, !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let name = displayName.trimmingCharacters(in: .whitespaces)
            onSignedIn(try await repository.completeRegistration(
                token: token, displayName: name, password: password, language: language))
            error = nil
        } catch let failure as AuthError {
            error = failure
            if failure == .sessionExpired { editEmail() }
        } catch {
            self.error = .server
        }
    }
}
