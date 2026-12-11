import SwiftUI

struct ForgotPasswordView: View {
    @State private var model: ForgotPasswordViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(repository: any AuthRepository, onFinished: @escaping () -> Void) {
        _model = State(initialValue: ForgotPasswordViewModel(repository: repository, onFinished: onFinished))
    }

    private var stepNumber: Int {
        switch model.step {
        case .email: 1
        case .code: 2
        case .newPassword: 3
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                StepIndicator(current: stepNumber, count: 3)
                content
                    .id(model.step)
                    .transition(Motion.stepTransition(reduceMotion: reduceMotion))
            }
            .padding(Space.xl)
        }
        .animation(Motion.step, value: model.step)
        .background { AuthBackdrop() }
        .scrollDismissesKeyboard(.interactively)
        .toolbarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: model.step == .newPassword)
    }

    @ViewBuilder
    private var content: some View {
        switch model.step {
        case .email: emailStep
        case .code: codeStep
        case .newPassword: passwordStep
        }
    }

    private var emailStep: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            AuthHeader(title: "Forgot your password?",
                       subtitle: "Enter your email and we will send a code if there is an account for it.")
            TextFieldRow(title: "Email", placeholder: "name@example.com", text: $model.email,
                         contentType: .emailAddress, keyboard: .emailAddress,
                         submitLabel: .send) {
                Task { await model.sendCode() }
            }
            errorBanner
            PrimaryButton(title: "Send code", isLoading: model.isLoading) {
                Task { await model.sendCode() }
            }
            .disabled(!model.canSendCode || model.isRateLimited)
        }
    }

    @ViewBuilder
    private var codeStep: some View {
        if let otp = model.otp {
            VStack(alignment: .leading, spacing: Space.s) {
                OTPView(model: otp, email: model.normalizedEmail)
                Button("Use a different email", action: model.editEmail)
                    .frame(minHeight: 44)
            }
        }
    }

    private var passwordStep: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            AuthHeader(title: "Choose a new password")
            VStack(alignment: .leading, spacing: Space.s) {
                SecureFieldRow(title: "New password", placeholder: "Choose a new password", text: $model.newPassword, contentType: .newPassword)
                Text("Use at least \(Password.minimumLength) characters.")
                    .font(.footnote)
                    .foregroundStyle(Token.textSecondary)
            }
            errorBanner
            PrimaryButton(title: "Change password", isLoading: model.isLoading) {
                Task { await model.reset() }
            }
            .disabled(!model.canReset || model.isRateLimited)
        }
    }

    @ViewBuilder
    private var errorBanner: some View {
        if let error = model.error {
            ErrorBanner(error: error, onRateLimitEnd: model.endRateLimit)
        }
    }
}
