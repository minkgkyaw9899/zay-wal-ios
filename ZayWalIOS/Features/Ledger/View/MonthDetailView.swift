import SwiftUI

/// One calendar month from History: each person's share of that month (BUSINESS_LOGIC R-HIST-3).
struct MonthDetailView: View {
    let ledger: LedgerViewModel
    let row: HistoryRow

    @State private var members: [Member] = []
    @State private var error: LedgerError?
    @State private var hasLoaded = false
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            if coversWholeMonth {
              Section {
                LabeledContent("Spent") { MoneyText(amount: row.spent, currency: ledger.space.currency) }
                    .frame(minHeight: 44)
                LabeledContent("Topped up") { MoneyText(amount: row.topUps, currency: ledger.space.currency) }
                    .frame(minHeight: 44)
              }
            }
            Section {
                if let error {
                    if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                    Button("Try again") { Task { await load() } }
                        .frame(minHeight: 44)
                } else if !hasLoaded {
                    ProgressView().accessibilityLabel("Loading")
                }
                if hasLoaded, members.isEmpty, error == nil {
                    Text("No members to show for this month. Pull back and try again.")
                        .foregroundStyle(Token.textSecondary)
                }
                ForEach(members) { member in
                    TrailingValueRow {
                        MemberIdentity(member: member)
                    } trailing: {
                        MoneyText(amount: member.monthShare, currency: ledger.space.currency).font(.headline)
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Cost for each person")
            } footer: {
                Text("Each person's share of the whole month, split by the days they were present.")
            }
        }
        .navigationTitle(Text(ledger.calendar.monthLabel(for: row.key, locale: locale)))
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    /// A range that clips the month has smaller totals than the whole-month shares below, so hide them.
    private var coversWholeMonth: Bool {
        row.startDate == ledger.calendar.firstOfMonth(row.key + "-01") && row.endDate == ledger.calendar.lastOfMonth(row.key + "-01")
    }

    private func load() async {
        do {
            members = try await ledger.members(month: row.key)
            error = nil
            hasLoaded = true
        } catch {
            guard !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }
}
