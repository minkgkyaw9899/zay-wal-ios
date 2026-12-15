import Foundation

/// Follows `zaywal-docs/features/spaces/spec.md` "Slice 4". Unverified until the server ships it.
nonisolated struct LiveMembershipRepository: MembershipRepository {
    let client: AuthenticatedClient

    private struct Items<T: Decodable>: Decodable { let items: [T] }
    private struct SpaceReply: Decodable { let space: SpaceSummary }
    private struct MemberReply: Decodable { let member: SpaceMember }
    private struct RequestReply: Decodable { let request: SpaceRequest }
    private struct RenameBody: Encodable { let name: String }
    private struct RoleBody: Encodable { let role: SpaceRole }
    private struct EmptyBody: Encodable {}
    private struct CreateBody: Encodable {
        let id: String
        let type: RequestType
        let targetMemberId: String?
        let confirmName: String?
        let targetExpenseId: String?
        let version: Int?
    }

    func deleteCheck(space: SpaceSummary) async throws -> DeleteCheck {
        let path = try base(space.id) + "/delete-check"
        return try await call { try await client.get(path) }
    }

    func leave(space: SpaceSummary) async throws {
        let path = try base(space.id) + "/leave"
        struct Empty: Decodable {}
        let _: Empty = try await call { try await client.send(path, body: EmptyBody()) }
    }

    func members(space: SpaceSummary) async throws -> [SpaceMember] {
        let path = try base(space.id) + "/members"
        let reply: Items<SpaceMember> = try await call { try await client.get(path) }
        return reply.items
    }

    func rename(space: SpaceSummary, name: String) async throws -> SpaceSummary {
        let path = try base(space.id) + "/rename"
        let reply: SpaceReply = try await call { try await client.send(path, body: RenameBody(name: name)) }
        return reply.space
    }

    func setRole(space: SpaceSummary, memberID: String, role: SpaceRole) async throws -> SpaceMember {
        let path = try base(space.id) + "/members/\(try uuid(memberID))/role"
        let reply: MemberReply = try await call { try await client.send(path, body: RoleBody(role: role)) }
        return reply.member
    }

    func createRequest(
        space: SpaceSummary, id: UUID, type: RequestType, targetMemberID: String?, confirmName: String?,
        targetExpenseID: String?, version: Int?
    ) async throws -> SpaceRequest {
        let path = try base(space.id) + "/requests"
        let body = CreateBody(
            id: id.uuidString.lowercased(), type: type,
            targetMemberId: try targetMemberID.map(uuid), confirmName: confirmName,
            targetExpenseId: try targetExpenseID.map(uuid), version: version)
        let reply: RequestReply = try await call { try await client.send(path, body: body) }
        return reply.request
    }

    func requests(space: SpaceSummary, open: Bool) async throws -> [SpaceRequest] {
        let path = try base(space.id) + "/requests?status=\(open ? "open" : "closed")"
        let reply: Items<SpaceRequest> = try await call { try await client.get(path) }
        return reply.items
    }

    func vote(space: SpaceSummary, requestID: String, approve: Bool) async throws -> SpaceRequest {
        let path = try base(space.id) + "/requests/\(try uuid(requestID))/" + (approve ? "approve" : "reject")
        let reply: RequestReply = try await call { try await client.send(path, body: EmptyBody()) }
        return reply.request
    }

    func cancelRequest(space: SpaceSummary, requestID: String) async throws -> SpaceRequest {
        let path = try base(space.id) + "/requests/\(try uuid(requestID))/cancel"
        let reply: RequestReply = try await call { try await client.send(path, body: EmptyBody()) }
        return reply.request
    }

    private func base(_ spaceID: String) throws -> String { "v1/spaces/\(try uuid(spaceID))" }

    /// Path ids must be UUIDs, so nothing else can reach the URL.
    private func uuid(_ value: String) throws -> String {
        guard let id = UUID(uuidString: value)?.uuidString.lowercased() else { throw SpaceError.notFound }
        return id
    }

    private func call<T>(_ operation: () async throws -> T) async throws -> T {
        do { return try await operation() } catch { throw SpaceError.from(error) }
    }
}
