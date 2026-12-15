import SwiftUI

@main struct MyApp: App {
    @State private var session: SessionStore
    @State private var languageStore = LanguageStore()
    @State private var inbox = InviteInbox()
    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .system
    private let spaces: any SpaceRepository
    private let ledger: any LedgerRepository
    private let membership: any MembershipRepository

    init() {
        let store = SessionStore(repository: makeAuthRepository())
        _session = State(initialValue: store)
        spaces = makeSpaceRepository(session: store)
        ledger = makeLedgerRepository(session: store)
        membership = makeMembershipRepository(session: store)
    }

    var body: some Scene {
        WindowGroup {
            RootView(session: session, spaces: spaces, ledger: ledger, membership: membership)
                .tint(Token.primary)
                .environment(languageStore)
                .environment(inbox)
                .preferredColorScheme(theme.colorScheme)
                .onOpenURL { inbox.receive(url: $0) }
                .environment(\.locale, languageStore.locale)
                .task {
                    await session.restore()
                    #if DEBUG
                    await DebugAutoLogin.run(session)
                    #endif
                }
        }
    }
}

struct RootView: View {
    let session: SessionStore
    let spaces: any SpaceRepository
    let ledger: any LedgerRepository
    let membership: any MembershipRepository
    @Environment(InviteInbox.self) private var inbox

    var body: some View {
        switch session.state {
        case .restoring:
            ProgressView()
                .accessibilityLabel("Loading")
        case .signedOut:
            AuthFlow(session: session)
        case .signedIn(let user):
            MainTabView(user: user, repository: spaces, ledger: ledger, membership: membership) {
                inbox.clear()
                Task { await session.signOut() }
            }
        }
    }
}
