import SwiftUI

/// One cycle from History: the status and each member's share, paid in and balance.
struct CycleDetailView: View {
    let ledger: LedgerViewModel
    let cycleID: String

    @State private var detail: CycleDetail?
    @State private var error: LedgerError?

    var body: some View {
        List {
            if let error {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
                Button("Try again") { Task { await load() } }
                    .frame(minHeight: 44)
            }
            if let detail {
                Section {
                    CostStatusCard(status: detail.status, cycle: detail.cycle, currency: ledger.space.currency, calendar: ledger.calendar)
                }
                Section {
                    ForEach(detail.members) { MemberRow(member: $0, currency: ledger.space.currency) }
                } header: {
                    Text("Cost for each person")
                }
            } else if error == nil {
                ProgressView().accessibilityLabel("Loading")
            }
        }
        .navigationTitle("Week details")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private func load() async {
        do {
            detail = try await ledger.cycleDetail(id: cycleID)
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }
}
