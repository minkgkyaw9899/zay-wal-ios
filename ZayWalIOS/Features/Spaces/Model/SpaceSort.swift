import Foundation

/// How the Space list is ordered. The choice is a harmless preference, so it is kept on the device.
nonisolated enum SpaceSort: String, CaseIterable, Sendable {
    case latestJoined, oldestJoined, name

    static let storageKey = "spaceListSort"

    /// Stable: spaces with equal or missing dates keep the order they arrived in.
    func apply(to spaces: [SpaceSummary]) -> [SpaceSummary] {
        let indexed = Array(spaces.enumerated())
        func date(_ space: SpaceSummary) -> Date? {
            (space.joinedAt ?? space.createdAt).flatMap { RFC3339.date(from: $0) }
        }
        switch self {
        case .name:
            return indexed.sorted {
                let order = $0.element.name.localizedStandardCompare($1.element.name)
                return order == .orderedSame ? $0.offset < $1.offset : order == .orderedAscending
            }.map(\.element)
        case .latestJoined, .oldestJoined:
            // A space with no date yet is one that was just added on this device, so it counts as the newest.
            let latest = self == .latestJoined
            return indexed.sorted {
                let a = date($0.element) ?? .distantFuture
                let b = date($1.element) ?? .distantFuture
                if a == b { return $0.offset < $1.offset }
                return latest ? a > b : a < b
            }.map(\.element)
        }
    }
}
