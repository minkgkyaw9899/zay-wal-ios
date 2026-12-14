import Foundation

nonisolated enum FundingSource: String, Codable, Sendable, CaseIterable {
    /// Paid from collected money by a collector (default).
    case fund = "FUND"
    /// The payer used their own money. It becomes an Advance (R-FUND-2).
    case personal = "PERSONAL"
}

nonisolated struct Person: Codable, Hashable, Sendable {
    let id: String
    let displayName: String
}

/// One recorded cost. Slice 1 is always `SHARED` allocation.
nonisolated struct Expense: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let amount: Int
    let fundingSource: FundingSource
    let payer: Person
    /// "YYYY-MM-DD" in the Space timezone.
    let date: String
    let note: String?
    let createdBy: Person
    /// Sent back on every edit. A stale version is refused (BUSINESS_LOGIC 13).
    let version: Int
    let deleted: Bool
}

/// What the editor sends. `id` is the idempotency key, kept across retries.
nonisolated struct ExpenseDraft: Sendable, Equatable {
    let id: UUID
    let amount: Int
    let fundingSource: FundingSource
    /// nil means me.
    let payerID: String?
    let date: String
    let note: String?
}

nonisolated struct ExpenseResult: Decodable, Sendable {
    let expense: Expense
    /// The server's numbers after this change. The client shows these at once.
    let summary: LedgerSummary
}
