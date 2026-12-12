import Foundation
import Observation

/// The ledger home of one Space: the server's cycle numbers and the member list.
/// Nothing here calculates money. After every write the server's new `CycleSnapshot` replaces the old one.
@Observable
final class LedgerViewModel {
    let space: SpaceSummary
    let calendar: LedgerCalendar
    private(set) var snapshot: CycleSnapshot?
    private(set) var members: [Member] = []
    private(set) var isLoading = false
    private(set) var error: LedgerError?
    private(set) var membersError: LedgerError?
    private(set) var topUps: [TopUp] = []
    private(set) var topUpsError: LedgerError?

    private let repository: any LedgerRepository
    private var membersTask: Task<Void, Never>?

    init(space: SpaceSummary, repository: any LedgerRepository) {
        self.space = space
        self.repository = repository
        calendar = LedgerCalendar(timeZoneIdentifier: space.timezone)
    }

    var canEdit: Bool { space.role.canEditExpenses }
    var me: Member? { members.first(where: \.isMe) }
    /// Only collectors record top-ups (BUSINESS_LOGIC 3.3). The server enforces it.
    var isCollector: Bool { me?.isCollector ?? false }

    struct DayRow: Identifiable, Hashable {
        let date: String
        let total: Int
        let count: Int
        var id: String { date }
    }

    /// Every day of the cycle up to today, newest first, including days with nothing recorded,
    /// so a forgotten day is easy to spot and fill in.
    var dayRows: [DayRow] {
        guard let snapshot else { return [] }
        let totals = Dictionary(uniqueKeysWithValues: snapshot.days.map { ($0.date, $0) })
        let last = min(snapshot.cycle.endDate, calendar.today())
        var rows: [DayRow] = []
        var day = snapshot.cycle.startDate
        while day <= last, rows.count < 31 {
            rows.append(DayRow(date: day, total: totals[day]?.total ?? 0, count: totals[day]?.count ?? 0))
            day = calendar.addingDays(1, to: day)
        }
        // Days with expenses beyond today (dated ahead) still show.
        for extra in snapshot.days where extra.date > last { rows.append(DayRow(date: extra.date, total: extra.total, count: extra.count)) }
        return rows.sorted { $0.date > $1.date }
    }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            async let cycle = repository.cycle(spaceID: space.id)
            async let people = repository.members(spaceID: space.id)
            (snapshot, members) = try await (cycle, people)
            error = nil
        } catch {
            // A cancelled pull to refresh is not a failure.
            guard !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }

    func refreshMembers() async {
        do {
            members = try await repository.members(spaceID: space.id)
            membersError = nil
        } catch {
            guard !Task.isCancelled else { return }
            membersError = LedgerError.from(error)
        }
    }

    func loadTopUps() async {
        do {
            topUps = try await repository.topUps(spaceID: space.id)
            topUpsError = nil
        } catch {
            guard !Task.isCancelled else { return }
            topUpsError = LedgerError.from(error)
        }
    }

    func topUpRecorded(_ result: TopUpResult) {
        topUps.removeAll { $0.id == result.topUp.id }
        topUps.insert(result.topUp, at: 0)
        topUps.sort { $0.date > $1.date }
        apply(result.cycle)
    }

    func makeTopUpEditor() -> TopUpEditorViewModel? {
        guard let snapshot else { return nil }
        return TopUpEditorViewModel(
            space: space, calendar: calendar, cycle: snapshot.cycle, members: members, repository: repository)
    }

    /// The server answered a write. Show its numbers, and refresh member totals in the background.
    func apply(_ cycle: CycleSnapshot) {
        snapshot = cycle
        // One refresh at a time, so an older reply never overwrites a newer one.
        membersTask?.cancel()
        membersTask = Task { await refreshMembers() }
    }

    func makeEditor(mode: ExpenseEditorViewModel.Mode) -> ExpenseEditorViewModel? {
        guard let snapshot else { return nil }
        return ExpenseEditorViewModel(
            mode: mode, space: space, calendar: calendar, cycle: snapshot.cycle, members: members, repository: repository)
    }

    func makeDay(date: String) -> DayViewModel {
        DayViewModel(space: space, date: date, repository: repository) { [weak self] cycle in self?.apply(cycle) }
    }
}
