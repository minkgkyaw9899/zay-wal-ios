import Foundation

/// The one place money becomes text. Integer arithmetic only, no Double or Decimal.
nonisolated enum MoneyFormatter {
    /// "20,000 MMK", "-6,111 MMK", "12.50 USD". Digits and separators follow `locale`.
    static func string(_ amount: Int, currency: Currency, locale: Locale = .current) -> String {
        "\(plain(amount, currency: currency, locale: locale)) \(currency.rawValue)"
    }

    /// The number without the currency code.
    static func plain(_ amount: Int, currency: Currency, locale: Locale = .current) -> String {
        let digits = currency.minorDigits
        let scale = (0..<digits).reduce(1) { value, _ in value * 10 }
        let magnitude = amount.magnitude
        let whole = magnitude / UInt(scale)
        let fraction = Int(magnitude % UInt(scale))
        var text = whole.formatted(.number.grouping(.automatic).locale(locale))
        if digits > 0 {
            let separator = locale.decimalSeparator ?? "."
            let minor = fraction.formatted(.number.grouping(.never).locale(locale))
            let zero = 0.formatted(.number.locale(locale))
            text += separator + String(repeating: zero, count: max(0, digits - minor.count)) + minor
        }
        return amount < 0 ? "-" + text : text
    }
}

/// Turns what the user typed into an integer amount of the smallest unit.
nonisolated enum MoneyInput {
    /// The largest amount accepted (about 10^12 units), far below `Int.max`.
    static let maximumDigits = 12

    /// Returns nil for empty, malformed or too-large text. Accepts any script's digits
    /// (Latin, Burmese) and one "." or "," as the decimal mark for currencies that have one.
    static func parse(_ text: String, currency: Currency) -> Int? {
        var whole = 0
        var fraction = 0
        var fractionDigits = 0
        var sawMark = false
        var total = 0
        for character in text where !character.isWhitespace {
            // Only real decimal digits (Latin, Burmese...). "十" or "Ⅻ" must never count as one digit.
            if character.unicodeScalars.allSatisfy({ $0.properties.numericType == .decimal }), let digit = character.wholeNumberValue, digit <= 9 {
                total += 1
                guard total <= maximumDigits else { return nil }
                if sawMark {
                    guard fractionDigits < currency.minorDigits else { return nil }
                    fraction = fraction * 10 + digit
                    fractionDigits += 1
                } else {
                    whole = whole * 10 + digit
                }
            } else if (character == "." || character == ","), currency.minorDigits > 0, !sawMark {
                sawMark = true
            } else if character == "," || character == "'" {
                continue // grouping typed by the user
            } else {
                return nil
            }
        }
        guard total > 0 else { return nil }
        while fractionDigits < currency.minorDigits {
            fraction *= 10
            fractionDigits += 1
        }
        let scale = (0..<currency.minorDigits).reduce(1) { value, _ in value * 10 }
        return whole * scale + fraction
    }
}
