import Foundation

/// What the Daily spend tab shows (BUSINESS_LOGIC 6.6). A filter only changes what is displayed,
/// never balances, shares, the Fund or Advances.
nonisolated struct DayFilter: Hashable, Sendable {
    enum Period: Hashable, Sendable {
        case cycle
        case last7Days
        /// "YYYY-MM-DD" bounds in the Space timezone.
        case range(from: String, to: String)
    }

    var period: Period = .cycle
    /// nil means everyone.
    var payerID: String?

    var isActive: Bool { period != .cycle || payerID != nil }
}

nonisolated struct DayList: Decodable, Sendable, Equatable {
    /// One item per day, newest first, zeros included.
    let items: [DayTotal]
    let total: Int
}
