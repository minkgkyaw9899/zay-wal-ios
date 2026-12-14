import SwiftUI

/// Owner only (BUSINESS_LOGIC 10.2, 10.5). Shows every reason the server gives, and only lets the Owner
/// send a deletion request when the server says it is allowed. A confirmation names the Space.
/// Every other member must approve in Requests, so nothing is deleted here.
struct DeleteSpaceView: View {
    let space: SpaceSummary
    let membership: MembershipViewModel
    let onDeleted: () -> Void

    @State private var isConfirming = false
    @State private var isSent = false

    init(space: SpaceSummary, membership: MembershipViewModel, onDeleted: @escaping () -> Void) {
        self.space = space
        self.membership = membership
        self.onDeleted = onDeleted
    }

    /// Sent now, or an open deletion request already exists (so a second one would be refused).
    private var alreadySent: Bool { isSent || membership.open.contains { $0.type == .deleteSpace } }

    /// Only member: nobody else can vote, so the deletion needs no approval (BUSINESS_LOGIC 9.2a).
    private var isAlone: Bool { membership.hasLoadedMembers && membership.members.count == 1 }

    private var confirmTitle: Text {
        isAlone ? Text("Delete \(space.name)?") : Text("Send a request to delete \(space.name)?")
    }

    private var canDelete: Bool {
        (membership.check?.allowed ?? false) && !membership.isWorking && !alreadySent
    }

    var body: some View {
        Form {
            if let error = membership.error { Section { SpaceErrorBanner(error: error) } }
            Section {
                if let check = membership.check {
                    if check.allowed {
                        Label("Nothing stops you from deleting this space.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Token.within)
                    } else {
                        ForEach(Array((check.reasons.isEmpty ? [.other] : check.reasons).enumerated()), id: \.offset) { _, reason in
                            Label {
                                Text(reason.message).foregroundStyle(Token.textPrimary)
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Token.over)
                            }
                            .frame(minHeight: 44)
                        }
                    }
                } else if membership.error == nil {
                    ProgressView().accessibilityLabel("Loading")
                } else {
                    Button("Try again") { Task { await membership.loadCheck() } }
                        .frame(minHeight: 44)
                }
            } header: {
                Text("Before you delete")
            } footer: {
                if isAlone {
                    Text("You are the only member, so nobody needs to approve. The space leaves your list and is erased after 30 days.")
                } else {
                    Text("Every other member must approve within 7 days. If they all do, the space leaves everyone's list and is erased after 30 days.")
                }
            }
            if membership.check?.allowed == true {
                Section {
                    if alreadySent {
                        Label("Request sent. Members approve it in Requests.", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(Token.within)
                            .frame(minHeight: 44)
                    }
                    Button(role: .destructive) { isConfirming = true } label: {
                        if membership.isWorking {
                            ProgressView().accessibilityLabel("Sending")
                        } else if isAlone {
                            Text("Delete space")
                        } else {
                            Text("Send deletion request")
                        }
                    }
                    .disabled(!canDelete)
                    .frame(minHeight: 44)
                }
            }
        }
        .alert(confirmTitle, isPresented: $isConfirming) {
            Button("Cancel", role: .cancel) {}
            Button(isAlone ? "Delete space" : "Send deletion request", role: .destructive) {
                Task {
                    if await membership.requestDelete(confirmName: space.name) {
                        if membership.isGone { onDeleted() } else { isSent = true }
                    }
                }
            }
        } message: {
            if isAlone {
                Text("You are the only member, so nobody needs to approve. The space leaves your list and is erased after 30 days.")
            } else {
                Text("Every other member must approve within 7 days. If they all do, the space leaves everyone's list and is erased after 30 days.")
            }
        }
        .navigationTitle("Delete space")
        .navigationBarTitleDisplayMode(.inline)
        .task { await membership.loadCheck() }
        .task { if !membership.hasLoadedMembers { await membership.loadMembers() } }
        .onAppear { membership.clearError() }
        .onChange(of: membership.error) { _, failure in
            // The server found something new that blocks it. Show the fresh reasons.
            if failure == .deleteBlocked { Task { await membership.loadCheck() } }
        }
    }
}

extension DeleteBlockReason {
    /// Plain words, no jargon.
    var message: LocalizedStringResource {
        switch self {
        case .openDues: "Someone still owes money to the fund."
        case .outstandingAdvances: "The fund still owes someone money they paid from their own pocket."
        case .fundNotZero: "The fund still holds money. Hand it back to members first."
        case .recentActivity: "Someone added or changed something in the last 15 days."
        case .other: "Something else stops this space from being deleted. Try again later."
        }
    }
}
