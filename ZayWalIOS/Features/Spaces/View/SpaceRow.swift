import SwiftUI

struct SpaceRow: View {
    let space: SpaceSummary

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            Text(verbatim: space.name)
                .font(Typeface.headline)
                .foregroundStyle(Token.textPrimary)
            Text(space.role.label)
                .font(.subheadline)
                .foregroundStyle(Token.textSecondary)
            Text("\(space.memberCount) members")
                .font(.subheadline)
                .foregroundStyle(Token.textSecondary)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
