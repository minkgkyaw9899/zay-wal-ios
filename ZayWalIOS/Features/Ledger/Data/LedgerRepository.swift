import Foundation

/// View models depend on this protocol, never on the network. Every number in a reply
/// is the server's and wins over anything the client could work out.
protocol LedgerRepository: Sendable {
    func cycle(spaceID: String) async throws -> CycleSnapshot
    func members(spaceID: String) async throws -> [Member]
    /// One day's expenses, oldest first. `date` is "YYYY-MM-DD" in the Space timezone.
    func expenses(spaceID: String, date: String) async throws -> [Expense]
    /// `draft.id` is the idempotency key: a retry never creates a second expense.
    func addExpense(spaceID: String, draft: ExpenseDraft) async throws -> ExpenseResult
    func updateExpense(spaceID: String, id: String, version: Int, draft: ExpenseDraft) async throws -> ExpenseResult
    func deleteExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult
    /// One item per day from `from` to `to` (inclusive), optionally only what `payerID` paid.
    func days(spaceID: String, from: String, to: String, payerID: String?) async throws -> DayList
    func history(spaceID: String, period: HistoryPeriod, cursor: String?) async throws -> HistoryPage
    func cycleDetail(spaceID: String, cycleID: String) async throws -> CycleDetail
    /// Open cycle, newest first.
    func topUps(spaceID: String) async throws -> [TopUp]
    /// Collector only. `draft.id` is the idempotency key.
    func recordTopUp(spaceID: String, draft: TopUpDraft) async throws -> TopUpResult
    func day(spaceID: String, date: String) async throws -> DaySummary
    func setAttendance(spaceID: String, date: String, memberID: String, present: Bool) async throws -> AttendanceResult
    /// Undo for delete, only while the cycle is open.
    func restoreExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult
}
