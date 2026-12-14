import Foundation

nonisolated struct LiveSpaceRepository: SpaceRepository {
    let client: AuthenticatedClient

    private struct Items: Decodable { let items: [SpaceSummary] }
    private struct SpaceReply: Decodable { let space: SpaceSummary }
    private struct InviteReply: Decodable { let invite: Invite }
    private struct CreateBody: Encodable { let id: String; let name: String; let currency: Currency; let timezone: String }
    private struct EmptyBody: Encodable {}
    private struct Empty: Decodable {}
    private struct ConfirmBody: Encodable { let confirmName: String }
    private struct TokenBody: Encodable { let token: String }

    func spaces() async throws -> [SpaceSummary] {
        let reply: Items = try await call { try await client.get("v1/spaces") }
        return reply.items
    }

    func createSpace(id: UUID, name: String, currency: Currency, timezone: String) async throws -> SpaceSummary {
        let reply: SpaceReply = try await call {
            try await client.send("v1/spaces", body: CreateBody(id: id.uuidString.lowercased(), name: name, currency: currency, timezone: timezone))
        }
        return reply.space
    }

    func createInvite(spaceID: String) async throws -> Invite {
        guard let id = UUID(uuidString: spaceID)?.uuidString.lowercased() else { throw SpaceError.notFound }
        let reply: InviteReply = try await call {
            try await client.send("v1/spaces/\(id)/invites", body: EmptyBody())
        }
        return reply.invite
    }

    func previewInvite(token: String) async throws -> InvitePreview {
        try await call { try await client.send("v1/invites/preview", body: TokenBody(token: token)) }
    }

    func acceptInvite(token: String) async throws -> JoinResult {
        try await call { try await client.send("v1/invites/accept", body: TokenBody(token: token)) }
    }

    func deleteCheck(spaceID: String) async throws -> DeleteCheck {
        guard let id = UUID(uuidString: spaceID)?.uuidString.lowercased() else { throw SpaceError.notFound }
        return try await call { try await client.get("v1/spaces/\(id)/delete-check") }
    }

    func deleteSpace(spaceID: String, confirmName: String) async throws {
        guard let id = UUID(uuidString: spaceID)?.uuidString.lowercased() else { throw SpaceError.notFound }
        let _: Empty = try await call { try await client.send("v1/spaces/\(id)/delete", body: ConfirmBody(confirmName: confirmName)) }
    }

    func leaveSpace(spaceID: String) async throws {
        guard let id = UUID(uuidString: spaceID)?.uuidString.lowercased() else { throw SpaceError.notFound }
        let _: Empty = try await call { try await client.send("v1/spaces/\(id)/leave", body: EmptyBody()) }
    }

    private func call<T>(_ operation: () async throws -> T) async throws -> T {
        do { return try await operation() } catch { throw SpaceError.from(error) }
    }
}
