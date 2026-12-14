import SwiftUI

/// Owner only (BUSINESS_LOGIC 10.3). Sends a request that the chosen member must accept. Until then nothing changes.
struct TransferOwnershipView: View {
    let membership: MembershipViewModel

    @State private var chosen: SpaceMember?
    @State private var isSent = false

    private var alreadySent: Bool { isSent || membership.open.contains { $0.type == .ownershipTransfer } }

    private var candidates: [SpaceMember] { membership.members.filter { !$0.isMe } }

    var body: some View {
        Form {
            if let error = membership.error { Section { SpaceErrorBanner(error: error) } }
            if alreadySent {
                Section {
                    Label("Request sent. The new owner accepts it in Requests.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Token.within)
                        .frame(minHeight: 44)
                }
            } else {
                Section {
                    if candidates.isEmpty {
                        Text("There is nobody else in this space yet. Invite someone first.")
                            .foregroundStyle(Token.textSecondary)
                    }
                    ForEach(candidates) { member in
                        Button { chosen = member } label: {
                            MemberIdentity(member: member).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .foregroundStyle(Token.textPrimary)
                        .frame(minHeight: 44)
                    }
                } header: {
                    Text("Choose the new owner")
                } footer: {
                    Text("You become an Editor once they accept. You stay a collector if you are one.")
                }
            }
        }
        .navigationTitle("Transfer ownership")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { membership.clearError() }
        .alert(
            Text("Transfer ownership to \(chosen?.displayName ?? "")?"),
            isPresented: Binding(get: { chosen != nil }, set: { if !$0 { chosen = nil } })
        ) {
            Button("Cancel", role: .cancel) {}
            Button("Send request") {
                guard let member = chosen else { return }
                Task { if await membership.requestTransfer(to: member) { isSent = true } }
            }
        } message: {
            Text("They must accept. After that they control the space and you become an Editor.")
        }
    }
}
