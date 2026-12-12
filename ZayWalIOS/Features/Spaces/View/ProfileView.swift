import SwiftUI

/// Profile tab: cards that open a detail screen, and Log out at the bottom.
struct ProfileView: View {
    let user: AuthUser
    @Binding var path: [ProfileRoute]
    let onSignOut: () -> Void

    @State private var isConfirmingLogout = false
    @AppStorage(AppTheme.storageKey) private var theme: AppTheme = .system
    @Environment(LanguageStore.self) private var languageStore
    @ScaledMetric(relativeTo: .title) private var avatarSize: CGFloat = 48

    private var initial: String {
        user.displayName.first.map { String($0).uppercased() } ?? ""
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                Section {
                    NavigationLink(value: ProfileRoute.profile) {
                        HStack(spacing: Space.l) {
                            ZStack {
                                Circle().fill(Token.primary)
                                Text(verbatim: initial)
                                    .font(Typeface.headline)
                                    .foregroundStyle(Token.onPrimary)
                            }
                            .frame(width: avatarSize, height: avatarSize)
                            .accessibilityHidden(true)
                            Text(verbatim: user.displayName)
                                .font(Typeface.headline)
                                .foregroundStyle(Token.textPrimary)
                        }
                        .frame(minHeight: 44)
                    }
                }

                Section {
                    NavigationLink(value: ProfileRoute.language) {
                        SettingRow(title: "Language", systemImage: "globe",
                                   value: Text(verbatim: languageStore.language.nativeName))
                    }
                }

                Section {
                    NavigationLink(value: ProfileRoute.theme) {
                        SettingRow(title: "Theme", systemImage: "circle.lefthalf.filled",
                                   value: Text(theme.title))
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Text("Profile")
                        .font(Typeface.display)
                        .foregroundStyle(Token.textPrimary)
                        .fixedSize()
                        .accessibilityAddTraits(.isHeader)
                }
                .sharedBackgroundVisibility(.hidden)
            }
            .navigationDestination(for: ProfileRoute.self) { route in
                switch route {
                case .profile: ProfileDetailView(user: user)
                case .language: LanguageSelectView()
                case .theme: ThemeSelectView(theme: $theme)
                }
            }
            .safeAreaInset(edge: .bottom) {
                if path.isEmpty {
                    Button(role: .destructive) {
                        isConfirmingLogout = true
                    } label: {
                        Label("Log out", systemImage: "rectangle.portrait.and.arrow.right")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .tint(Token.over)
                    // Attached to the button so the sheet opens from it, at the bottom, not at the top.
                    .confirmationDialog("Log out of ZayWal?", isPresented: $isConfirmingLogout, titleVisibility: .visible) {
                        Button("Log out", role: .destructive, action: onSignOut)
                    }
                    .padding(.horizontal, Space.xl)
                    .padding(.bottom, Space.m)
                }
            }
        }
    }
}
