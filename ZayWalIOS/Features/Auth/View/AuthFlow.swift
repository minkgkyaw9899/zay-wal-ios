import SwiftUI

struct AuthFlow: View {
    let session: SessionStore
    @Environment(LanguageStore.self) private var languageStore
    @State private var path: [AuthRoute] = []
    @State private var notice: LocalizedStringResource?

    var body: some View {
        NavigationStack(path: $path) {
            WelcomeView(
                onLogin: { path.append(.login) },
                onRegister: { path.append(.register) })
            .onChange(of: path.isEmpty) { _, isRoot in
                if isRoot { notice = nil }
            }
            .navigationDestination(for: AuthRoute.self) { route in
                switch route {
                case .login:
                    LoginView(
                        repository: session.repository,
                        notice: notice,
                        onSignedIn: session.signIn,
                        onForgotPassword: {
                            notice = nil
                            path.append(.forgotPassword)
                        })
                case .register:
                    RegisterView(repository: session.repository, language: languageStore.language,
                                 onSignedIn: session.signIn)
                case .forgotPassword:
                    ForgotPasswordView(repository: session.repository) {
                        notice = "Password changed. Log in with your new password."
                        path = [.login]
                    }
                }
            }
        }
    }
}

#if DEBUG
#Preview {
    AuthFlow(session: SessionStore(repository: FakeAuthRepository()))
        .environment(LanguageStore())
}
#endif
