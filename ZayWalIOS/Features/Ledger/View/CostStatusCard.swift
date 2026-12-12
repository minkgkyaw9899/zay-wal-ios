import SwiftUI

/// The most important visual in the app (CONSTITUTION 3): spent against available, red or green,
/// always icon plus words. Content, so no glass.
struct CostStatusCard: View {
    let status: CycleSnapshot.Status
    let cycle: CycleSnapshot.Info
    let currency: Currency
    let calendar: LedgerCalendar
    @Environment(\.locale) private var locale

    var body: some View {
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
            let available = MoneyFormatter.string(status.available, currency: currency, locale: locale)
            Text("Spent \(spent) of \(available)")
                .monospacedDigit()
                .foregroundStyle(Token.textPrimary)
            let start = calendar.label(for: cycle.startDate, locale: locale)
            let end = calendar.label(for: cycle.endDate, locale: locale)
            Text("This week: \(start) to \(end)")
                .font(.footnote)
                .foregroundStyle(Token.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Space.s)
        .accessibilityElement(children: .combine)
    }
}
