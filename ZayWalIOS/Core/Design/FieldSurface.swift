import SwiftUI

extension View {
    /// Rounded input surface with a hairline border that turns brand blue on focus.
    func fieldSurface(isFocused: Bool) -> some View {
        self
            .background(Token.surface, in: .rect(cornerRadius: Radius.field))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.field)
                    .stroke(isFocused ? Token.primary : Token.separator,
                            lineWidth: isFocused ? 2 : 1)
            }
            .animation(Motion.quick, value: isFocused)
    }
}
