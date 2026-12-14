import Foundation

/// Failures of ledger calls. Transport problems are wrapped as `.api`.
nonisolated enum LedgerError: Error, Equatable, Sendable {
    case forbidden
    case notFound
    case validation
    /// Someone else changed it first. The client loads the latest and asks.
    case versionConflict
    /// Dated before last month or before the last reset (6.4).
    case periodLocked
    case collectorRequired
    case dateInFuture
    /// The id was already used for a different expense (409 conflict). Check the day, then save again.
    case idClash
    case api(AuthError)

    init(_ error: AuthError) {
        switch error {
        case .validationFailed: self = .validation
        case .conflict: self = .idClash
        case .rejected(let code):
            switch code {
            case "forbidden": self = .forbidden
            case "not_found": self = .notFound
            case "version_conflict": self = .versionConflict
            case "period_locked": self = .periodLocked
            case "collector_required": self = .collectorRequired
            case "date_in_future": self = .dateInFuture
            default: self = .api(.server)
            }
        default: self = .api(error)
        }
    }

    static func from(_ error: Error) -> LedgerError {
        if let ledger = error as? LedgerError { return ledger }
        if let auth = error as? AuthError { return LedgerError(auth) }
        return .api(.server)
    }
}
