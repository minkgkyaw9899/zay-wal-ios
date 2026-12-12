import SwiftUI

/// One quiet value point on the welcome screen.
struct WelcomeFeatureRow: View {
    let symbol: String
    let title: LocalizedStringKey
    @ScaledMetric(relativeTo: .title3) private var tileSize: CGFloat = 48

    var body: some View {
        HStack(spacing: Space.l) {
            Image(systemName: symbol)
                .font(.title3)
                .foregroundStyle(Token.primary)
                .frame(width: tileSize, height: tileSize)
                .background(Token.primary.opacity(0.12), in: .rect(cornerRadius: Radius.field))
                .accessibilityHidden(true)
            Text(title)
                .foregroundStyle(Token.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
