import SwiftUI

/// Code entry step shared by register and forgot password.
struct OTPView: View {
    @Bindable var model: OTPViewModel
    let email: String
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            AuthHeader(title: "Enter the code",
                       subtitle: "We sent a 6-digit code to \(email).")

            OTPField(code: $model.code, length: model.length)

            TimelineView(.periodic(from: .now, by: 1)) { context in
                status(at: context.date)
            }
        }
        .onChange(of: model.code) {
            Task { await model.codeChanged() }
        }
    }

    @ViewBuilder
    private func status(at date: Date) -> some View {
        let expired = model.isExpired(at: date)
        VStack(alignment: .leading, spacing: Space.m) {
            if model.isVerifying {
                ProgressView()
            } else if expired {
                Label("Code expired", systemImage: "clock.badge.exclamationmark")
                    .foregroundStyle(Token.over)
            } else {
                let left = model.secondsLeft(at: date)
                Label("Code expires in \(Duration.seconds(left).formatted(.time(pattern: .minuteSecond).locale(locale)))",
                      systemImage: "clock")
                    .foregroundStyle(Token.textSecondary)
                    .monospacedDigit()
                    .accessibilityAddTraits(.updatesFrequently)
            }

            // After expiry only the expiry message matters, not an old wrong-code error.
            if let error = model.error, !expired || error == .otpExpired {
                ErrorBanner(error: error, onRateLimitEnd: model.endRateLimit)
            }

            if expired {
                PrimaryButton(title: "Send a new code", isLoading: model.isResending) {
                    Task { await model.resendCode() }
                }
                .disabled(!model.canResend(at: date))
            } else {
                Button {
                    Task { await model.resendCode() }
                } label: {
                    if model.canResend(at: date) {
                        Text("Resend code")
                    } else {
                        let wait = max(0, Int(model.resendAt.timeIntervalSince(date).rounded(.up)))
                        Text("Resend code in \(Duration.seconds(wait).formatted(.units(allowed: [.seconds], width: .narrow).locale(locale)))")
                    }
                }
                .frame(minHeight: 44)
                .disabled(!model.canResend(at: date))
            }
        }
    }
}
