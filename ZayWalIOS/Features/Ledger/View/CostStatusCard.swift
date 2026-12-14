import SwiftUI

/// The most important visual in the app (CONSTITUTION 3): spent against collected, red or green,
/// always icon plus words. Content, so no glass. The balance is the running one since the last reset
/// (BUSINESS_LOGIC 6.2). The month line is this calendar month only.
struct CostStatusCard: View {
    let summary: LedgerSummary
    let currency: Currency
    let calendar: LedgerCalendar
    @Environment(\.locale) private var locale

    var body: some View {
        let status = summary.status
        VStack(alignment: .leading, spacing: Space.s) {
            Group {
                if status.isOver {
                    StatusLabel(kind: .over, amount: status.over, currency: currency)
                } else {
                    StatusLabel(kind: .within, amount: status.left, currency: currency)
                }
            }
            .font(.title2.weight(.bold))
            let spent = MoneyFormatter.string(status.spent, currency: currency, locale: locale)
            let collected = MoneyFormatter.string(status.available, currency: currency, locale: locale)
            Text("Spent \(spent) of \(collected) collected")
                .monospacedDigit()
                .foregroundStyle(Token.textPrimary)
            let monthSpent = MoneyFormatter.string(summary.month.spent, currency: currency, locale: locale)
            let monthTopUps = MoneyFormatter.string(summary.month.topUps, currency: currency, locale: locale)
            Text("\(calendar.monthLabel(for: summary.period.month, locale: locale)): spent \(monthSpent), topped up \(monthTopUps)")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(Token.textSecondary)
            if let reset = summary.lastReset {
                Text("Balance restarted on \(calendar.label(for: reset.date, locale: locale))")
                    .font(.footnote)
                    .foregroundStyle(Token.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s)
        .accessibilityElement(children: .combine)
    }
}
