import Foundation
import Observation

/// Add or edit one expense. Defaults are FUND, shared, today, me as payer (3 taps to save).
@Observable
final class ExpenseEditorViewModel {
    enum Mode {
        case add(day: String)
        case edit(Expense)
    }

    var amountText = ""
    private(set) var fundingSource: FundingSource = .fund
    var payerID: String?
    var day: Date
    var note = ""

    private(set) var isSaving = false
    private(set) var error: LedgerError?
    /// After a version conflict: what is on the server now.
    private(set) var latest: Expense?

    let currency: Currency
    let members: [Member]
    let dayRange: ClosedRange<Date>
    let calendar: LedgerCalendar
    let isEditing: Bool
    static let noteLimit = 200

    private let mode: Mode
    private let space: SpaceSummary
    private let repository: any LedgerRepository
    /// Stays the same across retries so a lost reply never creates two expenses.
    private var clientID = UUID()
    private var baseVersion = 0

    init(
        mode: Mode, space: SpaceSummary, calendar: LedgerCalendar, period: LedgerSummary.Period,
        members: [Member], repository: any LedgerRepository
    ) {
        self.mode = mode
        self.space = space
        self.calendar = calendar
        self.members = members
        self.repository = repository
        currency = space.currency
        day = .now
        let start = calendar.date(from: period.editableFrom) ?? .now
        let end = calendar.date(from: calendar.today()) ?? .now
        dayRange = min(start, end)...max(start, end)
        switch mode {
        case .add(let initialDay):
            isEditing = false
            let initial = calendar.date(from: initialDay) ?? .now
            day = min(max(initial, dayRange.lowerBound), dayRange.upperBound)
            payerID = members.first(where: \.isMe)?.id
            keepPayerValid()
        case .edit(let expense):
            isEditing = true
            fill(from: expense)
        }
    }

    var amount: Int? { MoneyInput.parse(amountText, currency: currency) }
    var canSave: Bool { (amount ?? 0) > 0 && !isSaving }
    var meID: String? { members.first(where: \.isMe)?.id }
    /// A FUND expense needs a collector as payer (R-EXP-2).
    var collectors: [Member] { members.filter(\.isCollector) }
    var payerMustBeCollector: Bool { fundingSource == .fund }
    var payerChoices: [Member] { payerMustBeCollector ? collectors : members }

    /// Quick pick for a day that was forgotten: 0 is today, -1 is yesterday (kept inside the edit window, 6.4).
    func chooseDay(daysFromToday offset: Int) {
        let target = calendar.date(from: calendar.addingDays(offset, to: calendar.today())) ?? .now
        day = min(max(target, dayRange.lowerBound), dayRange.upperBound)
    }

    func isDay(daysFromToday offset: Int) -> Bool {
        calendar.day(from: day) == calendar.addingDays(offset, to: calendar.today())
    }

    func chooseFunding(_ source: FundingSource) {
        fundingSource = source
        // Own pocket: the Advance belongs to the payer, so start from me, not the collector picked for FUND.
        if source == .personal { payerID = meID } else { keepPayerValid() }
    }

    /// If I am not a collector, pick the first collector so the default still saves.
    private func keepPayerValid() {
        guard payerMustBeCollector, !collectors.isEmpty else { return }
        if !collectors.contains(where: { $0.id == payerID }) { payerID = collectors[0].id }
    }

    private func fill(from expense: Expense) {
        amountText = MoneyFormatter.plain(expense.amount, currency: currency, locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: ",", with: "")
        fundingSource = expense.fundingSource
        payerID = expense.payer.id
        day = calendar.date(from: expense.date) ?? .now
        note = expense.note ?? ""
        baseVersion = expense.version
    }

    private var draft: ExpenseDraft? {
        guard let amount, amount > 0 else { return nil }
        let trimmed = String(note.trimmingCharacters(in: .whitespacesAndNewlines).prefix(Self.noteLimit))
        return ExpenseDraft(
            id: clientID, amount: amount, fundingSource: fundingSource,
            payerID: payerID, date: calendar.day(from: day),
            note: trimmed.isEmpty ? nil : trimmed)
    }

    /// Returns the server's result, or nil with `error` set.
    func save() async -> ExpenseResult? {
        guard let draft, !isSaving else { return nil }
        isSaving = true
        defer { isSaving = false }
        do {
            let result: ExpenseResult
            switch mode {
            case .add:
                result = try await repository.addExpense(spaceID: space.id, draft: draft)
            case .edit(let original):
                result = try await repository.updateExpense(
                    spaceID: space.id, id: original.id, version: baseVersion, draft: draft)
            }
            error = nil
            return result
        } catch {
            self.error = LedgerError.from(error)
            if self.error == .versionConflict { await loadLatest() }
            // A definite refusal created nothing, so the next save may use a fresh key.
            if self.error == .idClash { clientID = UUID() }
            return nil
        }
    }

    private func loadLatest() async {
        guard case .edit(let original) = mode else { return }
        let list = try? await repository.expenses(spaceID: space.id, date: original.date)
        latest = list?.first { $0.id == original.id }
    }

    /// Drop my changes and show what the server has.
    func useLatest() {
        guard let latest else { return }
        fill(from: latest)
        self.latest = nil
        error = nil
    }

    /// Keep my changes and save over the latest version, after the user saw it.
    func keepMine() {
        guard let latest else { return }
        baseVersion = latest.version
        self.latest = nil
        error = nil
    }
}

extension ExpenseEditorViewModel: Identifiable {
    /// Lets a sheet present one editor at a time.
    var id: ObjectIdentifier { ObjectIdentifier(self) }
}
