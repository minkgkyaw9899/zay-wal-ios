import Foundation

nonisolated enum HistoryPeriod: String, CaseIterable, Sendable, Hashable {
    case cycle, month, year
}

/// One row of History (BUSINESS_LOGIC 6.7). Month and year rows are totals only (R-HIST-3).
nonisolated struct HistoryRow: Decodable, Identifiable, Hashable, Sendable {
    /// A cycle id, "2026-12" or "2026".
    let key: String
    let period: String
    let startDate: String
    let endDate: String
    let spent: Int
    let topUps: Int
    let expenseCount: Int
    /// Only on cycle rows.
    let state: String?
    let over: Int?
    let left: Int?

    var id: String { period + key }
    var isOpen: Bool { state == "open" }
    var isCycle: Bool { period == HistoryPeriod.cycle.rawValue }
}

nonisolated struct HistoryPage: Decodable, Sendable {
    let items: [HistoryRow]
    let nextCursor: String?
}

/// One cycle with each member's share, paid in and balance, from the cycle's snapshot.
nonisolated struct CycleDetail: Decodable, Sendable {
    let cycle: CycleSnapshot.Info
    let status: CycleSnapshot.Status
    let members: [Member]
}
