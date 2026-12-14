import SwiftUI

/// Owner only (BUSINESS_LOGIC 10.5). No approval needed. All members see the new name.
struct RenameSpaceView: View {
    let membership: MembershipViewModel

    @State private var name: String
    @Environment(\.dismiss) private var dismiss

    private static let limit = 60

    init(membership: MembershipViewModel) {
        self.membership = membership
        _name = State(initialValue: membership.space.name)
    }

    private var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSave: Bool { !trimmed.isEmpty && trimmed != membership.space.name && !membership.isWorking }

    var body: some View {
        Form {
            if let error = membership.error { Section { SpaceErrorBanner(error: error) } }
            Section {
                TextField("Space name", text: $name)
                    .frame(minHeight: 44)
                    .onChange(of: name) { _, text in if text.count > Self.limit { name = String(text.prefix(Self.limit)) } }
            } footer: {
                Text("Everyone in the space sees the new name. Up to \(Self.limit) characters.")
            }
        }
        .navigationTitle("Rename space")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { membership.clearError() }
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { Task { if await membership.rename(to: trimmed) { dismiss() } } }
                    .disabled(!canSave)
            }
        }
    }
}
