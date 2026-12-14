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

    /// First and last day to ask for. Never after today, and never more than 62 days.
    func bounds(in period: LedgerSummary.Period) -> (from: String, to: String) {
        let today = calendar.today()
        switch filter.period {
        case .thisMonth:
            return (period.startDate, min(period.endDate, today))
        case .lastMonth:
            let first = calendar.firstOfMonth(adding: -1, to: period.startDate)
            return (first, calendar.lastOfMonth(first))
        case .last7Days:
            return (calendar.addingDays(-6, to: today), today)
        case .range(let first, let last):
            let from = min(first, last)
            return (from, min(max(first, last), today))
        }
    }

    func load(in period: LedgerSummary.Period) async {
        let range = bounds(in: period)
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
