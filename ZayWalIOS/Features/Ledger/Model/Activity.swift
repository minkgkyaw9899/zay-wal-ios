import Foundation

/// What kind of action was done. A closed list from the server. Any code this app does not know
/// decodes to `.unknown`, so a newer server never breaks the screen.
nonisolated enum ActivityAction: Hashable, Sendable {
    case expenseCreate, expenseUpdate, expenseDelete, expenseRestore
    case topUpCreate, attendanceSet, balanceReset
    case spaceCreate, spaceRename, spaceTransferOwnership
    case memberJoin, memberLeave, memberRemove, memberRoleChange
    case requestCreate, requestApprove, requestReject, requestCancel
    case unknown

    init(code: String) {
        switch code {
        case "expense.create": self = .expenseCreate
        case "expense.update": self = .expenseUpdate
        case "expense.delete": self = .expenseDelete
        case "expense.restore": self = .expenseRestore
        case "topup.create": self = .topUpCreate
        case "attendance.set": self = .attendanceSet
        case "balance.reset": self = .balanceReset
        case "space.create": self = .spaceCreate
        case "space.rename": self = .spaceRename
        case "space.transfer_ownership": self = .spaceTransferOwnership
        case "member.join": self = .memberJoin
        case "member.leave": self = .memberLeave
        case "member.remove": self = .memberRemove
        case "member.role_change": self = .memberRoleChange
        case "request.create": self = .requestCreate
        case "request.approve": self = .requestApprove
        case "request.reject": self = .requestReject
        case "request.cancel": self = .requestCancel
        default: self = .unknown
        }
    }
}

/// One line of the activity log: who did what kind of action and when. By design there is no expense
/// title, amount or note here (the server never sends them).
nonisolated struct ActivityItem: Decodable, Identifiable, Hashable, Sendable {
    struct Actor: Decodable, Hashable, Sendable {
        let id: String
        let displayName: String
    }

    let id: String
    let actor: Actor
    let action: ActivityAction
    /// RFC 3339, UTC.
    let at: Date?

    private enum CodingKeys: String, CodingKey { case id, actor, action, at }

    init(id: String, actor: Actor, action: ActivityAction, at: Date?) {
        self.id = id
        self.actor = actor
        self.action = action
        self.at = at
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(String.self, forKey: .id)
        actor = try values.decode(Actor.self, forKey: .actor)
        action = ActivityAction(code: try values.decode(String.self, forKey: .action))
        at = RFC3339.date(from: try values.decode(String.self, forKey: .at))
    }
}

nonisolated struct ActivityPage: Decodable, Sendable {
    let items: [ActivityItem]
    let nextCursor: String?
}
