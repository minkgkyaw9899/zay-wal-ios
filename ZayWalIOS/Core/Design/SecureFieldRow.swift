import SwiftUI

/// Labelled password input with a show/hide toggle.
struct SecureFieldRow: View {
    let title: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var contentType: UITextContentType = .password
    @State private var isRevealed = false
    @FocusState private var isFocused: Bool

    private var prompt: Text { Text(placeholder).foregroundStyle(Token.textSecondary) }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Token.textSecondary)
                .accessibilityHidden(true)
            HStack {
                Group {
                    if isRevealed {
                        TextField(text: $text, prompt: prompt) { Text(title) }
                    } else {
                        SecureField(text: $text, prompt: prompt) { Text(title) }
                    }
                }
                .accessibilityLabel(Text(title))
                .focused($isFocused)
                .textContentType(contentType)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()

                Button {
                    isRevealed.toggle()
                    isFocused = true
                } label: {
                    Image(systemName: isRevealed ? "eye.slash" : "eye")
                        .frame(minWidth: 44, minHeight: 44)
                }
                .foregroundStyle(Token.textSecondary)
                .accessibilityLabel(isRevealed ? Text("Hide password") : Text("Show password"))
            }
            .padding(.leading, Space.l)
            .fieldSurface(isFocused: isFocused)
        }
    }
}
