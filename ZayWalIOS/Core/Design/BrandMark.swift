import SwiftUI

/// The ZayWal mark: a rounded tile with three ledger lines. Drawn, so it
/// scales with Dynamic Type and needs no image asset.
struct BrandMark: View {
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 52

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3)
            .fill(Token.primary)
            .frame(width: size, height: size)
            .overlay {
                VStack(alignment: .leading, spacing: size * 0.09) {
                    line(0.50)
                    line(0.34)
                    line(0.42)
                }
            }
            .accessibilityHidden(true)
    }

    private func line(_ width: CGFloat) -> some View {
        Capsule()
            .fill(Token.onPrimary)
            .frame(width: size * width, height: size * 0.1)
    }
}
