import SwiftUI

struct LanguageSelectView: View {
    @Environment(LanguageStore.self) private var store

    var body: some View {
        RadioList(
            options: AppLanguage.selectable,
            selection: Binding(get: { store.language }, set: { store.select($0) }),
            text: { Text(verbatim: $0.nativeName) })
        .navigationTitle("Language")
        .navigationBarTitleDisplayMode(.inline)
    }
}
