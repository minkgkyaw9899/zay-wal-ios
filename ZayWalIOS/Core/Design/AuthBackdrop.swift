import SwiftUI

/// A soft brand glow at the top of the screen. Decorative content-layer art,
/// never placed behind system bars (they stay system glass).
struct AuthBackdrop: View {
    var body: some View {
        EllipticalGradient(
            colors: [Token.primary.opacity(0.16), Token.primary.opacity(0)],
            center: .top,
            startRadiusFraction: 0,
            endRadiusFraction: 0.85)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
