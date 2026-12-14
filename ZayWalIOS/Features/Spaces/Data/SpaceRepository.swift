import Foundation

/// View models depend on this protocol, never on the network.
protocol SpaceRepository: Sendable {
    func spaces() async throws -> [SpaceSummary]
    /// `id` is the idempotency key: a retry with the same `id` and body never creates a second space.
    func createSpace(id: UUID, name: String, currency: Currency, timezone: String) async throws -> SpaceSummary
    func createInvite(spaceID: String) async throws -> Invite
    /// No side effect: only shows what the invite is for.
    func previewInvite(token: String) async throws -> InvitePreview
    /// Owner only. Asks the server whether the space may be deleted and why not (BUSINESS_LOGIC 10.2).
    func deleteCheck(spaceID: String) async throws -> DeleteCheck
    /// Owner only. `confirmName` must be the exact space name. The server is the gate.
    func deleteSpace(spaceID: String, confirmName: String) async throws
    /// Any member. The owner is refused until ownership is transferred (9.1).
    func leaveSpace(spaceID: String) async throws
    func acceptInvite(token: String) async throws -> JoinResult
}
