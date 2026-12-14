import Foundation

extension LedgerError {
    /// Says what happened and what to do.
    var message: LocalizedStringResource {
        switch self {
        case .forbidden:
            "You do not have permission to do that. Only a collector records top-ups, and only editors and the owner change expenses or attendance."
        case .notFound:
            "We could not find that. Go back and pull down to refresh."
        case .validation:
            "Some details are not valid. Check the amount and date, then try again."
        case .versionConflict:
            "Someone else changed this expense while you were editing."
        case .periodLocked:
            "That date is too old to change. You can edit this month and last month, and nothing before the last reset."
        case .collectorRequired:
            "Money from the fund must be paid by a collector. Choose a collector as the payer."
        case .dateInFuture:
            "That date is in the future. Pick today or an earlier day."
        case .idClash:
            "This may already be saved. Close this screen, check the list, then add it again if it is missing."
        case .api(let error):
            error.message
        }
    }
}
