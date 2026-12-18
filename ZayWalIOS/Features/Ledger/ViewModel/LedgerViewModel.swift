import Foundation
import Observation

/// The ledger home of one Space: the server's running balance, month numbers and the member list.
/// Nothing here calculates money. After every write the server's new `LedgerSummary` replaces the old one.
@Observable
final class LedgerViewModel {
    private(set) var space: SpaceSummary
    let calendar: LedgerCalendar
    private(set) var snapshot: LedgerSummary?
    private(set) var members: [Member] = []
    private(set) var isLoading = false
    private(set) var error: LedgerError?
    private(set) var membersError: LedgerError?
    private(set) var topUps: [TopUp] = []
    private(set) var topUpsError: LedgerError?
    private(set) var resetError: LedgerError?
    func clearResetError() { resetError = nil }

    private let repository: any LedgerRepository
    private var membersTask: Task<Void, Never>?
    @ObservationIgnored private var needsReloadAfterExpenseDelete = false
    /// Bumped after every successful load, so tab models refetch on pull to refresh too.
    private(set) var refreshCount = 0
    @ObservationIgnored private var dailyModel: DailyViewModel?
    @ObservationIgnored private var historyModel: HistoryViewModel?
    @ObservationIgnored private var activityModel: ActivityViewModel?

    init(space: SpaceSummary, repository: any LedgerRepository) {
        self.space = space
        self.repository = repository
        calendar = LedgerCalendar(timeZoneIdentifier: space.timezone)
    }

    /// A rename or my own role changed in Settings.
    func update(space: SpaceSummary) { self.space = space }

    var canEdit: Bool { space.role.canEditExpenses }
    var me: Member? { members.first(where: \.isMe) }
    /// Only the Owner records top-ups and deletes expenses (BUSINESS_LOGIC 0.11). The server enforces it.
    var canRecordTopUp: Bool { space.role.canRecordTopUp }
    var canDeleteExpense: Bool { space.role.canDeleteExpense }
    /// An Editor cannot delete, but can ask. Another Editor or the Owner approves (BUSINESS_LOGIC 0.11).
    var canRequestExpenseDelete: Bool { space.role == .editor }


    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        repeat {
            needsReloadAfterExpenseDelete = false
            await loadSnapshot()
            if Task.isCancelled, needsReloadAfterExpenseDelete {
                // Leaving a view can cancel its read, but the confirmed server write still needs a refresh.
                Task { await load() }
                return
            }
        } while needsReloadAfterExpenseDelete
    }

    /// An earlier summary request may already be in flight with pre-deletion data.
    func refreshAfterExpenseDelete() async {
        needsReloadAfterExpenseDelete = true
        guard !isLoading else { return }
        // The refresh belongs to the Space, even if the Requests screen goes away.
        await Task { await load() }.value
    }

    private func loadSnapshot() async {
        do {
            async let summary = repository.summary(spaceID: space.id, month: nil)
            async let people = repository.members(spaceID: space.id, month: nil)
            (snapshot, members) = try await (summary, people)
            error = nil
            refreshCount += 1
        } catch {
            // A cancelled pull to refresh is not a failure.
            guard !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }

    func refreshMembers() async {
        do {
            members = try await repository.members(spaceID: space.id, month: nil)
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
        apply(result.summary)
    }

    func makeTopUpEditor() -> TopUpEditorViewModel? {
        guard let snapshot else { return nil }
        return TopUpEditorViewModel(
            space: space, calendar: calendar, period: snapshot.period, members: members, repository: repository)
    }

    /// The server answered a write. Show its numbers, and refresh member totals in the background.
    func apply(_ summary: LedgerSummary) {
        snapshot = summary
        // One refresh at a time, so an older reply never overwrites a newer one.
        membersTask?.cancel()
        membersTask = Task { await refreshMembers() }
    }

    func makeEditor(mode: ExpenseEditorViewModel.Mode) -> ExpenseEditorViewModel? {
        guard let snapshot else { return nil }
        return ExpenseEditorViewModel(
            mode: mode, space: space, calendar: calendar, period: snapshot.period, members: members, repository: repository)
    }

    /// One model per Space screen, so a filter or period survives switching tabs.
    func makeDaily() -> DailyViewModel {
        if let dailyModel { return dailyModel }
        let model = DailyViewModel(space: space, calendar: calendar, repository: repository)
        dailyModel = model
        return model
    }

    func makeActivity() -> ActivityViewModel {
        if let activityModel { return activityModel }
        let model = ActivityViewModel(spaceID: space.id, repository: repository)
        activityModel = model
        return model
    }

    func makeHistory() -> HistoryViewModel {
        if let historyModel { return historyModel }
        let model = HistoryViewModel(space: space, calendar: calendar, repository: repository)
        historyModel = model
        return model
    }

    /// Members' share of one calendar month, for a History month row (R-HIST-3).
    func members(month: String) async throws -> [Member] {
        try await repository.members(spaceID: space.id, month: month)
    }

    /// Owner only (6.3). On success the new summary replaces the old one.
    func resetBalance(confirmName: String, note: String?) async -> Bool {
        resetError = nil
        do {
            apply(try await repository.resetBalance(spaceID: space.id, confirmName: confirmName, note: note))
            await loadTopUps()
            return true
        } catch {
            resetError = LedgerError.from(error)
            return false
        }
    }

    /// A day can be added to or edited when it is inside the edit window (6.4).
    func isEditable(_ date: String) -> Bool {
        guard let snapshot else { return false }
        return date >= snapshot.period.editableFrom && date <= calendar.today()
    }

    func makeDay(date: String) -> DayViewModel {
        DayViewModel(space: space, date: date, repository: repository) { [weak self] summary in self?.apply(summary) }
    }
}
