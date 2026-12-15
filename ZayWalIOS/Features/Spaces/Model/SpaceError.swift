import Foundation

/// Failures of Space and invite calls. Transport problems are wrapped as `.api`.
nonisolated enum SpaceError: Error, Equatable, Sendable {
    case notAnInvite
    case inviteInvalid
    case inviteExpired
    case spaceFull
    case spaceLimitReached
    case forbidden
    case notFound
    case deleteBlocked
    case ownerMustTransfer
    case ownerRoleLocked
    case requestExists
    case requestClosed
    case alreadyVoted
    case notAVoter
    case memberNotFound
    /// The expense changed since it was loaded (a delete request with a stale version).
    case versionConflict
    case api(AuthError)

    init(_ error: AuthError) {
        guard case .rejected(let code) = error else {
            self = .api(error)
            return
        }
        switch code {
        case "invite_invalid": self = .inviteInvalid
        case "invite_expired": self = .inviteExpired
        case "space_full": self = .spaceFull
        case "space_limit_reached": self = .spaceLimitReached
        case "forbidden": self = .forbidden
        case "not_found": self = .notFound
        case "delete_blocked": self = .deleteBlocked
        case "owner_must_transfer": self = .ownerMustTransfer
        case "owner_role_locked": self = .ownerRoleLocked
        case "request_exists": self = .requestExists
        case "request_closed": self = .requestClosed
        case "already_voted": self = .alreadyVoted
        case "not_a_voter": self = .notAVoter
        case "member_not_found": self = .memberNotFound
        case "version_conflict": self = .versionConflict
        default: self = .api(.server)
        }
    }

    /// Converts anything thrown by a repository call.
    static func from(_ error: Error) -> SpaceError {
        if let space = error as? SpaceError { return space }
        if let auth = error as? AuthError { return SpaceError(auth) }
        return .api(.server)
    }
}
