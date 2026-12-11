import Foundation
import Observation

/// Owns one OTP step: the entered code, expiry and resend timing.
/// Durations come from the server challenge (2 minute expiry is server config).
@Observable
final class OTPViewModel {
    let length = 6
    var code = ""
    private(set) var error: AuthError?
    private(set) var isVerifying = false
    private(set) var isResending = false
    private(set) var expiresAt: Date
    private(set) var resendAt: Date

    private let verify: (String) async throws -> Void
    private let resend: () async throws -> OTPChallenge

    init(
        challenge: OTPChallenge,
        verify: @escaping (String) async throws -> Void,
        resend: @escaping () async throws -> OTPChallenge
    ) {
        self.expiresAt = Date.now.addingTimeInterval(Double(challenge.expiresIn))
        self.resendAt = Date.now.addingTimeInterval(Double(challenge.resendAfter))
        self.verify = verify
        self.resend = resend
    }

    func endRateLimit() { if error?.isRateLimited == true { error = nil } }

    func isExpired(at date: Date) -> Bool { date >= expiresAt }
    func canResend(at date: Date) -> Bool { date >= resendAt && !isResending }

    func secondsLeft(at date: Date) -> Int {
        max(0, Int(expiresAt.timeIntervalSince(date).rounded(.up)))
    }

    /// Called when the code changes. Submits automatically when complete.
    func codeChanged() async {
        guard code.count == length else { return }
        await submit()
    }

    func submit() async {
        guard code.count == length, !isVerifying else { return }
        guard !isExpired(at: .now) else {
            error = .otpExpired
            code = ""
            return
        }
        isVerifying = true
        defer { isVerifying = false }
        do {
            try await verify(code)
            error = nil
            code = ""
        } catch let failure as AuthError {
            apply(failure)
            code = ""
        } catch {
            self.error = .server
            code = ""
        }
    }

    func resendCode() async {
        guard canResend(at: .now) else { return }
        isResending = true
        defer { isResending = false }
        do {
            let challenge = try await resend()
            expiresAt = Date.now.addingTimeInterval(Double(challenge.expiresIn))
            resendAt = Date.now.addingTimeInterval(Double(challenge.resendAfter))
            code = ""
            error = nil
        } catch let failure as AuthError {
            apply(failure)
        } catch {
            self.error = .server
        }
    }

    private func apply(_ failure: AuthError) {
        error = failure
        switch failure {
        case .otpExpired:
            expiresAt = .now
        case .rateLimited(let retryAfter):
            if let retryAfter { resendAt = Date.now.addingTimeInterval(Double(retryAfter)) }
        default:
            break
        }
    }
}
