import Foundation

nonisolated enum SpaceRole: String, Codable, Sendable {
    /// `viewer` is the wire value. The app calls this role Reader.
    case owner, editor, viewer

    /// Owner and Editor may create invites.
    var canInvite: Bool { self != .viewer }

    /// Owner and Editor may add and edit expenses and set attendance (BUSINESS_LOGIC 0.11). Delete is separate,
    /// see `canDeleteExpense`. The server enforces it.
    var canEditExpenses: Bool { self != .viewer }

    /// Only the Owner records a top-up. The server enforces it (R-ROLE-3).
    var canRecordTopUp: Bool { self == .owner }

    /// Only the Owner deletes or restores an expense for now. An Editor's delete becomes a request
    /// once the requests API ships, then this widens.
    var canDeleteExpense: Bool { self == .owner }
}
