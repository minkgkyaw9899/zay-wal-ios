import Foundation
import Observation

/// The Daily spend tab: one row per day with its total, narrowed by the filter (BUSINESS_LOGIC 6.6).
/// Totals come from the server. The filter never touches balances.
@Observable
final class DailyViewModel {
    var filter = DayFilter()
    private(set) var days: [DayTotal] = []
    /// Sum of the days shown, from the server.
    private(set) var total = 0
    private(set) var hasLoaded = false
    private(set) var error: LedgerError?

    private let space: SpaceSummary
    private let calendar: LedgerCalendar
    private let repository: any LedgerRepository

    init(space: SpaceSummary, calendar: LedgerCalendar, repository: any LedgerRepository) {
        self.space = space
        self.calendar = calendar
        self.repository = repository
    }

    /// First and last day to ask for, always inside the open cycle.
    func bounds(in cycle: CycleSnapshot.Info) -> (from: String, to: String) {
        let today = calendar.today()
        let start = cycle.startDate
        let end = cycle.endDate
        var from: String
        var to: String
        switch filter.period {
        case .cycle:
            from = start
            to = min(end, max(today, start))
        case .last7Days:
            from = max(start, calendar.addingDays(-6, to: today))
            to = min(end, max(today, start))
        case .range(let first, let last):
            from = max(start, min(first, last))
            to = min(end, max(first, last))
        }
        if from > to { to = from }
        from = max(from, start)
        return (from, to)
    }

    func load(in cycle: CycleSnapshot.Info) async {
        // A chosen range that no longer touches the open week (the week rolled over) goes back to the week.
        if case .range(let first, let last) = filter.period, max(first, last) < cycle.startDate || min(first, last) > cycle.endDate {
            filter.period = .cycle
            return
        }
        let range = bounds(in: cycle)
        do {
            let list = try await repository.days(spaceID: space.id, from: range.from, to: range.to, payerID: filter.payerID)
            guard !Task.isCancelled else { return }
            days = list.items
            total = list.total
            hasLoaded = true
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            // Never leave the old filter's days under the new filter's label.
            days = []
            total = 0
            hasLoaded = false
            self.error = LedgerError.from(error)
        }
    }

    func clearFilter() { filter = DayFilter() }
}
