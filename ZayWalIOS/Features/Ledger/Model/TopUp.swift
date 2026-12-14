import Foundation

/// Cash a collector received from a member. The app records, it never moves money (BUSINESS_LOGIC 7.6).
nonisolated struct TopUp: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let member: Person
    let amount: Int
    /// "YYYY-MM-DD" in the Space timezone.
    let date: String
    let recordedBy: Person
}

/// What the top-up sheet sends. `id` is the idempotency key, kept across retries.
nonisolated struct TopUpDraft: Sendable, Equatable {
    let id: UUID
    let memberID: String
    let amount: Int
    let date: String
}

nonisolated struct TopUpResult: Decodable, Sendable {
    let topUp: TopUp
    /// The server's numbers after R-FUND-3 (Advances repaid first, the rest into the Fund).
    let summary: LedgerSummary
}
