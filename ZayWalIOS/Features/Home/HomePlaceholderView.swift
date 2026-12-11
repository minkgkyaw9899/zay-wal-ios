import SwiftUI

/// Temporary signed-in screen until the Spaces phase.
struct HomePlaceholderView: View {
    let user: AuthUser
    let onSignOut: () -> Void
    @ScaledMetric(relativeTo: .largeTitle) private var avatarSize: CGFloat = 88

    private var initial: String {
        user.displayName.first.map { String($0).uppercased() } ?? ""
    }

    var body: some View {
        VStack(spacing: Space.xl) {
            ZStack {
                Circle().fill(Token.primary)
                Text(verbatim: initial)
                    .font(Typeface.display)
                    .foregroundStyle(Token.onPrimary)
            }
            .frame(width: avatarSize, height: avatarSize)
            .accessibilityHidden(true)

            VStack(spacing: Space.xs) {
                Text(verbatim: user.displayName)
                    .font(Typeface.title)
                    .foregroundStyle(Token.textPrimary)
                Text("You are signed in.")
                    .foregroundStyle(Token.textSecondary)
            }
            .multilineTextAlignment(.center)

            Button("Log out", action: onSignOut)
                .buttonStyle(.glass)
                .controlSize(.large)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { AuthBackdrop() }
    }
}
