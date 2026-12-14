import SwiftUI

/// Money collected this week, newest first. The Owner can record more.
struct TopUpsView: View {
    let ledger: LedgerViewModel
    @State private var editor: TopUpEditorViewModel?
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            if let error = ledger.topUpsError {
                if case .api(let auth) = error { ErrorBanner(error: auth) } else { StatusBanner(kind: .error, message: error.message) }
            }
            if ledger.topUps.isEmpty, ledger.topUpsError == nil {
                ContentUnavailableView {
                    Label("No top-ups yet", systemImage: "banknote")
                } description: {
                    if ledger.canRecordTopUp {
                        Text("Record the cash you receive from members so the fund can pay for groceries.")
                    } else {
                        Text("The Owner records the cash members hand over.")
                    }
                } actions: {
                    if ledger.canRecordTopUp {
                        Button("Record top-up") { editor = ledger.makeTopUpEditor() }
                            .buttonStyle(.glassProminent)
                            .controlSize(.large)
                    }
                }
            } else {
                ForEach(ledger.topUps) { topUp in
                    HStack(alignment: .firstTextBaseline, spacing: Space.m) {
                        VStack(alignment: .leading, spacing: Space.xs) {
                            Text(verbatim: topUp.member.displayName)
                            Text(ledger.calendar.label(for: topUp.date, locale: locale))
                                .font(.footnote)
                                .foregroundStyle(Token.textSecondary)
                        }
                        Spacer(minLength: Space.s)
                        MoneyText(amount: topUp.amount, currency: ledger.space.currency)
                    }
                    .frame(minHeight: 44)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .navigationTitle("Top-ups")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if ledger.canRecordTopUp, !ledger.topUps.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button("Record top-up", systemImage: "plus") { editor = ledger.makeTopUpEditor() }
                }
            }
        }
        .task { await ledger.loadTopUps() }
        .refreshable { await ledger.loadTopUps() }
        .sheet(item: $editor) { editor in
            TopUpEditorView(model: editor) { ledger.topUpRecorded($0) }
        }
    }
}
