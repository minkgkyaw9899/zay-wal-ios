import SwiftUI

struct ExpenseRow: View {
    let expense: Expense
    let currency: Currency

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                if let note = expense.note {
                    Text(note)
                } else {
                    Text("Expense")
                }
                Group {
                    if expense.fundingSource == .personal {
                        Text("\(expense.payer.displayName), own pocket")
                    } else {
                        Text(expense.payer.displayName)
                    }
                }
                .font(.footnote)
                .foregroundStyle(Token.textSecondary)
            }
            Spacer(minLength: Space.s)
            MoneyText(amount: expense.amount, currency: currency)
        }
        .frame(minHeight: 44)
        .accessibilityElement(children: .combine)
    }
}
