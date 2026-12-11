import SwiftUI

/// One-time code entry. A single text field drives the visible boxes, so iOS
/// one-time-code autofill, paste and VoiceOver all work on the real field.
struct OTPField: View {
    @Binding var code: String
    var length = 6
    @FocusState private var isFocused: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isFocused)
                .opacity(0.011)
                .accessibilityLabel(Text("Verification code"))
                .onChange(of: code) { _, new in
                    // Keep digits only (paste with spaces or dashes works). Digits from other
                    // scripts, such as Burmese, become plain 0 to 9 because the server expects ASCII.
                    let digits = String(new.compactMap { $0.wholeNumberValue.flatMap { (0...9).contains($0) ? Character(String($0)) : nil } }.prefix(length))
                    if digits != new { code = digits }
                }

            LazyVGrid(columns: columns, spacing: Space.s) {
                ForEach(0..<length, id: \.self) { index in
                    box(at: index)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .contentShape(.rect)
        .onTapGesture { isFocused = true }
        .task { isFocused = true }
    }

    /// One row normally, two rows of three at accessibility text sizes.
    private var columns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 3 : length
        return Array(repeating: GridItem(.flexible(), spacing: Space.s), count: count)
    }

    private func box(at index: Int) -> some View {
        let chars = Array(code)
        let isActive = isFocused && index == min(chars.count, length - 1)
        return Text(index < chars.count ? String(chars[index]) : " ")
            .font(Typeface.title.monospacedDigit())
            .foregroundStyle(Token.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(Token.surface, in: .rect(cornerRadius: Radius.field))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.field)
                    .stroke(isActive ? Token.primary : Token.separator, lineWidth: isActive ? 2 : 1)
            }
    }
}
