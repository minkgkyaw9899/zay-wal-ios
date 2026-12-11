import SwiftUI

/// Gentle fade in and out for placeholder content that is loading.
/// With Reduce Motion on it stays still.
private struct SkeletonPulse: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDim = false

    func body(content: Content) -> some View {
        content
            .redacted(reason: .placeholder)
            .opacity(isDim ? 0.45 : 1)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { isDim = true }
            }
    }
}

extension View {
    /// Shows this view as a grey placeholder block that pulses.
    func skeleton() -> some View { modifier(SkeletonPulse()) }
}
