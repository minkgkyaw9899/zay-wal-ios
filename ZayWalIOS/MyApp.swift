import SwiftUI

@main struct MyApp: App {
    @State private var session = SessionStore(repository: makeAuthRepository())
    @State private var languageStore = LanguageStore()

    var body: some Scene {
        WindowGroup {
            RootView(session: session)
                .tint(Token.primary)
                .environment(languageStore)
                .environment(\.locale, languageStore.locale)
                .task { await session.restore() }
        }
    }
}

struct RootView: View {
    let session: SessionStore

    var body: some View {
        switch session.state {
        case .restoring:
            ProgressView()
                .accessibilityLabel("Loading")
        case .signedOut:
            AuthFlow(session: session)
        case .signedIn(let user):
            HomePlaceholderView(user: user) {
                Task { await session.signOut() }
            }
        }
    }
}
