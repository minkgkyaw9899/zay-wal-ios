import Foundation

/// Members, roles and requests of one Space (BUSINESS_LOGIC 3.3, 9.2, 9.2a, 10.2, 10.3, 10.5).
/// The server decides every outcome. View models only ask and show.
protocol MembershipRepository: Sendable {
    /// Owner only. Asks the server whether the space may be deleted and why not (BUSINESS_LOGIC 10.2).
    func deleteCheck(space: SpaceSummary) async throws -> DeleteCheck
    /// Any member. The Owner is refused until ownership is transferred (9.1).
    func leave(space: SpaceSummary) async throws
    func members(space: SpaceSummary) async throws -> [SpaceMember]
    /// Owner only. 1 to 60 characters.
    func rename(space: SpaceSummary, name: String) async throws -> SpaceSummary
    /// Owner for others, any member for themself (lowering only). The Owner's own role is locked (R-ROLE-5).
    func setRole(space: SpaceSummary, memberID: String, role: SpaceRole) async throws -> SpaceMember
    /// `id` is the idempotency key. For `deleteSpace`, `confirmName` is the exact Space name. For `expenseDelete`,
    /// `targetExpenseID` and the `version` last seen are sent, and a stale version is a version conflict.
    func createRequest(
        space: SpaceSummary, id: UUID, type: RequestType, targetMemberID: String?, confirmName: String?,
        targetExpenseID: String?, version: Int?
    ) async throws -> SpaceRequest
    /// Open requests, or ones that finished in the last 30 days.
    func requests(space: SpaceSummary, open: Bool) async throws -> [SpaceRequest]
    func vote(space: SpaceSummary, requestID: String, approve: Bool) async throws -> SpaceRequest
    func cancelRequest(space: SpaceSummary, requestID: String) async throws -> SpaceRequest
}
