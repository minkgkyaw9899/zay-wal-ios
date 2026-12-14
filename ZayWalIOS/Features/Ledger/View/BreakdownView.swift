import SwiftUI

/// Why "Over by" is what it is (BUSINESS_LOGIC 7.5): your cost, minus what you paid in.
struct BreakdownView: View {
    let mine: LedgerSummary.Mine
    let currency: Currency

    var body: some View {
        List {
            Section {
                LabeledContent("Your cost") { MoneyText(amount: mine.yourCost, currency: currency) }
                    .frame(minHeight: 44)
                LabeledContent("Paid in so far") { MoneyText(amount: mine.paidIn, currency: currency) }
                    .frame(minHeight: 44)
                Group {
                    if mine.overBy > 0 {
                        StatusLabel(kind: .over, amount: mine.overBy, currency: currency)
                    } else {
                        StatusLabel(kind: .within, amount: mine.credit, currency: currency)
                    }
                }
                .fontWeight(.semibold)
                .frame(minHeight: 44)
            } footer: {
                Text("Over by is your cost minus what you have paid in. If you paid in more than your cost, the rest stays in the fund as your credit.")
            }
            Section {
                Text("Your cost adds up each month's spending split by the days each person was present, since the last reset. Someone absent for a day does not pay for that day.")
                Text("Nothing is paid in the app. The collector takes cash and records it.")
            }
            .foregroundStyle(Token.textSecondary)
        }
        .navigationTitle("How it is worked out")
        .navigationBarTitleDisplayMode(.inline)
    }
}
