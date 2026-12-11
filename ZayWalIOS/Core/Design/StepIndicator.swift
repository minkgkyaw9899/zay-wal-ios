import SwiftUI

/// Thin segmented progress for multi-step flows. `current` is 1-based.
struct StepIndicator: View {
    let current: Int
    let count: Int

    var body: some View {
        HStack(spacing: Space.xs) {
            ForEach(1...count, id: \.self) { index in
                Capsule()
                    .fill(index <= current ? Token.primary : Token.separator)
                    .frame(height: 4)
            }
        }
        .animation(Motion.step, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Step \(current) of \(count)"))
    }
}
