import SwiftUI

/// Minimal for now: the space, my role, and Invite. Expenses come in a later phase.
struct SpaceDetailView: View {
    let space: SpaceSummary
    let repository: any SpaceRepository
    @State private var isInviting = false

    var body: some View {
        List {
            Section {
                LabeledContent("Role") { Text(space.role.label) }
                LabeledContent("Members") { Text("\(space.memberCount)").monospacedDigit() }
                LabeledContent("Currency") { Text(verbatim: space.currency.rawValue) }
            }
            if space.role.canInvite {
                Section {
                    Button("Invite members", systemImage: "person.badge.plus") { isInviting = true }
                        .frame(minHeight: 44)
                } footer: {
                    Text("Members you invite join as Editors.")
                }
            }
        }
        .navigationTitle(space.name)
        .navigationBarTitleDisplayMode(.large)
        .sheet(isPresented: $isInviting) {
            InviteView(space: space, repository: repository)
        }
    }
}
