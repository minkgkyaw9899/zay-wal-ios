import SwiftUI

struct RegisterView: View {
    @State private var model: RegisterViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(repository: any AuthRepository, language: AppLanguage, onSignedIn: @escaping (AuthSession) -> Void) {
        _model = State(initialValue: RegisterViewModel(repository: repository, language: language, onSignedIn: onSignedIn))
    }

    private var stepNumber: Int {
        switch model.step {
        case .email: 1
        case .code: 2
        case .details: 3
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
        .sensoryFeedback(.success, trigger: model.step == .details)
    }

    @ViewBuilder
    private var content: some View {
        switch model.step {
        case .email: emailStep
        case .code: codeStep
        case .details: detailsStep
        }
    }

    private var emailStep: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            AuthHeader(title: "What is your email?",
                       subtitle: "We will send a code to confirm it is yours.")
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

    private var detailsStep: some View {
        VStack(alignment: .leading, spacing: Space.xl) {
            AuthHeader(title: "Almost done")
            VStack(alignment: .leading, spacing: Space.l) {
                TextFieldRow(title: "Your name", placeholder: "How housemates see you", text: $model.displayName,
                             contentType: .name, capitalization: .words)
                SecureFieldRow(title: "Password", placeholder: "Create a password", text: $model.password, contentType: .newPassword)
                Text("Use at least \(Password.minimumLength) characters.")
                    .font(.footnote)
                    .foregroundStyle(Token.textSecondary)
            }
            errorBanner
            PrimaryButton(title: "Create account", isLoading: model.isLoading) {
                Task { await model.complete() }
            }
            .disabled(!model.canComplete || model.isRateLimited)
        }
    }

    @ViewBuilder
    private var errorBanner: some View {
        if let error = model.error {
            ErrorBanner(error: error, onRateLimitEnd: model.endRateLimit)
        }
    }
}
