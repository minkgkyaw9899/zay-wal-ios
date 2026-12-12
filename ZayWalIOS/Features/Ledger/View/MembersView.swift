import SwiftUI

/// Everyone's total for the week, from the server.
struct MembersView: View {
    let ledger: LedgerViewModel

    var body: some View {
        List {
            if let error = ledger.membersError {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
            }
            if ledger.members.isEmpty, ledger.membersError == nil {
                ContentUnavailableView("No members to show yet", systemImage: "person.2")
            }
            Section {
                ForEach(ledger.members) { member in
                    MemberRow(member: member, currency: ledger.space.currency)
                }
            } footer: {
                Text("Costs are split by the days each person was present. Nobody pays in the app. The collector records cash.")
            }
        }
        .navigationTitle("Members")
        .navigationBarTitleDisplayMode(.inline)
        .task { await ledger.refreshMembers() }
        .refreshable { await ledger.refreshMembers() }
    }
}

private struct MemberRow: View {
    let member: Member
    let currency: Currency

    var body: some View {
        VStack(alignment: .leading, spacing: Space.xs) {
            HStack(alignment: .firstTextBaseline) {
                if member.isMe {
                    Text("\(member.displayName) (you)")
                } else {
                    Text(member.displayName)
                }
                Spacer(minLength: Space.s)
                MoneyText(amount: member.share, currency: currency)
            }
            .font(.headline)
            HStack {
                Text(member.role.label)
                if member.isCollector { Text("Collector") }
            }
            .font(.footnote)
            .foregroundStyle(Token.textSecondary)
            if member.balance < 0 {
                StatusLabel(kind: .over, amount: -member.balance, currency: currency).font(.footnote)
            } else {
                StatusLabel(kind: .within, amount: member.balance, currency: currency).font(.footnote)
            }
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
