import SwiftUI

/// Labelled single-line input. The label sits above the field.
struct TextFieldRow: View {
    let title: LocalizedStringKey
    let placeholder: LocalizedStringKey
    @Binding var text: String
    var contentType: UITextContentType?
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .never
    var submitLabel: SubmitLabel = .next
    var onSubmit: () -> Void = {}
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(Token.textSecondary)
                .accessibilityHidden(true)
            TextField(text: $text, prompt: Text(placeholder).foregroundStyle(Token.textSecondary)) { Text(title) }
                .accessibilityLabel(Text(title))
                .focused($isFocused)
                .textContentType(contentType)
                .keyboardType(keyboard)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled()
                .submitLabel(submitLabel)
                .onSubmit(onSubmit)
                .frame(minHeight: 44)
                .padding(.horizontal, Space.l)
                .fieldSurface(isFocused: isFocused)
        }
    }
}
