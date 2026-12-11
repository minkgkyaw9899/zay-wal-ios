import Foundation
import Observation

/// Holds an invite that arrived by link while nobody was ready to act on it
/// (for example the user was logged out). Memory only: the token is never
/// persisted or logged. Opening a link never joins, it only starts the preview.
@Observable
final class InviteInbox {
    private(set) var pendingToken: String?

    func receive(url: URL) {
        guard let link = InviteLink(url: url) else { return }
        pendingToken = link.token
    }

    func clear() { pendingToken = nil }
}
