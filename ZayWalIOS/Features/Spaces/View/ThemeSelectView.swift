import SwiftUI

struct ThemeSelectView: View {
    @Binding var theme: AppTheme

    var body: some View {
        RadioList(options: AppTheme.allCases, selection: $theme, text: { Text($0.title) })
            .navigationTitle("Theme")
            .navigationBarTitleDisplayMode(.inline)
    }
}
