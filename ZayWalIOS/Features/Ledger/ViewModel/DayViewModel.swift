import Foundation
import Observation

/// One day's expenses, with delete and undo.
@Observable
final class DayViewModel {
    let space: SpaceSummary
    let date: String
    private(set) var expenses: [Expense] = []
    private(set) var hasLoaded = false
    private(set) var error: LedgerError?
    /// The expense just deleted, offered for Undo for a few seconds.
    private(set) var deleted: Expense?
    private(set) var summary: DaySummary?
    private(set) var summaryError: LedgerError?
    private(set) var isUpdatingAttendance = false
    private var deletedIndex = 0

    private let repository: any LedgerRepository
    private let onChange: (LedgerSummary) -> Void

    init(space: SpaceSummary, date: String, repository: any LedgerRepository, onChange: @escaping (LedgerSummary) -> Void) {
        self.space = space
        self.date = date
        self.repository = repository
        self.onChange = onChange
    }

    func load() async {
        await refreshSummary()
        do {
            expenses = try await repository.expenses(spaceID: space.id, date: date)
            hasLoaded = true
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            self.error = LedgerError.from(error)
        }
    }

    func refreshSummary(keepingError: Bool = false) async {
        do {
            summary = try await repository.day(spaceID: space.id, date: date)
            if !keepingError { summaryError = nil }
        } catch {
            guard !Task.isCancelled else { return }
            summaryError = LedgerError.from(error)
        }
    }

    /// Marks one member present or absent for this day. The server answers with the day and the new summary.
    func setPresent(_ present: Bool, memberID: String) async {
        guard !isUpdatingAttendance else { return }
        isUpdatingAttendance = true
        defer { isUpdatingAttendance = false }
        do {
            let result = try await repository.setAttendance(spaceID: space.id, date: date, memberID: memberID, present: present)
            summary = result.day
            summaryError = nil
            onChange(result.summary)
        } catch {
            summaryError = LedgerError.from(error)
            // Snap the toggle back to the server's truth but keep the reason on screen.
            await refreshSummary(keepingError: true)
        }
    }

    /// An add or edit from this screen succeeded.
    func saved(_ result: ExpenseResult) {
        if let index = expenses.firstIndex(where: { $0.id == result.expense.id }) {
            if result.expense.date == date { expenses[index] = result.expense } else { expenses.remove(at: index) }
        } else if result.expense.date == date {
            expenses.append(result.expense)
        }
        onChange(result.summary)
        Task { await refreshSummary() }
    }

    func delete(_ expense: Expense) async {
        do {
            let result = try await repository.deleteExpense(spaceID: space.id, id: expense.id, version: expense.version)
            deletedIndex = expenses.firstIndex { $0.id == expense.id } ?? expenses.count
            expenses.removeAll { $0.id == expense.id }
            deleted = result.expense
            error = nil
            onChange(result.summary)
            await refreshSummary()
        } catch {
            self.error = LedgerError.from(error)
            // Someone else changed it first: show what is there now.
            if self.error == .versionConflict { await load() }
        }
    }

    func undoDelete() async {
        guard let gone = deleted else { return }
        deleted = nil
        do {
            let result = try await repository.restoreExpense(spaceID: space.id, id: gone.id, version: gone.version)
            if !expenses.contains(where: { $0.id == result.expense.id }) {
                expenses.insert(result.expense, at: min(deletedIndex, expenses.count))
            }
            onChange(result.summary)
            await refreshSummary()
            error = nil
        } catch {
            self.error = LedgerError.from(error)
        }
    }

    func dismissUndo() { deleted = nil }
    func clearError() { error = nil }
}
