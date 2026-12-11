import Foundation

/// A Space as the list and detail screens need it. Named `SpaceSummary` because
/// `Space` is already the spacing scale in the design system.
nonisolated struct SpaceSummary: Codable, Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let currency: Currency
    let role: SpaceRole
    let memberCount: Int
}
