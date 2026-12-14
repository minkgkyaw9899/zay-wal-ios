import SwiftUI

enum LedgerTab: CaseIterable, Identifiable {
    case daily, topUp, history, settings

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .daily: "Daily spend"
        case .topUp: "Top-up"
        case .history: "History"
        case .settings: "Settings"
        }
    }
}

/// The top tabs of a Space. A scrolling strip, so long Burmese labels and the largest text sizes
/// never clip.
struct LedgerTabStrip: View {
    @Binding var selection: LedgerTab

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.s) {
                ForEach(LedgerTab.allCases) { tab in
                    let isSelected = tab == selection
                    Button { selection = tab } label: {
                        Text(tab.title)
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, Space.l)
                            .frame(minHeight: 44)
                            .foregroundStyle(isSelected ? Token.onPrimary : Token.textPrimary)
                            .background(isSelected ? Token.primary : Token.surface, in: .capsule)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.s)
        }
        .scrollIndicators(.hidden)
        .background(Token.background)
    }
}
