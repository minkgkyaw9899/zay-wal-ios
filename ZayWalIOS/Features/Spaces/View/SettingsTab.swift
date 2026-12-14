import SwiftUI

/// Space settings: info, members, invite, leave and delete (BUSINESS_LOGIC 10.5).
/// Buttons are hidden by role. The server enforces (R-ROLE-3).
struct SettingsTab: View {
    let space: SpaceSummary
    let ledger: LedgerViewModel
    let repository: any SpaceRepository
    let onInvite: () -> Void
    let onRemoved: () -> Void
    /// Called after the balance was reset, so the screen can go back to the Daily tab.
    let onReset: () -> Void

    @State private var admin: SpaceAdminViewModel
    @State private var isConfirmingLeave = false
    @Environment(\.locale) private var locale

    init(
        space: SpaceSummary, ledger: LedgerViewModel, repository: any SpaceRepository,
        onInvite: @escaping () -> Void, onRemoved: @escaping () -> Void, onReset: @escaping () -> Void
    ) {
        self.space = space
        self.ledger = ledger
        self.repository = repository
        self.onInvite = onInvite
        self.onRemoved = onRemoved
        self.onReset = onReset
        _admin = State(initialValue: SpaceAdminViewModel(space: space, repository: repository))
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
        .task { await ledger.refreshMembers() }
        .confirmationDialog(
            Text("Leave \(space.name)?"), isPresented: $isConfirmingLeave, titleVisibility: .visible
        ) {
            Button("Leave space", role: .destructive) {
                Task { if await admin.leave() { onRemoved() } }
            }
        } message: {
            Text("You will lose access to this space. You can join again with a new invite.")
        }
    }

    private var infoSection: some View {
        Section {
            LabeledContent("Name") { Text(verbatim: space.name) }.frame(minHeight: 44)
            LabeledContent("Members") { Text("\(space.memberCount)").monospacedDigit() }.frame(minHeight: 44)
            LabeledContent("Currency") { Text(verbatim: space.currency.rawValue) }.frame(minHeight: 44)
            LabeledContent("Timezone") { Text(verbatim: TimeZone(identifier: space.timezone)?.localizedName(for: .generic, locale: locale) ?? space.timezone) }.frame(minHeight: 44)
            LabeledContent("Your role") { Text(space.role.label) }.frame(minHeight: 44)
        } header: {
            Text("Space")
        }
    }

    private var membersSection: some View {
        Section {
            if let error = ledger.membersError {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
            }
            if ledger.members.isEmpty, ledger.membersError == nil {
                ProgressView().accessibilityLabel("Loading")
            }
            ForEach(ledger.members) { member in
                MemberIdentity(member: member)
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
            }
        } header: {
            Text("Members")
        }
    }

    @ViewBuilder private var leaveAndDeleteSection: some View {
        Section {
            if let error = admin.error {
                SpaceErrorBanner(error: error)
            }
            if space.role == .owner {
                Text("The owner cannot leave. Transfer ownership to another member first.")
                    .foregroundStyle(Token.textSecondary)
                NavigationLink {
                    DeleteSpaceView(space: space, repository: repository, onDeleted: onRemoved)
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
