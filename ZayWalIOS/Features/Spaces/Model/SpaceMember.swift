import Foundation

/// A member as Settings shows them: name, role, Collector mark. No email or other personal data (BUSINESS_LOGIC 14).
nonisolated struct SpaceMember: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let displayName: String
    let role: SpaceRole
    let isCollector: Bool
    let isMe: Bool
}
