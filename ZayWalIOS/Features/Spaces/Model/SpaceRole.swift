import Foundation

nonisolated enum SpaceRole: String, Codable, Sendable {
    case owner, editor, viewer

    /// Owner and Editor may create invites (BUSINESS_LOGIC 3.3).
    var canInvite: Bool { self != .viewer }

    /// Owner and Editor may add, edit and delete expenses (BUSINESS_LOGIC 3.3). The server enforces it.
    var canEditExpenses: Bool { self != .viewer }
}
