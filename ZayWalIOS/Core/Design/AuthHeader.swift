import SwiftUI

/// Large screen title with an optional quiet subtitle.
struct AuthHeader: View {
    let title: LocalizedStringKey
    var subtitle: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(title)
                .font(Typeface.title)
                .foregroundStyle(Token.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if let subtitle {
                Text(subtitle)
                    .foregroundStyle(Token.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
