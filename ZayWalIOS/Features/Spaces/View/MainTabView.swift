import SwiftUI

/// The signed-in shell: Home and Settings in the system tab bar (Liquid Glass).
struct MainTabView: View {
    let user: AuthUser
    let repository: any SpaceRepository
    let ledger: any LedgerRepository
    let membership: any MembershipRepository
    let onSignOut: () -> Void

    enum Item: Hashable { case home, profile }

    @State private var selection: Item = .home
    @State private var incomingToken: String?
    @State private var profilePath: [ProfileRoute] = []
    @Environment(InviteInbox.self) private var inbox
    @Environment(LanguageStore.self) private var languageStore

    var body: some View {
        TabView(selection: $selection) {
            Tab("Home", systemImage: "house", value: Item.home) {
                HomeView(repository: repository, ledger: ledger, membership: membership, incomingToken: $incomingToken)
            }
            Tab("Profile", systemImage: "person.crop.circle", value: Item.profile) {
                ProfileView(user: user, path: $profilePath, onSignOut: onSignOut)
            }
        }
        // The system tab bar and bar titles keep the old text unless the tabs are rebuilt.
        // `profilePath` lives here so the open screen survives the rebuild.
        .id(languageStore.language)
        .onChange(of: inbox.pendingToken, initial: true) {
            if let token = inbox.pendingToken {
                selection = .home
                incomingToken = token
                inbox.clear()
            }
        }
    }
}
