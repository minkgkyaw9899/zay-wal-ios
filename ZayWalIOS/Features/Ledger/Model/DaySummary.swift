import Foundation

/// One day as the server sees it: the total, who was present, and each person's part of that day.
/// `perPerson` is informational. A member's real share for the month is person-days over the whole
/// month (BUSINESS_LOGIC 7.2).
nonisolated struct DaySummary: Codable, Hashable, Sendable {
    struct Entry: Codable, Hashable, Identifiable, Sendable {
        let id: String
        let displayName: String
        let isMe: Bool
        let present: Bool
        /// This member's part of the day's total. 0 when absent.
        let share: Int
    }

    let date: String
    let total: Int
    let presentCount: Int
    let perPerson: Int
    let members: [Entry]
}

nonisolated struct AttendanceResult: Decodable, Sendable {
    let day: DaySummary
    let summary: LedgerSummary
}
