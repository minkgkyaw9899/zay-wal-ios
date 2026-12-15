import SwiftUI

/// "Over by 20,000" in red or "20,000 left" in green (BUSINESS_LOGIC 7.5).
/// Colour is never the only signal: always an icon plus words. Exactly equal is green with 0 left.
struct StatusLabel: View {
    enum Kind { case over, within }

    let kind: Kind
    let amount: Int
    let currency: Currency
    @Environment(\.locale) private var locale

    var body: some View {
        let money = MoneyFormatter.string(amount, currency: currency, locale: locale)
        switch kind {
        case .over:
            Label {
                Text("Over by \(money)")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
            }
            .foregroundStyle(Token.over)
            .monospacedDigit()
        case .within:
            Label {
                Text("\(money) left")
            } icon: {
                Image(systemName: "checkmark.circle.fill")
            }
            .foregroundStyle(Token.within)
            .monospacedDigit()
        }
    }
}
