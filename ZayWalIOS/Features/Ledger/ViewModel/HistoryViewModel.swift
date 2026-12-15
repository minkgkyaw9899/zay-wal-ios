import Foundation
import Observation

/// The History tab: cost of the whole Space for a date range, grouped by week, month or year (BUSINESS_LOGIC 6.7).
@Observable
final class HistoryViewModel {
    var range = HistoryRange()
    var group: HistoryGroup = .month
    private(set) var isLoading = false
    private(set) var error: LedgerError?
    private(set) var rows: [HistoryRow] = []
    private(set) var total: HistoryTotal?
    private(set) var resets: [LedgerSummary.Reset] = []
    private var cursor: String?
    private(set) var hasLoaded = false

    private let space: SpaceSummary
    private let calendar: LedgerCalendar
    private let repository: any LedgerRepository

    init(space: SpaceSummary, calendar: LedgerCalendar, repository: any LedgerRepository) {
        self.space = space
        self.calendar = calendar
        self.repository = repository
    }

    var canLoadMore: Bool { cursor != nil }

    /// First and last day of the range, in the Space timezone.
    var bounds: (from: String, to: String) {
        let today = calendar.today()
        switch range.preset {
        case .thisMonth: return (calendar.firstOfMonth(today), today)
        case .lastMonth:
            let first = calendar.firstOfMonth(adding: -1, to: today)
            return (first, calendar.lastOfMonth(first))
        case .last3Months: return (calendar.firstOfMonth(adding: -2, to: today), today)
        case .thisYear: return (String(today.prefix(4)) + "-01-01", today)
        case .custom(let from, let to): return (min(from, to), max(from, to))
        }
    }

    /// Bumped by every first-page load. A reply from an older load is ignored.
    private var generation = 0

    /// First page of the chosen period, replacing what was there.
    func load() async {
        generation += 1
        let mine = generation
        let span = bounds
        isLoading = true
        defer { if mine == generation { isLoading = false } }
        do {
            let page = try await repository.history(spaceID: space.id, from: span.from, to: span.to, group: group, cursor: nil)
            guard mine == generation, !Task.isCancelled else { return }
            rows = page.items
            cursor = page.nextCursor
            total = page.total
            resets = page.resets
            hasLoaded = true
            error = nil
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            // Old rows and cursor belong to the previous range or group, so drop them.
            rows = []
            cursor = nil
            hasLoaded = false
            self.error = LedgerError.from(error)
        }
    }

    func loadMore() async {
        guard let cursor, !isLoading else { return }
        let span = bounds
        let mine = generation
        isLoading = true
        defer { if mine == generation { isLoading = false } }
        do {
            let page = try await repository.history(spaceID: space.id, from: span.from, to: span.to, group: group, cursor: cursor)
            // The first page was reloaded meanwhile: this older page no longer fits.
            guard mine == generation, !Task.isCancelled else { return }
            let known = Set(rows.map(\.id))
            rows += page.items.filter { !known.contains($0.id) }
            self.cursor = page.nextCursor
            error = nil
        } catch {
            guard mine == generation, !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }
}
