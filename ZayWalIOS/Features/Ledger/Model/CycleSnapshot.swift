import Foundation

/// The server's view of the open cycle (BUSINESS_LOGIC 6, 7.5). Never computed on the client.
nonisolated struct CycleSnapshot: Codable, Hashable, Sendable {
    struct Info: Codable, Hashable, Sendable {
        let id: String
        let startDate: String
        let endDate: String
        let state: String
    }

    struct Status: Codable, Hashable, Sendable {
        let available: Int
        let spent: Int
        /// Outstanding Advances. Above 0 means red.
        let over: Int
        let left: Int

        var isOver: Bool { over > 0 }
    }

    struct Mine: Codable, Hashable, Sendable {
        let yourCost: Int
        let paidIn: Int
        let overBy: Int
        let credit: Int
    }

    let cycle: Info
    let status: Status
    let me: Mine
    let days: [DayTotal]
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
    let share: Int
    let paidIn: Int
    /// Paid in minus share. Negative means the member is over.
    let balance: Int
}
