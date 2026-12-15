import SwiftUI

/// Everything waiting on the members' votes: removal, space deletion, ownership transfer (BUSINESS_LOGIC 9.2a).
/// The server counts the votes. This shows approvals against needed and sends my vote.
struct RequestsView: View {
    let membership: MembershipViewModel

    var body: some View {
        List {
            if let error = membership.requestsError ?? membership.error {
                SpaceErrorBanner(error: error)
                Button("Try again") { Task { await membership.loadRequests() } }
                    .frame(minHeight: 44)
            }
            if !membership.hasLoadedRequests, membership.requestsError == nil {
                ProgressView().accessibilityLabel("Loading")
            } else if membership.hasLoadedRequests, membership.open.isEmpty, membership.finished.isEmpty {
                Text("No requests. When someone asks to remove a member, delete the space or hand over ownership, it appears here.")
                    .foregroundStyle(Token.textSecondary)
            }
            if !membership.waitingOnMe.isEmpty {
                Section("Waiting for your vote") {
                    ForEach(membership.waitingOnMe) { RequestRow(request: $0, membership: membership) }
                }
            }
            let others = membership.open.filter { !($0.canVote && $0.myVote == .none) }
            if !others.isEmpty {
                Section("Open") {
                    ForEach(others) { RequestRow(request: $0, membership: membership) }
                }
            }
            if !membership.finished.isEmpty {
                Section("Finished") {
                    ForEach(membership.finished) { RequestRow(request: $0, membership: membership) }
                }
            }
        }
        .navigationTitle("Requests")
        .navigationBarTitleDisplayMode(.inline)
        .task { await membership.loadRequests() }
        .refreshable { await membership.loadRequests() }
    }
}

private struct RequestRow: View {
    let request: SpaceRequest
    let membership: MembershipViewModel
    @State private var isConfirmingApproval = false
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            title.font(.headline)
            expenseDetail
            Text("Asked by \(request.requestedBy.displayName)")
                .font(.footnote)
                .foregroundStyle(Token.textSecondary)
            if request.isOpen {
                Text("\(request.approvals) of \(request.needed) approved")
                    .font(.subheadline)
                    .monospacedDigit()
                if let expiry = request.expiryDate {
                    Text("Ends \(relative(expiry))")
                        .font(.footnote)
                        .foregroundStyle(Token.textSecondary)
                }
                voteState
                actions
            } else {
                outcome.font(.subheadline)
            }
        }
        .frame(minHeight: 44, alignment: .leading)
        .padding(.vertical, Space.xs)
        .alert(approvalTitle, isPresented: $isConfirmingApproval) {
            Button("Cancel", role: .cancel) {}
            Button("Approve") { Task { _ = await membership.vote(on: request, approve: true) } }
        } message: {
            if request.type == .deleteSpace {
                Text("If everyone approves, the space is deleted after 30 days.")
            } else if request.type == .expenseDelete {
                Text("If you approve, the expense is deleted. The Owner can restore it.")
            } else {
                Text("If enough members approve, this member loses access to the space.")
            }
        }
    }

    /// The expense an `expense_delete` request is about: amount, day and note.
    @ViewBuilder private var expenseDetail: some View {
        if request.type == .expenseDelete, let expense = request.targetExpense {
            let calendar = LedgerCalendar(timeZoneIdentifier: membership.space.timezone)
            let amount = MoneyFormatter.string(expense.amount, currency: membership.space.currency, locale: locale)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("\(amount) on \(calendar.label(for: expense.date, locale: locale))")
                    .monospacedDigit()
                if let note = expense.note {
                    Text(verbatim: note).font(.footnote).foregroundStyle(Token.textSecondary)
                }
            }
        }
    }

    private var approvalTitle: Text {
        if request.type == .deleteSpace { return Text("Approve deleting this space?") }
        if request.type == .expenseDelete {
            guard let expense = request.targetExpense else { return Text("Approve deleting this expense?") }
            let amount = MoneyFormatter.string(expense.amount, currency: membership.space.currency, locale: locale)
            return Text("Approve deleting \(amount)?")
        }
        if let name = request.target?.displayName { return Text("Approve removing \(name)?") }
        return Text("Approve removing this member?")
    }

    @ViewBuilder private var title: some View {
        switch (request.type, request.target?.displayName) {
        case (.removal, let name?): Text("Remove \(name)")
        case (.removal, nil): Text("Remove a member")
        case (.deleteSpace, _): Text("Delete this space")
        case (.ownershipTransfer, let name?): Text("Make \(name) the owner")
        case (.ownershipTransfer, nil): Text("Make a member the owner")
        case (.expenseDelete, _): Text("Delete an expense")
        }
    }

    @ViewBuilder private var voteState: some View {
        switch request.myVote {
        case .approve:
            Label("You approved", systemImage: "checkmark.circle.fill").foregroundStyle(Token.within).font(.footnote)
        case .reject:
            Label("You rejected", systemImage: "xmark.circle.fill").foregroundStyle(Token.over).font(.footnote)
        case .none:
            EmptyView()
        }
    }

    @ViewBuilder private var actions: some View {
        if request.canVote || request.canCancel {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Space.s) { buttons }
                VStack(alignment: .leading, spacing: Space.s) { buttons }
            }
        }
    }

    @ViewBuilder private var buttons: some View {
        if request.canVote {
            Button("Approve") {
                // Removing someone or deleting the space cannot be undone by the voter, so ask first.
                if request.type == .ownershipTransfer { Task { _ = await membership.vote(on: request, approve: true) } }
                else { isConfirmingApproval = true }
            }
            .buttonStyle(.bordered)
            .controlSize(.large)
            .tint(Token.primary)
            .disabled(request.myVote != .none || membership.isWorking)
            Button("Reject") { Task { _ = await membership.vote(on: request, approve: false) } }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .tint(Token.over)
                .disabled(request.myVote == .reject || membership.isWorking)
        }
        if request.canCancel {
            Button("Cancel request") { Task { _ = await membership.cancel(request) } }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled(membership.isWorking)
        }
    }

    private func relative(_ date: Date) -> String {
        var style = Date.RelativeFormatStyle(presentation: .named)
        style.locale = locale
        return date.formatted(style)
    }

    @ViewBuilder private var outcome: some View {
        switch request.status {
        case .approved: Label("Approved", systemImage: "checkmark.circle.fill").foregroundStyle(Token.within)
        case .rejected: Label("Rejected", systemImage: "xmark.circle.fill").foregroundStyle(Token.over)
        case .cancelled: Label("Cancelled", systemImage: "minus.circle.fill").foregroundStyle(Token.textSecondary)
        case .expired: Label("Expired", systemImage: "clock.badge.exclamationmark.fill").foregroundStyle(Token.textSecondary)
        case .open: EmptyView()
        }
    }
}
