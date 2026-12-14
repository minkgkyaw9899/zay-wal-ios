#if DEBUG
import Foundation

/// In-memory stand-in until the server ships the ledger. Fake people and amounts only.
/// It mimics the server: the Fund and Advances are replayed from all top-ups and expenses in time
/// order (R-EXP-5, R-FUND-1 to 3), cycle shares use person-days with the largest-remainder rule
/// (7.1, 7.2), and every write answers with the new cycle numbers.
/// Test hooks, all by note text: `stale` refuses the first edit with a version conflict (as if someone
/// else edited it), `replay` creates the expense but loses the first reply (save again and still get one
/// expense, L9), `closed` refuses edit, delete and restore as a closed cycle (L7), `forbidden` refuses add
/// and edit like a Viewer would get (L10). An expense dated outside the cycle is refused.
actor FakeLedgerRepository: LedgerRepository {
    private struct Mate { let id: String; let name: String; let isCollector: Bool; let isMe: Bool }

    private let calendar: LedgerCalendar
    private let people = [
        Mate(id: "m-1", name: "Me", isCollector: true, isMe: true),
        Mate(id: "m-2", name: "Aye", isCollector: false, isMe: false),
        Mate(id: "m-3", name: "Ko Min", isCollector: false, isMe: false),
        Mate(id: "m-4", name: "Hla", isCollector: false, isMe: false),
    ]
    private let me = Person(id: "m-1", displayName: "Me")
    private var startDate: String
    private var endDate: String
    private var items: [Expense]
    private var topUpList: [TopUp]
    /// Day to the ids of members marked absent (everyone is present by default, 7.1).
    private var absent: [String: Set<String>]
    /// Ids of top-ups and expenses in the order they were recorded. The ledger replays in this order (R-FUND-3).
    private var recordOrder: [String]
    private var staleServed = false
    private var lostReplies: Set<String> = []

    init() {
        let calendar = LedgerCalendar(timeZoneIdentifier: "Asia/Yangon")
        let today = calendar.today()
        let me = Person(id: "m-1", displayName: "Me")
        func seed(_ amount: Int, _ day: Int, _ note: String) -> Expense {
            Expense(
                id: UUID().uuidString.lowercased(), amount: amount, fundingSource: .fund, payer: me,
                date: calendar.addingDays(day, to: today), note: note, createdBy: me, version: 1, deleted: false)
        }
        self.calendar = calendar
        startDate = calendar.addingDays(-3, to: today)
        endDate = calendar.addingDays(3, to: today)
        items = [seed(30_000, -2, "Rice and oil"), seed(45_000, -1, "Chicken and veg"),
                 seed(12_500, -1, "Charcoal"), seed(8_000, 0, "stale")]
        topUpList = [("m-1", "Me"), ("m-2", "Aye"), ("m-3", "Ko Min"), ("m-4", "Hla")].map {
            TopUp(
                id: UUID().uuidString.lowercased(), member: Person(id: $0.0, displayName: $0.1), amount: 25_000,
                date: calendar.addingDays(-3, to: today), recordedBy: me)
        }
        absent = [calendar.addingDays(-1, to: today): ["m-4"]]
        recordOrder = topUpList.map(\.id) + items.map(\.id)
    }

    // MARK: Reads

    func cycle(spaceID: String) async throws -> CycleSnapshot {
        try await delay()
        return snapshot()
    }

    func members(spaceID: String) async throws -> [Member] {
        try await delay()
        return memberSummaries()
    }

    private func memberSummaries() -> [Member] {
        let shares = cycleShares(live.reduce(0) { $0 + $1.amount })
        return people.indices.map { index in
            let person = people[index]
            let paid = paidIn(person.id)
            return Member(
                id: person.id, displayName: person.name, role: person.isMe ? .owner : .editor,
                isCollector: person.isCollector, isMe: person.isMe,
                share: shares[index], paidIn: paid, balance: paid - shares[index])
        }
    }

    func expenses(spaceID: String, date: String) async throws -> [Expense] {
        try await delay()
        return live.filter { $0.date == date }
    }

    func topUps(spaceID: String) async throws -> [TopUp] {
        try await delay()
        let indexed = topUpList.enumerated().sorted { ($0.element.date, $0.offset) > ($1.element.date, $1.offset) }
        return indexed.map(\.element)
    }

    func day(spaceID: String, date: String) async throws -> DaySummary {
        try await delay()
        guard inCycle(date) else { throw LedgerError.dateOutOfCycle }
        return daySummary(date)
    }

    func days(spaceID: String, from: String, to: String, payerID: String?) async throws -> DayList {
        try await delay()
        guard from <= to, inCycle(from), inCycle(to) else { throw LedgerError.validation }
        var rows: [DayTotal] = []
        var day = from
        while day <= to, rows.count < 62 {
            let list = live.filter { $0.date == day && (payerID == nil || $0.payer.id == payerID) }
            rows.append(DayTotal(date: day, total: list.reduce(0) { $0 + $1.amount }, count: list.count))
            day = calendar.addingDays(1, to: day)
        }
        rows.reverse()
        return DayList(items: rows, total: rows.reduce(0) { $0 + $1.total })
    }

    /// Fake history: the live open cycle plus 60 invented closed cycles (about 14 months), so months and
    /// years have something to group. Month and year rows group cycles by their end date, a simplification
    /// of "by expense date" (R-HIST-1) that is fine for a fake.
    func history(spaceID: String, period: HistoryPeriod, cursor: String?) async throws -> HistoryPage {
        try await delay()
        let cycles = cycleRows()
        let rows: [HistoryRow]
        switch period {
        case .cycle:
            rows = cycles
        case .month, .year:
            let length = period == .month ? 7 : 4
            let groups = Dictionary(grouping: cycles) { String($0.endDate.prefix(length)) }
            rows = groups.map { key, list in
                HistoryRow(
                    key: key, period: period.rawValue, startDate: list.map(\.startDate).min() ?? key,
                    endDate: list.map(\.endDate).max() ?? key, spent: list.reduce(0) { $0 + $1.spent },
                    topUps: list.reduce(0) { $0 + $1.topUps }, expenseCount: list.reduce(0) { $0 + $1.expenseCount },
                    state: nil, over: nil, left: nil)
            }.sorted { $0.key > $1.key }
        }
        let pageSize = 20
        let offset = cursor.flatMap(Int.init) ?? 0
        let page = Array(rows.dropFirst(offset).prefix(pageSize))
        let next = offset + pageSize < rows.count ? String(offset + pageSize) : nil
        return HistoryPage(items: page, nextCursor: next)
    }

    func cycleDetail(spaceID: String, cycleID: String) async throws -> CycleDetail {
        try await delay()
        if cycleID == "c-1" {
            let now = snapshot()
            return CycleDetail(cycle: now.cycle, status: now.status, members: memberSummaries())
        }
        guard let row = cycleRows().first(where: { $0.key == cycleID }) else { throw LedgerError.notFound }
        let shares = largestRemainder(row.spent, weights: people.map { _ in 1 })
        let paid = largestRemainder(row.topUps, weights: people.map { _ in 1 })
        let members = people.indices.map {
            Member(
                id: people[$0].id, displayName: people[$0].name, role: people[$0].isMe ? .owner : .editor,
                isCollector: people[$0].isCollector, isMe: people[$0].isMe,
                share: shares[$0], paidIn: paid[$0], balance: paid[$0] - shares[$0])
        }
        return CycleDetail(
            cycle: .init(id: row.key, startDate: row.startDate, endDate: row.endDate, state: "closed"),
            status: .init(available: row.topUps, spent: row.spent, over: row.over ?? 0, left: row.left ?? 0),
            members: members)
    }

    private func cycleRows() -> [HistoryRow] {
        let now = snapshot()
        var rows = [HistoryRow(
            key: "c-1", period: "cycle", startDate: startDate, endDate: endDate, spent: now.status.spent,
            topUps: now.status.available, expenseCount: live.count, state: "open", over: now.status.over, left: now.status.left)]
        for i in 1...60 {
            let end = calendar.addingDays(-1 - 7 * (i - 1), to: startDate)
            let spent = (60_000 + (i * 7_919 * 13) % 70_000) / 50 * 50
            let topUps = i % 3 == 0 ? 125_000 : 100_000
            rows.append(HistoryRow(
                key: "h-\(i)", period: "cycle", startDate: calendar.addingDays(-6, to: end), endDate: end,
                spent: spent, topUps: topUps, expenseCount: 8 + (i * 5) % 12, state: "closed",
                over: max(0, spent - topUps), left: max(0, topUps - spent)))
        }
        return rows
    }

    // MARK: Writes

    func recordTopUp(spaceID: String, draft: TopUpDraft) async throws -> TopUpResult {
        try await delay()
        let key = draft.id.uuidString.lowercased()
        if let existing = topUpList.first(where: { $0.id == key }) {
            guard existing.member.id == draft.memberID, existing.amount == draft.amount, existing.date == draft.date else {
                throw AuthError.conflict
            }
            return TopUpResult(topUp: existing, cycle: snapshot())
        }
        guard draft.amount > 0 else { throw LedgerError.validation }
        guard inCycle(draft.date) else { throw LedgerError.dateOutOfCycle }
        guard let member = people.first(where: { $0.id == draft.memberID }) else { throw LedgerError.notFound }
        let topUp = TopUp(
            id: key, member: Person(id: member.id, displayName: member.name), amount: draft.amount,
            date: draft.date, recordedBy: me)
        topUpList.append(topUp)
        recordOrder.append(key)
        return TopUpResult(topUp: topUp, cycle: snapshot())
    }

    func setAttendance(spaceID: String, date: String, memberID: String, present: Bool) async throws -> AttendanceResult {
        try await delay()
        guard inCycle(date) else { throw LedgerError.dateOutOfCycle }
        guard people.contains(where: { $0.id == memberID }) else { throw LedgerError.notFound }
        var set = absent[date] ?? []
        if present { set.remove(memberID) } else { set.insert(memberID) }
        absent[date] = set.isEmpty ? nil : set
        return AttendanceResult(day: daySummary(date), cycle: snapshot())
    }

    func addExpense(spaceID: String, draft: ExpenseDraft) async throws -> ExpenseResult {
        try await delay()
        let key = draft.id.uuidString.lowercased()
        if let existing = items.first(where: { $0.id == key }) {
            // Same id and body replays the first result. A different body is a conflict.
            guard matches(existing, draft) else { throw AuthError.conflict }
            return ExpenseResult(expense: existing, cycle: snapshot())
        }
        if draft.note == "forbidden" { throw LedgerError.forbidden }
        let payer = try validated(draft)
        let expense = Expense(
            id: key, amount: draft.amount, fundingSource: draft.fundingSource, payer: payer, date: draft.date,
            note: draft.note, createdBy: me, version: 1, deleted: false)
        items.append(expense)
        recordOrder.append(key)
        if draft.note == "replay", lostReplies.insert(key).inserted { throw AuthError.network }
        return ExpenseResult(expense: expense, cycle: snapshot())
    }

    func updateExpense(spaceID: String, id: String, version: Int, draft: ExpenseDraft) async throws -> ExpenseResult {
        try await delay()
        let index = try find(id, version: version)
        if items[index].note == "closed" || draft.note == "closed" { throw LedgerError.cycleClosed }
        if draft.note == "forbidden" { throw LedgerError.forbidden }
        if items[index].note == "stale", !staleServed {
            staleServed = true
            bump(index) { $0 = copy($0, amount: $0.amount + 1_000) }
            throw LedgerError.versionConflict
        }
        let payer = try validated(draft)
        bump(index) {
            $0 = Expense(
                id: $0.id, amount: draft.amount, fundingSource: draft.fundingSource, payer: payer, date: draft.date,
                note: draft.note, createdBy: $0.createdBy, version: $0.version, deleted: false)
        }
        return ExpenseResult(expense: items[index], cycle: snapshot())
    }

    func deleteExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult {
        try await delay()
        let index = try find(id, version: version)
        if items[index].note == "closed" { throw LedgerError.cycleClosed }
        bump(index) { $0 = copy($0, deleted: true) }
        return ExpenseResult(expense: items[index], cycle: snapshot())
    }

    func restoreExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult {
        try await delay()
        let index = try find(id, version: version)
        bump(index) { $0 = copy($0, deleted: false) }
        return ExpenseResult(expense: items[index], cycle: snapshot())
    }

    // MARK: Server-side rules, mimicked

    private var live: [Expense] { items.filter { !$0.deleted } }

    private func inCycle(_ date: String) -> Bool { date >= startDate && date <= endDate }

    private func paidIn(_ memberID: String) -> Int {
        topUpList.filter { $0.member.id == memberID }.reduce(0) { $0 + $1.amount }
    }

    private func validated(_ draft: ExpenseDraft) throws -> Person {
        guard draft.amount > 0 else { throw LedgerError.validation }
        guard inCycle(draft.date) else { throw LedgerError.dateOutOfCycle }
        let payerID = draft.payerID ?? "m-1"
        guard let payer = people.first(where: { $0.id == payerID }) else { throw LedgerError.notFound }
        if draft.fundingSource == .fund, !payer.isCollector { throw LedgerError.collectorRequired }
        return Person(id: payer.id, displayName: payer.name)
    }

    private func find(_ id: String, version: Int) throws -> Int {
        guard let index = items.firstIndex(where: { $0.id == id }) else { throw LedgerError.notFound }
        guard items[index].version == version else { throw LedgerError.versionConflict }
        return index
    }

    private func bump(_ index: Int, _ change: (inout Expense) -> Void) {
        var expense = items[index]
        change(&expense)
        items[index] = copy(expense, version: expense.version + 1)
    }

    private func copy(_ e: Expense, amount: Int? = nil, deleted: Bool? = nil, version: Int? = nil) -> Expense {
        Expense(
            id: e.id, amount: amount ?? e.amount, fundingSource: e.fundingSource, payer: e.payer, date: e.date,
            note: e.note, createdBy: e.createdBy, version: version ?? e.version, deleted: deleted ?? e.deleted)
    }

    private func matches(_ e: Expense, _ d: ExpenseDraft) -> Bool {
        e.amount == d.amount && e.fundingSource == d.fundingSource && e.date == d.date
            && e.note == d.note && e.payer.id == (d.payerID ?? "m-1")
    }

    /// Replays top-ups and expenses in the order they were recorded, so a top-up repays the Advances
    /// outstanding when it is recorded, even if it is dated earlier.
    /// Top-up: repays Advances oldest first, the rest goes to the Fund (R-FUND-3).
    /// FUND expense: takes from the Fund, the shortfall becomes an Advance (R-FUND-1).
    /// PERSONAL expense: an Advance of the full amount (R-FUND-2).
    private func snapshot() -> CycleSnapshot {
        enum Event { case topUp(Int), expense(Expense) }
        let topUpsByID = Dictionary(uniqueKeysWithValues: topUpList.map { ($0.id, $0) })
        let expensesByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        var events: [Event] = []
        for id in recordOrder {
            if let topUp = topUpsByID[id] {
                events.append(.topUp(topUp.amount))
            } else if let expense = expensesByID[id], !expense.deleted {
                events.append(.expense(expense))
            }
        }

        var fund = 0
        var advances: [Int] = []
        for event in events {
            switch event {
            case .topUp(let amount):
                var remaining = amount
                for index in advances.indices where remaining > 0 {
                    let repay = min(remaining, advances[index])
                    advances[index] -= repay
                    remaining -= repay
                }
                advances.removeAll { $0 == 0 }
                fund += remaining
            case .expense(let expense):
                switch expense.fundingSource {
                case .fund:
                    let fromFund = min(expense.amount, fund)
                    fund -= fromFund
                    if expense.amount > fromFund { advances.append(expense.amount - fromFund) }
                case .personal:
                    advances.append(expense.amount)
                }
            }
        }
        let available = topUpList.reduce(0) { $0 + $1.amount }
        let over = advances.reduce(0, +)
        let spent = live.reduce(0) { $0 + $1.amount }
        let mineShare = cycleShares(spent)[0]
        let mineIn = paidIn("m-1")
        let days = Dictionary(grouping: live, by: \.date).map { date, list in
            DayTotal(date: date, total: list.reduce(0) { $0 + $1.amount }, count: list.count)
        }.sorted { $0.date > $1.date }
        return CycleSnapshot(
            cycle: .init(id: "c-1", startDate: startDate, endDate: endDate, state: "open"),
            status: .init(available: available, spent: spent, over: over, left: over > 0 ? 0 : fund),
            me: .init(yourCost: mineShare, paidIn: mineIn, overBy: max(0, mineShare - mineIn), credit: max(0, mineIn - mineShare)),
            days: days)
    }

    /// Person-days (7.1): a member is present on every day up to today unless marked absent.
    private func personDays() -> [Int] {
        var days: [String] = []
        var day = startDate
        let last = min(endDate, calendar.today())
        while day <= last, days.count < 31 {
            days.append(day)
            day = calendar.addingDays(1, to: day)
        }
        return people.map { person in days.filter { !(absent[$0]?.contains(person.id) ?? false) }.count }
    }

    /// 7.2: `X x PD(m) / PD_total`, rounded down, leftover units to the largest remainders
    /// (ties by order). Shares sum exactly to the cost. Nobody present: equal split.
    private func cycleShares(_ total: Int) -> [Int] {
        let pd = personDays()
        let pdTotal = pd.reduce(0, +)
        guard pdTotal > 0 else { return largestRemainder(total, weights: people.map { _ in 1 }) }
        return largestRemainder(total, weights: pd)
    }

    private func largestRemainder(_ total: Int, weights: [Int]) -> [Int] {
        let sum = weights.reduce(0, +)
        guard sum > 0 else { return weights.map { _ in 0 } }
        var shares = weights.map { total * $0 / sum }
        var leftover = total - shares.reduce(0, +)
        let order = weights.indices.sorted { (total * weights[$0] % sum, -$0) > (total * weights[$1] % sum, -$1) }
        for index in order where leftover > 0 {
            shares[index] += 1
            leftover -= 1
        }
        return shares
    }

    private func daySummary(_ date: String) -> DaySummary {
        let total = live.filter { $0.date == date }.reduce(0) { $0 + $1.amount }
        let presence = people.map { !(absent[date]?.contains($0.id) ?? false) }
        let shares = largestRemainder(total, weights: presence.map { $0 ? 1 : 0 })
        let count = presence.filter { $0 }.count
        let entries = people.indices.map {
            DaySummary.Entry(
                id: people[$0].id, displayName: people[$0].name, isMe: people[$0].isMe,
                present: presence[$0], share: shares[$0])
        }
        return DaySummary(
            date: date, total: total, presentCount: count, perPerson: count > 0 ? shares.max() ?? 0 : 0, members: entries)
    }

    private func delay() async throws { try await Task.sleep(for: .milliseconds(250)) }
}
#endif
