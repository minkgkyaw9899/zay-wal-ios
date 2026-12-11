import SwiftUI

/// A card row: icon and title on the left, the current value on the right.
/// Inside a `NavigationLink` the system adds the `>`.
struct SettingRow: View {
    let title: LocalizedStringKey
    let systemImage: String
    let value: Text

    var body: some View {
        HStack {
            Label(title, systemImage: systemImage)
                .foregroundStyle(Token.textPrimary)
            Spacer()
            value
                .foregroundStyle(Token.textSecondary)
        }
        .frame(minHeight: 44)
    }
}
