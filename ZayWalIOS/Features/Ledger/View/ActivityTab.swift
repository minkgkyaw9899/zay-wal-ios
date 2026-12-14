import SwiftUI

/// A timeline of who did what kind of action and when, newest first. Every member can read it,
/// including a Reader. It never shows an expense title, amount or note.
struct ActivityTab: View {
    let ledger: LedgerViewModel
    let onOpenDaily: () -> Void

    @State private var model: ActivityViewModel

    init(ledger: LedgerViewModel, onOpenDaily: @escaping () -> Void) {
        self.ledger = ledger
        self.onOpenDaily = onOpenDaily
        _model = State(initialValue: ledger.makeActivity())
    }

    var body: some View {
        Section {
            if let error = model.error {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                Button("Try again") { Task { await model.load() } }
                    .frame(minHeight: 44)
            }
            if !model.hasLoaded, model.error == nil {
                ProgressView().accessibilityLabel("Loading")
            } else if model.hasLoaded, model.items.isEmpty, model.error == nil {
                VStack(alignment: .leading, spacing: Space.m) {
                    Text("Nothing has happened in this Space yet. Adding expenses, top-ups and changes to members will show up here.")
                        .foregroundStyle(Token.textSecondary)
                    Button("Open daily spend", action: onOpenDaily)
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                }
            }
            ForEach(model.items) { item in
                ActivityRow(item: item, calendar: ledger.calendar, isLast: item.id == model.items.last?.id && !model.canLoadMore)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: Space.l, bottom: 0, trailing: Space.l))
            }
            if model.canLoadMore {
                Button("Show more") { Task { await model.loadMore() } }
                    .disabled(model.isLoading)
                    .frame(minHeight: 44)
            }
        } footer: {
            Text("Shows who did what and when, for the last 12 months. Amounts and notes are not shown here.")
        }
        .task(id: ledger.refreshCount) { await model.load() }
    }
}

/// One step of the timeline: a dot and a line on the left, what happened and who did it in the middle,
/// the time on the trailing side. The time drops below at large text sizes and in Burmese.
private struct ActivityRow: View {
    let item: ActivityItem
    let calendar: LedgerCalendar
    let isLast: Bool
    @Environment(\.locale) private var locale
    @ScaledMetric private var dot: CGFloat = 10
    @ScaledMetric private var line: CGFloat = 2

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            VStack(spacing: 0) {
                Circle()
                    .fill(Token.primary)
                    .frame(width: dot, height: dot)
                    .padding(.top, Space.s)
                Rectangle()
                    .fill(Token.separator)
                    .frame(width: line)
                    .frame(maxHeight: .infinity)
                    .opacity(isLast ? 0 : 1)
            }
            .accessibilityHidden(true)
            TrailingValueRow {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(item.action.title)
                    Text("By \(item.actor.displayName)")
                        .font(.footnote)
                        .foregroundStyle(Token.textSecondary)
                }
            } trailing: {
                if let when = item.at {
                    Text(calendar.timeLabel(for: when, locale: locale))
                        .font(.footnote)
                        .foregroundStyle(Token.textSecondary)
                }
            }
            .padding(.vertical, Space.s)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}

extension ActivityAction {
    /// What happened, with no name in it. Who did it is shown on its own line.
    var title: LocalizedStringResource {
        switch self {
        case .expenseCreate: "Expense added"
        case .expenseUpdate: "Expense changed"
        case .expenseDelete: "Expense deleted"
        case .expenseRestore: "Expense restored"
        case .topUpCreate: "Top-up recorded"
        case .attendanceSet: "Attendance changed"
        case .balanceReset: "Balance reset"
        case .spaceCreate: "Space created"
        case .spaceRename: "Space renamed"
        case .spaceTransferOwnership: "Ownership transferred"
        case .memberJoin: "Member joined"
        case .memberLeave: "Member left"
        case .memberRemove: "Member removed"
        case .memberRoleChange: "Role changed"
        case .requestCreate: "Approval requested"
        case .requestApprove: "Request approved"
        case .requestReject: "Request rejected"
        case .requestCancel: "Request cancelled"
        case .unknown: "Something was done"
        }
    }
}
