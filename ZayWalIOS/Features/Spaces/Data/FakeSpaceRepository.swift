#if DEBUG
import Foundation

/// In-memory stand-in until the server ships Spaces. Fake data only.
/// Test tokens (43 characters): `A` x43 valid, `B` x43 expired, `C` x43 space full,
/// `D` x43 already a member, anything else is invalid.
/// Delete hooks by space name: "Sunrise House" is blocked for all four reasons, a name starting with
/// "Delete me" may be deleted, any other space is blocked by recent activity (it was just created).
final class FakeSpaceRepository: SpaceRepository, @unchecked Sendable {
    // @unchecked Sendable: all mutable state is guarded by `lock`.
    private let lock = NSLock()
    private var items: [SpaceSummary] = []

    static let validToken = String(repeating: "A", count: InviteLink.tokenLength)
    static let expiredToken = String(repeating: "B", count: InviteLink.tokenLength)
    static let fullToken = String(repeating: "C", count: InviteLink.tokenLength)
    static let memberToken = String(repeating: "D", count: InviteLink.tokenLength)

    func spaces() async throws -> [SpaceSummary] {
        // Slower than the other calls so the loading skeleton can be seen.
        try await Task.sleep(for: .milliseconds(1500))
        return lock.withLock { items }
    }

    func createSpace(id: UUID, name: String, currency: Currency, timezone: String) async throws -> SpaceSummary {
        try await delay()
        let key = id.uuidString.lowercased()
        let space = SpaceSummary(
            id: key, name: name, currency: currency, timezone: timezone, role: .owner, memberCount: 1)
        // Same id and body replays the first result, like the real server. A different body is a conflict.
        return try lock.withLock {
            if let existing = items.first(where: { $0.id == key }) {
                guard existing.name == name, existing.currency == currency else { throw AuthError.conflict }
                return existing
            }
            items.insert(space, at: 0)
            return space
        }
    }

    func createInvite(spaceID: String) async throws -> Invite {
        try await delay()
        let allowed = lock.withLock { items.first { $0.id == spaceID }?.role.canInvite }
        guard let allowed else { throw SpaceError.notFound }
        guard allowed else { throw SpaceError.forbidden }
        return Invite(
            id: UUID().uuidString.lowercased(), token: Self.validToken,
            link: "zaywal://join/\(Self.validToken)",
            expiresAt: ISO8601DateFormatter().string(from: .now.addingTimeInterval(86_400)))
    }

    func previewInvite(token: String) async throws -> InvitePreview {
        try await delay()
        switch token {
        case Self.validToken, Self.memberToken, Self.fullToken:
            return InvitePreview(
                spaceName: "Sunrise House", memberCount: token == Self.fullToken ? 20 : 3,
                expiresAt: ISO8601DateFormatter().string(from: .now.addingTimeInterval(3_600)),
                alreadyMember: token == Self.memberToken)
        case Self.expiredToken: throw SpaceError.inviteExpired
        default: throw SpaceError.inviteInvalid
        }
    }

    func acceptInvite(token: String) async throws -> JoinResult {
        try await delay()
        switch token {
        case Self.validToken, Self.memberToken:
            let space = SpaceSummary(
                id: "00000000-0000-4000-8000-000000000001", name: "Sunrise House",
                currency: .mmk, timezone: "Asia/Yangon", role: .editor, memberCount: token == Self.memberToken ? 3 : 4)
            lock.withLock { if !items.contains(where: { $0.id == space.id }) { items.append(space) } }
            return JoinResult(space: space, alreadyMember: token == Self.memberToken)
        case Self.fullToken: throw SpaceError.spaceFull
        case Self.expiredToken: throw SpaceError.inviteExpired
        default: throw SpaceError.inviteInvalid
        }
    }

    func deleteCheck(spaceID: String) async throws -> DeleteCheck {
        try await delay()
        let space = try ownedSpace(spaceID)
        return DeleteCheck(allowed: deleteReasons(space).isEmpty, reasons: deleteReasons(space))
    }

    func deleteSpace(spaceID: String, confirmName: String) async throws {
        try await delay()
        let space = try ownedSpace(spaceID)
        guard deleteReasons(space).isEmpty else { throw SpaceError.deleteBlocked }
        guard confirmName == space.name else { throw AuthError.validationFailed }
        lock.withLock { items.removeAll { $0.id == spaceID } }
    }

    func leaveSpace(spaceID: String) async throws {
        try await delay()
        let space = lock.withLock { items.first { $0.id == spaceID } }
        guard let space else { throw SpaceError.notFound }
        if space.role == .owner { throw SpaceError.ownerMustTransfer }
        lock.withLock { items.removeAll { $0.id == spaceID } }
    }

    private func ownedSpace(_ id: String) throws -> SpaceSummary {
        guard let space = lock.withLock({ items.first { $0.id == id } }) else { throw SpaceError.notFound }
        guard space.role == .owner else { throw SpaceError.forbidden }
        return space
    }

    private func deleteReasons(_ space: SpaceSummary) -> [DeleteBlockReason] {
        if space.name == "Sunrise House" { return [.openDues, .outstandingAdvances, .fundNotZero, .recentActivity] }
        if space.name.hasPrefix("Delete me") { return [] }
        return [.recentActivity]
    }

    private func delay() async throws { try await Task.sleep(for: .milliseconds(300)) }
}
#endif
