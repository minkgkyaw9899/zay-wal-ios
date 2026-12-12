import Foundation

/// Currencies a Space can use for now (the user limited it to these two).
nonisolated enum Currency: String, Codable, CaseIterable, Sendable {
    case mmk = "MMK"
    case usd = "USD"

    /// Digits after the decimal point. Amounts are whole integers of the smallest unit
    /// (MMK kyat, USD cents), never floating point.
    var minorDigits: Int {
        switch self {
        case .mmk: 0
        case .usd: 2
        }
    }
}
