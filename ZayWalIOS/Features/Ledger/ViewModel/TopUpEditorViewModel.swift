import Foundation
import Observation

/// A collector records cash received from a member. The app records, no money moves (BUSINESS_LOGIC 7.6).
@Observable
final class TopUpEditorViewModel: Identifiable {
    var amountText = ""
    var memberID: String?
    var day: Date

    private(set) var isSaving = false
    private(set) var error: LedgerError?

    let currency: Currency
    let members: [Member]
    let dayRange: ClosedRange<Date>
    let calendar: LedgerCalendar
    var id: ObjectIdentifier { ObjectIdentifier(self) }

    private let space: SpaceSummary
    private let repository: any LedgerRepository
    /// Stays the same across retries so a lost reply never records the money twice.
    private var clientID = UUID()

    init(
        space: SpaceSummary, calendar: LedgerCalendar, period: LedgerSummary.Period,
        members: [Member], repository: any LedgerRepository
    ) {
        self.space = space
        self.calendar = calendar
        self.members = members
        self.repository = repository
        currency = space.currency
        let start = calendar.date(from: period.editableFrom) ?? .now
        let end = calendar.date(from: calendar.today()) ?? .now
        dayRange = min(start, end)...max(start, end)
        let today = calendar.date(from: calendar.today()) ?? .now
        day = min(max(today, min(start, end)), max(start, end))
        memberID = members.first(where: { !$0.isMe })?.id ?? members.first?.id
    }

    var amount: Int? { MoneyInput.parse(amountText, currency: currency) }
    var canSave: Bool { (amount ?? 0) > 0 && memberID != nil && !isSaving }

    func save() async -> TopUpResult? {
        guard let amount, amount > 0, let memberID, !isSaving else { return nil }
        isSaving = true
        defer { isSaving = false }
        let draft = TopUpDraft(id: clientID, memberID: memberID, amount: amount, date: calendar.day(from: day))
        do {
            let result = try await repository.recordTopUp(spaceID: space.id, draft: draft)
            error = nil
            return result
        } catch {
            self.error = LedgerError.from(error)
            if self.error == .idClash { clientID = UUID() }
            return nil
        }
    }
}
