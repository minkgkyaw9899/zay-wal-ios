import SwiftUI

/// Who is signed in. More profile details come in later phases.
struct ProfileDetailView: View {
    let user: AuthUser
    @ScaledMetric(relativeTo: .largeTitle) private var avatarSize: CGFloat = 96

    private var initial: String {
        user.displayName.first.map { String($0).uppercased() } ?? ""
    }

    var body: some View {
        List {
            Section {
                ZStack {
                    Circle().fill(Token.primary)
                    Text(verbatim: initial)
                        .font(Typeface.display)
                        .foregroundStyle(Token.onPrimary)
                }
                .frame(width: avatarSize, height: avatarSize)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.l)
                .accessibilityHidden(true)
            }
            .listRowBackground(Color.clear)

            Section {
                LabeledContent("Name") { Text(verbatim: user.displayName) }
                    .frame(minHeight: 44)
            }
        }
        .navigationTitle("Profile")
        .navigationBarTitleDisplayMode(.inline)
    }
}
