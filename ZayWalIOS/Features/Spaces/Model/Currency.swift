import Foundation

/// Currencies a Space can use for now (the user limited it to these two).
nonisolated enum Currency: String, Codable, CaseIterable, Sendable {
    case mmk = "MMK"
    case usd = "USD"
}
