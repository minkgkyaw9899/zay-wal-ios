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
        case .api(let error):
            error.message
        }
    }
}
