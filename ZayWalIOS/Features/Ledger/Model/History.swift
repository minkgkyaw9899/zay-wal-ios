import Foundation

/// How History rows are grouped (BUSINESS_LOGIC 6.7). Weeks are Monday to Sunday.
nonisolated enum HistoryGroup: String, CaseIterable, Sendable, Hashable {
    case week, month, year
}

/// The date range History covers. Dates are "YYYY-MM-DD" in the Space timezone.
nonisolated struct HistoryRange: Hashable, Sendable {
    enum Preset: Hashable, Sendable {
        case thisMonth, lastMonth, last3Months, thisYear
        case custom(from: String, to: String)
    }

    var preset: Preset = .thisMonth
}

/// One row of History: a week, a month or a year, totals only (R-HIST-3).
nonisolated struct HistoryRow: Decodable, Identifiable, Hashable, Sendable {
    /// The Monday date, "2026-12" or "2026".
    let key: String
    let group: String
    let startDate: String
    let endDate: String
    let spent: Int
    let topUps: Int
    let expenseCount: Int

    var id: String { group + key }
    var isMonth: Bool { group == HistoryGroup.month.rawValue }
}

nonisolated struct HistoryTotal: Decodable, Hashable, Sendable {
    let spent: Int
    let topUps: Int
    let expenseCount: Int
}

nonisolated struct HistoryPage: Decodable, Sendable {
    let items: [HistoryRow]
    let nextCursor: String?
    let total: HistoryTotal
    let resets: [LedgerSummary.Reset]
}
