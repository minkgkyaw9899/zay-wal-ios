import Foundation

/// What the Daily spend tab shows (BUSINESS_LOGIC 6.6). A filter only changes what is displayed,
/// never balances, shares, the Fund or Advances.
nonisolated struct DayFilter: Hashable, Sendable {
    enum Period: Hashable, Sendable {
        case thisMonth
        case lastMonth
        case last7Days
        /// "YYYY-MM-DD" bounds in the Space timezone. May reach older, read-only months.
        case range(from: String, to: String)
    }

    var period: Period = .thisMonth
    /// nil means everyone.
    var payerID: String?

    var isActive: Bool { period != .thisMonth || payerID != nil }
}

nonisolated struct DayList: Decodable, Sendable, Equatable {
    /// One item per day, newest first, zeros included.
    let items: [DayTotal]
    let total: Int
}
