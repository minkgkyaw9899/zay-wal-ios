import SwiftUI

/// One member: change their role (Owner), lower my own role, or ask to remove them (BUSINESS_LOGIC 3.3, 9.2, R-ROLE-5).
/// Removal is only a request here. The other members vote in Requests.
struct MemberDetailView: View {
    let membership: MembershipViewModel
    let memberID: String

    @State private var isConfirmingRemoval = false
    @State private var isConfirmingLowering = false
    @State private var isRequested = false
    @Environment(\.dismiss) private var dismiss

    private var member: SpaceMember? { membership.member(memberID) }

    var body: some View {
        Form {
            if let error = membership.error { Section { SpaceErrorBanner(error: error) } }
            if let member {
                Section { MemberIdentity(member: member, nameFont: .headline).frame(minHeight: 44) }
                roleSection(member)
                removalSection(member)
            } else {
                Section { Text("This member is no longer in the space. Go back to the member list.").foregroundStyle(Token.textSecondary) }
            }
        }
        .navigationTitle(Text(verbatim: member?.displayName ?? ""))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { membership.clearError() }
    }

    @ViewBuilder private func roleSection(_ member: SpaceMember) -> some View {
        Section {
            if member.role == .owner {
                Group {
                    if member.isMe {
                        Text("The owner's role cannot be lowered. To hand over the space, transfer ownership first.")
                    } else {
                        Text("This member is the owner. Ownership only moves by a transfer the new owner accepts.")
                    }
                }
                .foregroundStyle(Token.textSecondary)
            } else if membership.space.role == .owner, !member.isMe {
                Picker("Role", selection: Binding(
                    get: { member.role },
                    set: { role in Task { _ = await membership.setRole(of: member, to: role) } }
                )) {
                    Text("Editor").tag(SpaceRole.editor)
                    Text("Viewer").tag(SpaceRole.viewer)
                }
                .frame(minHeight: 44)
                .disabled(membership.isWorking)
            } else if member.isMe, member.role == .editor {
                Button("Lower my role to Viewer", systemImage: "arrow.down.circle") { isConfirmingLowering = true }
                    .frame(minHeight: 44)
                    .disabled(membership.isWorking)
            } else {
                LabeledContent("Role") { Text(member.role.label) }.frame(minHeight: 44)
            }
        } header: {
            Text("Role")
        } footer: {
            if membership.space.role == .owner, !member.isMe, member.role != .owner {
                Text("An Editor adds and edits expenses. A Viewer only reads. The change takes effect now, no approval needed.")
            } else if member.isMe, member.role == .editor {
                Text("You can lower your own role at any time. Only the owner can give it back.")
            }
        }
        .alert("Lower your role to Viewer?", isPresented: $isConfirmingLowering) {
            Button("Cancel", role: .cancel) {}
            Button("Lower my role", role: .destructive) { Task { _ = await membership.setRole(of: member, to: .viewer) } }
        } message: {
            Text("You will no longer be able to add or edit expenses. Only the owner can give your role back.")
        }
    }

    @ViewBuilder private func removalSection(_ member: SpaceMember) -> some View {
        if !member.isMe, membership.canStartRemoval {
            Section {
                if isRequested {
                    Label("Request sent. Other members vote in Requests.", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(Token.within)
                        .frame(minHeight: 44)
                } else {
                    Button(role: .destructive) { isConfirmingRemoval = true } label: {
                        Label("Ask to remove \(member.displayName)", systemImage: "person.badge.minus")
                    }
                    .frame(minHeight: 44)
                    .disabled(membership.isWorking)
                }
            } footer: {
                Text("Nobody is removed right away. More than half of the other members must approve in Requests.")
            }
            .alert(Text("Send a request to remove \(member.displayName)?"), isPresented: $isConfirmingRemoval) {
                Button("Cancel", role: .cancel) {}
                Button("Send request", role: .destructive) {
                    Task { if await membership.requestRemoval(of: member) { isRequested = true } }
                }
            } message: {
                Text("The other members get a request to vote on. If it passes, \(member.displayName) loses access to the space.")
            }
        }
    }
}
