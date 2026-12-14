import Foundation
import Observation

/// The History tab: weekly (cycles), monthly and yearly cost of the whole Space (BUSINESS_LOGIC 6.7).
@Observable
final class HistoryViewModel {
    var period: HistoryPeriod = .cycle
    private(set) var isLoading = false
    private(set) var error: LedgerError?

    private var rows: [HistoryPeriod: [HistoryRow]] = [:]
    private var cursors: [HistoryPeriod: String] = [:]
    private var loaded: Set<HistoryPeriod> = []

    private let space: SpaceSummary
    private let repository: any LedgerRepository

    init(space: SpaceSummary, repository: any LedgerRepository) {
        self.space = space
        self.repository = repository
    }

    var current: [HistoryRow] { rows[period] ?? [] }
    var hasLoadedCurrent: Bool { loaded.contains(period) }
    var canLoadMore: Bool { cursors[period] != nil }

    /// Bumped by every first-page load. A reply from an older load is ignored.
    private var generation = 0

    /// First page of the chosen period, replacing what was there.
    func load() async {
        generation += 1
        let mine = generation
        let chosen = period
        isLoading = true
        defer { if mine == generation { isLoading = false } }
        do {
            let page = try await repository.history(spaceID: space.id, period: chosen, cursor: nil)
            guard mine == generation, !Task.isCancelled else { return }
            rows[chosen] = page.items
            cursors[chosen] = page.nextCursor
            loaded.insert(chosen)
            error = nil
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }

    func loadMore() async {
        let chosen = period
        guard let cursor = cursors[chosen], !isLoading else { return }
        let mine = generation
        isLoading = true
        defer { if mine == generation { isLoading = false } }
        do {
            let page = try await repository.history(spaceID: space.id, period: chosen, cursor: cursor)
            // The first page was reloaded meanwhile: this older page no longer fits.
            guard mine == generation, !Task.isCancelled else { return }
            let known = Set((rows[chosen] ?? []).map(\.id))
            rows[chosen, default: []] += page.items.filter { !known.contains($0.id) }
            cursors[chosen] = page.nextCursor
            error = nil
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }
}
