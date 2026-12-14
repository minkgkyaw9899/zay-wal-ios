import SwiftUI

/// A member's name with role and Collector mark, no money. Shared by the people list and Settings.
struct MemberIdentity: View {
    let displayName: String
    let isMe: Bool
    let role: SpaceRole
    let isCollector: Bool
    var nameFont: Font = .body

    init(member: Member, nameFont: Font = .body) {
        self.init(displayName: member.displayName, isMe: member.isMe, role: member.role, isCollector: member.isCollector, nameFont: nameFont)
    }

    init(member: SpaceMember, nameFont: Font = .body) {
        self.init(displayName: member.displayName, isMe: member.isMe, role: member.role, isCollector: member.isCollector, nameFont: nameFont)
    }

    private init(displayName: String, isMe: Bool, role: SpaceRole, isCollector: Bool, nameFont: Font) {
        self.displayName = displayName
        self.isMe = isMe
        self.role = role
        self.isCollector = isCollector
        self.nameFont = nameFont
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Group {
                if isMe { Text("\(displayName) (you)") } else { Text(verbatim: displayName) }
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
        Text(role.label)
        if isCollector { Text("Collector") }
    }
}
