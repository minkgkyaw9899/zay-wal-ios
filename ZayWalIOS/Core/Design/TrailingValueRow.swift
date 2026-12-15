import SwiftUI

/// A label with a value on the trailing side. When the text is long (Burmese, large Dynamic Type)
/// the value drops below the label instead of squeezing or truncating it.
struct TrailingValueRow<Leading: View, Trailing: View>: View {
    @ViewBuilder let leading: Leading
    @ViewBuilder let trailing: Trailing

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                leading
                Spacer(minLength: Space.s)
                trailing
            }
            VStack(alignment: .leading, spacing: Space.xs) {
                leading
                trailing
            }
        }
    }
}
