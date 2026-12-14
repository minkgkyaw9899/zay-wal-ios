import Foundation

/// The server's view of the Space's running balance and the current month (BUSINESS_LOGIC 6.2, 7.5).
/// Never computed on the client.
nonisolated struct LedgerSummary: Codable, Hashable, Sendable {
    /// The calendar month on screen, in the Space timezone.
    struct Period: Codable, Hashable, Sendable {
        /// "2026-12"
        let month: String
        let startDate: String
        let endDate: String
        /// First day that accepts changes: the first of last month, or the last reset if later (6.4).
        /// A day is editable when it is on or after this date and not after today.
        let editableFrom: String
    }

    /// The running balance since the last reset (6.2).
    struct Status: Codable, Hashable, Sendable {
        let available: Int
        let spent: Int
        /// Outstanding Advances. Above 0 means red.
        let over: Int
        let left: Int

        var isOver: Bool { over > 0 }
    }

    /// This calendar month only.
    struct MonthTotals: Codable, Hashable, Sendable {
        let spent: Int
        let topUps: Int
    }

    struct Mine: Codable, Hashable, Sendable {
        let yourCost: Int
        let paidIn: Int
        let overBy: Int
        let credit: Int
    }

    /// An Owner reset (6.3): what was left or over at that moment.
    struct Reset: Codable, Hashable, Sendable {
        let date: String
        let left: Int
        let over: Int
        let note: String?
    }

    let period: Period
    let status: Status
    let month: MonthTotals
    let me: Mine
    let days: [DayTotal]
    let lastReset: Reset?
}

nonisolated struct DayTotal: Codable, Hashable, Identifiable, Sendable {
    let date: String
    let total: Int
    let count: Int

    var id: String { date }
}

nonisolated struct Member: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let displayName: String
    let role: SpaceRole
    let isCollector: Bool
    let isMe: Bool
    /// Cost since the last reset.
    let share: Int
    let paidIn: Int
    /// Paid in minus share. Negative means the member is over.
    let balance: Int
    /// This calendar month's share only.
    let monthShare: Int
}
