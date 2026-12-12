import Foundation

/// View models depend on this protocol, never on the network.
protocol SpaceRepository: Sendable {
    func spaces() async throws -> [SpaceSummary]
    /// `id` is the idempotency key: a retry with the same `id` and body never creates a second space.
    func createSpace(id: UUID, name: String, currency: Currency, timezone: String) async throws -> SpaceSummary
    func createInvite(spaceID: String) async throws -> Invite
    /// No side effect: only shows what the invite is for.
    func previewInvite(token: String) async throws -> InvitePreview
    func acceptInvite(token: String) async throws -> JoinResult
}
