import SwiftUI

/// Top-up tab: the fund, my own breakdown, and every person's cost and paid-in position.
struct PeopleTab: View {
    let ledger: LedgerViewModel
    let snapshot: LedgerSummary
    let onRecordTopUp: () -> Void

    var body: some View {
        let currency = ledger.space.currency
        Group {
            Section {
                LabeledContent("Collected so far") { MoneyText(amount: snapshot.status.available, currency: currency) }
                    .frame(minHeight: 44)
                NavigationLink("Top-ups") { TopUpsView(ledger: ledger) }
                    .frame(minHeight: 44)
                if ledger.isCollector {
                    Button("Record top-up", systemImage: "banknote", action: onRecordTopUp)
                        .frame(minHeight: 44)
                }
            } header: {
                Text("Fund")
            } footer: {
                if !ledger.isCollector, ledger.me != nil {
                    Text("Only a collector records the cash members hand over.")
                }
            }

            Section {
                LabeledContent("Your cost") { MoneyText(amount: snapshot.me.yourCost, currency: currency) }
                    .frame(minHeight: 44)
                LabeledContent("Paid in so far") { MoneyText(amount: snapshot.me.paidIn, currency: currency) }
                    .frame(minHeight: 44)
                Group {
                    if snapshot.me.overBy > 0 {
                        StatusLabel(kind: .over, amount: snapshot.me.overBy, currency: currency)
                    } else {
                        StatusLabel(kind: .within, amount: snapshot.me.credit, currency: currency)
                    }
                }
                .fontWeight(.semibold)
                .frame(minHeight: 44)
                NavigationLink("How is this worked out?") { BreakdownView(mine: snapshot.me, currency: currency) }
                    .frame(minHeight: 44)
            } header: {
                Text("You")
            }

            Section {
                if let error = ledger.membersError {
                    if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                }
                if ledger.members.isEmpty, ledger.membersError == nil {
                    ProgressView().accessibilityLabel("Loading")
                }
                ForEach(ledger.members) { member in MemberRow(member: member, currency: currency) }
            } header: {
                Text("Cost for each person this month")
            } footer: {
                Text("Each month's cost is split by the days each person was present. The line under each name is their balance since the last reset. Nobody pays in the app. The collector records cash.")
            }
        }
        .task { await ledger.refreshMembers() }
    }
}
