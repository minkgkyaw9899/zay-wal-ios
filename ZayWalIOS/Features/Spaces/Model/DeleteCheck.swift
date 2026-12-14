import Foundation

/// Why a Space cannot be deleted yet (BUSINESS_LOGIC 10.2). The server decides, the client only shows them.
nonisolated enum DeleteBlockReason: Hashable, Sendable, Decodable {
    case openDues
    case outstandingAdvances
    case fundNotZero
    case recentActivity
    /// A reason this app version does not know. Shown with a generic sentence.
    case other

    init(from decoder: Decoder) throws {
        let code = try decoder.singleValueContainer().decode(String.self)
        switch code {
        case "open_dues": self = .openDues
        case "outstanding_advances": self = .outstandingAdvances
        case "fund_not_zero": self = .fundNotZero
        case "recent_activity": self = .recentActivity
        default: self = .other
        }
    }
}

nonisolated struct DeleteCheck: Decodable, Sendable, Equatable {
    let allowed: Bool
    let reasons: [DeleteBlockReason]
}
