import Foundation

nonisolated enum RequestType: String, Codable, Sendable {
    case removal
    case deleteSpace = "delete_space"
    case ownershipTransfer = "ownership_transfer"
    /// An Editor asks to delete an expense. One approval from another Editor or the Owner deletes it.
    case expenseDelete = "expense_delete"
}

nonisolated enum RequestStatus: String, Codable, Sendable {
    case open, approved, rejected, expired, cancelled
}

nonisolated enum MyVote: String, Codable, Sendable {
    case approve, reject, none
}

nonisolated struct PersonRef: Codable, Hashable, Sendable {
    let id: String
    let displayName: String
}

/// What an `expense_delete` request is about, so the approver sees what they are approving. The server sends it
/// even after the expense was deleted. Other request types omit it.
nonisolated struct TargetExpense: Codable, Hashable, Sendable {
    /// "YYYY-MM-DD" in the Space timezone.
    let date: String
    let amount: Int
    let note: String?
}

/// A request that other members vote on (BUSINESS_LOGIC 9.2, 9.2a, 10.2, 10.3). The server counts the votes
/// and decides the outcome. The client shows `approvals` against `needed` and never decides.
nonisolated struct SpaceRequest: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let type: RequestType
    let status: RequestStatus
    let requestedBy: PersonRef
    /// The member being removed or receiving ownership. nil for a space deletion.
    let target: PersonRef?
    /// The expense an `expense_delete` request is about. nil for other types.
    let targetExpenseId: String?
    let targetExpense: TargetExpense?
    let createdAt: String
    let expiresAt: String
    let approvals: Int
    let needed: Int
    let myVote: MyVote
    let canVote: Bool
    let canCancel: Bool
    /// Why it ended, for example `owner_rejected`, `delete_blocked` or `expired`.
    let reason: String?

    var expiryDate: Date? { RFC3339.date(from: expiresAt) }
    var isOpen: Bool { status == .open }
}
