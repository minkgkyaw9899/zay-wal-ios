import SwiftUI

/// The single primary action on a screen. System glass-prominent style.
struct PrimaryButton: View {
    let title: LocalizedStringKey
    var isLoading = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Text(title).opacity(isLoading ? 0 : 1)
                if isLoading { ProgressView() }
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(Token.onPrimary)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
        .tint(Token.primary)
        .disabled(isLoading)
    }
}
