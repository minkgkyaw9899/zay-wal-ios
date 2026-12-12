import SwiftUI

struct LoginView: View {
    @State private var model: LoginViewModel
    @State private var isNoticeVisible = true
    let notice: LocalizedStringResource?
    let onForgotPassword: () -> Void

    init(
        repository: any AuthRepository,
        notice: LocalizedStringResource?,
        onSignedIn: @escaping (AuthSession) -> Void,
        onForgotPassword: @escaping () -> Void
    ) {
        _model = State(initialValue: LoginViewModel(repository: repository, onSignedIn: onSignedIn))
        self.notice = notice
        self.onForgotPassword = onForgotPassword
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xl) {
                AuthHeader(title: "Welcome back",
                           subtitle: "Log in with your email and password.")
                if let notice, isNoticeVisible {
                    StatusBanner(kind: .success, message: notice)
                }
                VStack(alignment: .leading, spacing: Space.l) {
                    TextFieldRow(title: "Email", placeholder: "name@example.com", text: $model.email,
                                 contentType: .username, keyboard: .emailAddress)
                    SecureFieldRow(title: "Password", placeholder: "Your password", text: $model.password)
                }
                if let error = model.error {
                    ErrorBanner(error: error, onRateLimitEnd: model.endRateLimit)
                }
                VStack(spacing: Space.s) {
                    PrimaryButton(title: "Log in", isLoading: model.isLoading) {
                        Task { await model.login() }
                    }
                    .disabled(!model.canSubmit || model.isRateLimited)
                    Button("Forgot password?", action: onForgotPassword)
                        .frame(minHeight: 44)
                }
            }
            .padding(Space.xl)
        }
        .background { AuthBackdrop() }
        .onChange(of: model.email) { model.clearError() }
        .onChange(of: model.password) { model.clearError() }
        .onChange(of: notice != nil) {
            isNoticeVisible = true
            model.resetPassword()
        }
        .onChange(of: model.error) { _, error in
            if error != nil { isNoticeVisible = false }
        }
        .scrollDismissesKeyboard(.interactively)
        .toolbarTitleDisplayMode(.inline)
    }
}
