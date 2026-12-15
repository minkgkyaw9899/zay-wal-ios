import Foundation
import Observation

/// The Activity tab: who did what kind of action and when, newest first, last 12 months.
/// Readable by every member, including a Reader. No amounts or titles (the server never sends them).
@Observable
final class ActivityViewModel {
    private(set) var items: [ActivityItem] = []
    private(set) var isLoading = false
    private(set) var error: LedgerError?
    private(set) var hasLoaded = false
    private var cursor: String?
    /// Bumped by every first-page load. A reply from an older load is ignored.
    private var generation = 0

    private let spaceID: String
    private let repository: any LedgerRepository

    init(spaceID: String, repository: any LedgerRepository) {
        self.spaceID = spaceID
        self.repository = repository
    }

    var canLoadMore: Bool { cursor != nil }

    /// First page, replacing what was there.
    func load() async {
        generation += 1
        let mine = generation
        isLoading = true
        defer { if mine == generation { isLoading = false } }
        do {
            let page = try await repository.activity(spaceID: spaceID, limit: 30, cursor: nil)
            guard mine == generation, !Task.isCancelled else { return }
            items = page.items
            cursor = page.nextCursor
            hasLoaded = true
            error = nil
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }

    func loadMore() async {
        guard let cursor, !isLoading else { return }
        let mine = generation
        isLoading = true
        defer { if mine == generation { isLoading = false } }
        do {
            let page = try await repository.activity(spaceID: spaceID, limit: 30, cursor: cursor)
            guard mine == generation, !Task.isCancelled else { return }
            let known = Set(items.map(\.id))
            items += page.items.filter { !known.contains($0.id) }
            self.cursor = page.nextCursor
            error = nil
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }
}
