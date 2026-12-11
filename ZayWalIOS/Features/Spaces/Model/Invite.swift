import Foundation

/// A freshly created invite. The token is a bearer secret: show it only as a QR
/// or a link, never log or store it.
nonisolated struct Invite: Decodable, Equatable, Sendable {
    let id: String
    let token: String
    let link: String
    let expiresAt: String

    var expiryDate: Date? { RFC3339.date(from: expiresAt) }
}

nonisolated struct InvitePreview: Decodable, Equatable, Sendable {
    let spaceName: String
    let memberCount: Int
    let expiresAt: String
    let alreadyMember: Bool

    private struct SpacePart: Decodable { let name: String; let memberCount: Int }
    private enum Keys: String, CodingKey { case space, expiresAt, alreadyMember }

    init(spaceName: String, memberCount: Int, expiresAt: String, alreadyMember: Bool) {
        self.spaceName = spaceName
        self.memberCount = memberCount
        self.expiresAt = expiresAt
        self.alreadyMember = alreadyMember
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: Keys.self)
        let space = try container.decode(SpacePart.self, forKey: .space)
        spaceName = space.name
        memberCount = space.memberCount
        expiresAt = try container.decode(String.self, forKey: .expiresAt)
        alreadyMember = try container.decode(Bool.self, forKey: .alreadyMember)
    }
}

nonisolated struct JoinResult: Decodable, Equatable, Sendable {
    let space: SpaceSummary
    let alreadyMember: Bool
}

/// RFC 3339 with or without fractional seconds.
nonisolated enum RFC3339 {
    static func date(from text: String) -> Date? {
        let plain = ISO8601DateFormatter()
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return fractional.date(from: text) ?? plain.date(from: text)
    }
}
