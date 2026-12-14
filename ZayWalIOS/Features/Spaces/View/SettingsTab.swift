import SwiftUI

/// Space settings: info, rename, members and roles, invite, requests, transfer, reset, leave and delete
/// (BUSINESS_LOGIC 10.5).
/// Buttons are hidden by role. The server enforces (R-ROLE-3).
struct SettingsTab: View {
    let space: SpaceSummary
    let ledger: LedgerViewModel
    let membership: MembershipViewModel
    let onInvite: () -> Void
    let onRemoved: () -> Void
    /// Called after the balance was reset, so the screen can go back to the Daily tab.
    let onReset: () -> Void

    @State private var isConfirmingLeave = false
    @Environment(\.locale) private var locale

    init(
        space: SpaceSummary, ledger: LedgerViewModel, membership: MembershipViewModel,
        onInvite: @escaping () -> Void, onRemoved: @escaping () -> Void, onReset: @escaping () -> Void
    ) {
        self.space = space
        self.ledger = ledger
        self.membership = membership
        self.onInvite = onInvite
        self.onRemoved = onRemoved
        self.onReset = onReset
    }

    var body: some View {
        Group {
            infoSection
            membersSection
            if space.role.canInvite {
                Section {
                    Button("Invite members", systemImage: "person.badge.plus", action: onInvite)
                        .frame(minHeight: 44)
                } footer: {
                    Text("Members you invite join as Editors.")
                }
            }
            Section {
                NavigationLink {
                    RequestsView(membership: membership)
                } label: {
                    LabeledContent("Requests") {
                        if !membership.waitingOnMe.isEmpty {
                            Text("\(membership.waitingOnMe.count) waiting")
                                .foregroundStyle(Token.primary)
                                .monospacedDigit()
                        }
                    }
                }
                .frame(minHeight: 44)
            } footer: {
                Text("Votes on removing a member, deleting the space or handing over ownership.")
            }
            if space.role == .owner {
                Section {
                    NavigationLink {
                        TransferOwnershipView(membership: membership)
                    } label: {
                        Label("Transfer ownership", systemImage: "person.2.badge.key")
                    }
                    .frame(minHeight: 44)
                }
            }
            if space.role == .owner, ledger.snapshot != nil {
                Section {
                    NavigationLink {
                        ResetBalanceView(space: space, ledger: ledger, onReset: onReset)
                    } label: {
                        Label("Reset balance", systemImage: "arrow.counterclockwise")
                    }
                    .frame(minHeight: 44)
                } footer: {
                    Text("Starts the balance again from zero, for example after everyone has settled up in cash.")
                }
            }
            leaveAndDeleteSection
        }
        .task { await membership.loadMembers() }
        .task { await membership.loadRequests() }
        .onChange(of: membership.isGone) { _, gone in if gone { onRemoved() } }
        .alert(Text("Leave \(space.name)?"), isPresented: $isConfirmingLeave) {
            Button("Cancel", role: .cancel) {}
            Button("Leave space", role: .destructive) {
                Task { if await membership.leave() { onRemoved() } }
            }
        } message: {
            Text("You will lose access to this space. You can join again with a new invite.")
        }
    }

    private var infoSection: some View {
        Section {
            if space.role == .owner {
                NavigationLink {
                    RenameSpaceView(membership: membership)
                } label: {
                    LabeledContent("Name") { Text(verbatim: space.name) }
                }
                .frame(minHeight: 44)
            } else {
                LabeledContent("Name") { Text(verbatim: space.name) }.frame(minHeight: 44)
            }
            LabeledContent("Members") { Text("\(membership.hasLoadedMembers ? membership.members.count : space.memberCount)").monospacedDigit() }
                .frame(minHeight: 44)
            LabeledContent("Currency") { Text(verbatim: space.currency.rawValue) }.frame(minHeight: 44)
            LabeledContent("Timezone") { Text(verbatim: TimeZone(identifier: space.timezone)?.localizedName(for: .generic, locale: locale) ?? space.timezone) }.frame(minHeight: 44)
            LabeledContent("Your role") { Text(space.role.label) }.frame(minHeight: 44)
        } header: {
            Text("Space")
        }
    }

    private var membersSection: some View {
        Section {
            if let error = membership.membersError {
                SpaceErrorBanner(error: error)
                Button("Try again") { Task { await membership.loadMembers() } }
                    .frame(minHeight: 44)
            }
            if !membership.hasLoadedMembers, membership.membersError == nil {
                ProgressView().accessibilityLabel("Loading")
            }
            ForEach(membership.members) { member in
                NavigationLink {
                    MemberDetailView(membership: membership, memberID: member.id)
                } label: {
                    MemberIdentity(member: member)
                        .frame(minHeight: 44)
                        .accessibilityElement(children: .combine)
                }
            }
        } header: {
            Text("Members")
        } footer: {
            Text("Tap a member to change their role or ask to remove them.")
        }
    }

    @ViewBuilder private var leaveAndDeleteSection: some View {
        Section {
            if let error = membership.error {
                SpaceErrorBanner(error: error)
            }
            if space.role == .owner {
                Text("The owner cannot leave. Transfer ownership to another member first.")
                    .foregroundStyle(Token.textSecondary)
                NavigationLink {
                    DeleteSpaceView(space: space, membership: membership, onDeleted: onRemoved)
                } label: {
                    Label("Delete space", systemImage: "trash").foregroundStyle(Token.over)
                }
                .frame(minHeight: 44)
            } else {
                Button("Leave space", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                    isConfirmingLeave = true
                }
                .frame(minHeight: 44)
            }
        }
    }
}
