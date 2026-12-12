import SwiftUI

/// Placeholder rows shown while the space list is first loading.
struct SpaceListSkeleton: View {
    private static let rows = (0..<4).map {
        SpaceSummary(id: "placeholder-\($0)", name: "Placeholder house", currency: .mmk, timezone: "Asia/Yangon", role: .editor, memberCount: 3)
    }

    var body: some View {
        List(Self.rows) { space in
            SpaceRow(space: space)
        }
        .skeleton()
        .scrollDisabled(true)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
