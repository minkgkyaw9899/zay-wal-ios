import SwiftUI

/// Money as text. Digits stay aligned (`monospacedDigit`) and follow the app language.
struct MoneyText: View {
    let amount: Int
    let currency: Currency
    @Environment(\.locale) private var locale

    var body: some View {
        Text(MoneyFormatter.string(amount, currency: currency, locale: locale))
            .monospacedDigit()
    }
}
