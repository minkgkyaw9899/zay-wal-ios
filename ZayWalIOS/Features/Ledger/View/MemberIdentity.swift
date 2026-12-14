import SwiftUI

/// A member's name with role and Collector mark, no money. Shared by the people list and Settings.
struct MemberIdentity: View {
    let member: Member
    var nameFont: Font = .body

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Group {
                if member.isMe { Text("\(member.displayName) (you)") } else { Text(verbatim: member.displayName) }
            }
            .font(nameFont)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s) { roleText }
                VStack(alignment: .leading) { roleText }
            }
            .font(.footnote)
            .foregroundStyle(Token.textSecondary)
        }
    }

    @ViewBuilder private var roleText: some View {
        Text(member.role.label)
        if member.isCollector { Text("Collector") }
    }
}
