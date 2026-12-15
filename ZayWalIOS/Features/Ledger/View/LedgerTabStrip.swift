import SwiftUI

enum LedgerTab: CaseIterable, Identifiable {
    case daily, topUp, history, activity, settings

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .daily: "Daily spend"
        case .topUp: "Top-up"
        case .history: "History"
        case .activity: "Activity"
        case .settings: "Settings"
        }
    }
}

/// The top tabs of a Space. A scrolling strip, so long Burmese labels and the largest text sizes
/// never clip. The selected tab is kept in view.
struct LedgerTabStrip: View {
    @Binding var selection: LedgerTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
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
                        .id(tab)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.s)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, tab in
                if reduceMotion {
                    proxy.scrollTo(tab, anchor: .center)
                } else {
                    withAnimation { proxy.scrollTo(tab, anchor: .center) }
                }
            }
        }
        .background(Token.background)
    }
}
