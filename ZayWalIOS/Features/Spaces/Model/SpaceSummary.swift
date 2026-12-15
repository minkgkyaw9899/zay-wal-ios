import Foundation

/// A Space as the list and detail screens need it. Named `SpaceSummary` because
/// `Space` is already the spacing scale in the design system.
nonisolated struct SpaceSummary: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let currency: Currency
    /// IANA name. Days and invite expiry are shown in this zone, not the device zone.
    let timezone: String
    let role: SpaceRole
    let memberCount: Int
    /// When I joined this Space (RFC 3339). Sorts the list. nil until the server sends it.
    var joinedAt: String? = nil
    /// When the Space was created (RFC 3339). Used when `joinedAt` is missing.
    var createdAt: String? = nil
}
