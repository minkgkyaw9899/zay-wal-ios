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
    /// Shown on the Settings tab. Older servers may omit them.
    var cycleLengthDays: Int? = nil
    /// 0 is Sunday.
    var collectionDay: Int? = nil
}
