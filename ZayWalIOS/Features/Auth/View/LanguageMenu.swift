import SwiftUI

/// Dropdown to switch the app language. Lives on the first auth screen only.
struct LanguageMenu: View {
    @Environment(LanguageStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Menu {
            ForEach(AppLanguage.selectable, id: \.self) { language in
                Button {
                    store.select(language)
                } label: {
                    if language == store.language {
                        Label { Text(verbatim: language.nativeName) } icon: { Image(systemName: "checkmark") }
                    } else {
                        Text(verbatim: language.nativeName)
                    }
                }
            }
        } label: {
            Label { Text(verbatim: store.language.nativeName) } icon: { Image(systemName: "globe") }
                .labelStyle(LanguageLabelStyle(iconOnly: typeSize.isAccessibilitySize))
                .frame(minHeight: 44)
        }
        .buttonStyle(.glass)
        .accessibilityLabel(Text("Language"))
        .accessibilityValue(Text(verbatim: store.language.nativeName))
    }
}

private struct LanguageLabelStyle: LabelStyle {
    let iconOnly: Bool

    func makeBody(configuration: Configuration) -> some View {
        if iconOnly {
            configuration.icon
        } else {
            HStack(spacing: Space.s) {
                configuration.icon
                configuration.title
            }
        }
    }
}
