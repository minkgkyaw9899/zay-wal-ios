import Foundation

/// View models depend on this protocol, never on the network. Every number in a reply
/// is the server's and wins over anything the client could work out.
protocol LedgerRepository: Sendable {
    /// The running balance and the chosen calendar month. `month` is "YYYY-MM", nil for the current month.
    func summary(spaceID: String, month: String?) async throws -> LedgerSummary
    /// Each member's position since the last reset, and their share of `month` (nil is the current month).
    func members(spaceID: String, month: String?) async throws -> [Member]
    /// One day's expenses, oldest first. `date` is "YYYY-MM-DD" in the Space timezone.
    func expenses(spaceID: String, date: String) async throws -> [Expense]
    /// `draft.id` is the idempotency key: a retry never creates a second expense.
    func addExpense(spaceID: String, draft: ExpenseDraft) async throws -> ExpenseResult
    func updateExpense(spaceID: String, id: String, version: Int, draft: ExpenseDraft) async throws -> ExpenseResult
    func deleteExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult
    /// One item per day from `from` to `to` (inclusive, at most 62 days), optionally only what `payerID` paid.
    func days(spaceID: String, from: String, to: String, payerID: String?) async throws -> DayList
    /// Rows for a date range, grouped by week, month or year. Also the range total and any resets inside it.
    func history(spaceID: String, from: String, to: String, group: HistoryGroup, cursor: String?) async throws -> HistoryPage
    /// Newest first, since the last reset.
    func topUps(spaceID: String) async throws -> [TopUp]
    /// Owner only. `draft.id` is the idempotency key.
    func recordTopUp(spaceID: String, draft: TopUpDraft) async throws -> TopUpResult
    func day(spaceID: String, date: String) async throws -> DaySummary
    func setAttendance(spaceID: String, date: String, memberID: String, present: Bool) async throws -> AttendanceResult
    /// Undo for delete, only while the date is inside the edit window.
    func restoreExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult
    /// Who did what kind of action, newest first, last 12 months. `limit` is 1 to 50. Readable by every member.
    func activity(spaceID: String, limit: Int, cursor: String?) async throws -> ActivityPage
    /// Owner only (6.3). `confirmName` must be the exact Space name.
    func resetBalance(spaceID: String, confirmName: String, note: String?) async throws -> LedgerSummary
}
