import SwiftUI

/// One choice per row with a radio button on the right. Picking a row selects it.
struct RadioList<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let text: (Option) -> Text

    var body: some View {
        List {
            Section {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                    } label: {
                        HStack {
                            text(option)
                                .foregroundStyle(Token.textPrimary)
                            Spacer()
                            Image(systemName: option == selection ? "circle.inset.filled" : "circle")
                                .font(.title3)
                                .foregroundStyle(option == selection ? Token.primary : Token.textSecondary)
                                .accessibilityHidden(true)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(option == selection ? .isSelected : [])
                }
            }
        }
    }
}
