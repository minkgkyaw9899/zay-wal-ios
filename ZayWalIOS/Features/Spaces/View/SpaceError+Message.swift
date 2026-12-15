import Foundation

extension SpaceError {
    /// Says what happened and what to do.
    var message: LocalizedStringResource {
        switch self {
        case .notAnInvite:
            "That is not a ZayWal invite. Check the link or scan the QR code again."
        case .inviteInvalid:
            "This invite is not valid. Ask for a new one."
        case .inviteExpired:
            "This invite has expired. Ask for a new one."
        case .spaceFull:
            "This space is full (20 members). Ask the owner to make room."
        case .spaceLimitReached:
            "You have reached the most spaces one account can have."
        case .forbidden:
            "You do not have permission to do that."
        case .notFound:
            "We could not find that space. Pull down to refresh your list."
        case .deleteBlocked:
            "This space cannot be deleted yet. Check the reasons on the delete screen."
        case .ownerMustTransfer:
            "The owner cannot leave. Transfer ownership to another member first."
        case .ownerRoleLocked:
            "The owner's role cannot be changed. To hand over the space, transfer ownership instead."
        case .requestExists:
            "There is already an open request for this. Find it in Requests."
        case .requestClosed:
            "This request has already ended. Pull down to refresh the list."
        case .alreadyVoted:
            "You have already voted on this request."
        case .notAVoter:
            "You cannot vote on this request."
        case .memberNotFound:
            "We could not find that member. Pull down to refresh the list."
        case .versionConflict:
            "This expense was changed by someone else. Pull down to refresh, then ask again."
        case .api(let error):
            error.message
        }
    }
}
