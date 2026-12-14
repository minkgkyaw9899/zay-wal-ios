#if DEBUG
import Foundation

/// In-memory stand-in until the server ships the ledger. Fake people and amounts only.
/// It mimics the server: the Fund and Advances are replayed from the top-ups and expenses recorded
/// since the last reset, in the order they were recorded (R-EXP-5, R-FUND-1 to 3, 6.2), shares use
/// person-days with the largest-remainder rule (7.1, 7.2), and every write answers with the new summary.
/// History before last month is invented (a stable pattern), so ranges, weeks, months and years have
/// something to group.
/// Test hooks, all by note text: `stale` refuses the first edit with a version conflict (as if someone
/// else edited it), `replay` creates the expense but loses the first reply (save again and still get one
/// expense, L9), `closed` refuses edit, delete and restore as a locked period (L7), `forbidden` refuses add
/// and edit like a Reader would get (L10). A date before last month, before the last reset or in the
/// future is refused.
actor FakeLedgerRepository: LedgerRepository {
    private struct Mate { let id: String; let name: String; let isMe: Bool }

    private let calendar: LedgerCalendar
    private let people = [
        Mate(id: "m-1", name: "Me", isMe: true),
        Mate(id: "m-2", name: "Aye", isMe: false),
        Mate(id: "m-3", name: "Ko Min", isMe: false),
        Mate(id: "m-4", name: "Hla", isMe: false),
    ]
    private let me = Person(id: "m-1", displayName: "Me")
    private var items: [Expense]
    private var topUpList: [TopUp]
    /// Day to the ids of members marked absent (everyone is present by default, 7.1).
    private var absent: [String: Set<String>]
    /// Ids of top-ups and expenses in the order they were recorded. The ledger replays in this order (R-FUND-3).
    private var recordOrder: [String]
    /// Entries recorded before this index belong to an earlier reset and no longer count (6.3).
    private var resetCut = 0
    private var lastReset: LedgerSummary.Reset?
    private var staleServed = false
    private var lostReplies: Set<String> = []

    init() {
        let calendar = LedgerCalendar(timeZoneIdentifier: "Asia/Yangon")
        let today = calendar.today()
        let lastMonth = calendar.firstOfMonth(adding: -1, to: today)
        let thisMonth = calendar.firstOfMonth(today)
        let me = Person(id: "m-1", displayName: "Me")
        func expense(_ amount: Int, _ date: String, _ note: String) -> Expense {
            Expense(
                id: UUID().uuidString.lowercased(), amount: amount, fundingSource: .fund, payer: me,
                date: date, note: note, createdBy: me, version: 1, deleted: false)
        }
        func topUps(_ date: String) -> [TopUp] {
            [("m-1", "Me"), ("m-2", "Aye"), ("m-3", "Ko Min"), ("m-4", "Hla")].map {
                TopUp(
                    id: UUID().uuidString.lowercased(), member: Person(id: $0.0, displayName: $0.1), amount: 25_000,
                    date: date, recordedBy: me)
            }
        }
        self.calendar = calendar
        let earlier = [expense(30_000, calendar.addingDays(7, to: lastMonth), "Rice and oil"),
                       expense(25_000, calendar.addingDays(8, to: lastMonth), "Vegetables"),
                       expense(12_500, calendar.addingDays(14, to: lastMonth), "Charcoal")]
        let recent = [expense(30_000, calendar.addingDays(-2, to: today), "Rice and oil"),
                      expense(45_000, calendar.addingDays(-1, to: today), "Chicken and veg"),
                      expense(12_500, calendar.addingDays(-1, to: today), "Charcoal"),
                      expense(8_000, today, "stale")]
        let firstTopUps = topUps(calendar.addingDays(4, to: lastMonth))
        let secondTopUps = topUps(thisMonth)
        items = earlier + recent
        topUpList = firstTopUps + secondTopUps
        absent = [calendar.addingDays(-1, to: today): ["m-4"]]
        recordOrder = firstTopUps.map(\.id) + earlier.map(\.id) + secondTopUps.map(\.id) + recent.map(\.id)
    }

    // MARK: Reads

    func summary(spaceID: String, month: String?) async throws -> LedgerSummary {
        try await delay()
        return try snapshot(month: month)
    }

    func members(spaceID: String, month: String?) async throws -> [Member] {
        try await delay()
        return try memberSummaries(month: month)
    }

    private func memberSummaries(month: String?) throws -> [Member] {
        let range = try monthRange(month, anyMonth: true)
        let counted = counted
        let shares = sharesOf(counted.expenses.reduce(0) { $0 + $1.amount }, from: shareStart, to: today)
        var monthTotal = 0
        var day = range.start
        while day <= min(range.end, today) {
            monthTotal += figures(day).spent
            day = calendar.addingDays(1, to: day)
        }
        let monthShares = sharesOf(monthTotal, from: range.start, to: range.end)
        return people.indices.map { index in
            let person = people[index]
            let paid = counted.topUps.filter { $0.member.id == person.id }.reduce(0) { $0 + $1.amount }
            return Member(
                id: person.id, displayName: person.name, role: person.isMe ? .owner : .editor,
                isMe: person.isMe,
                share: shares[index], paidIn: paid, balance: paid - shares[index], monthShare: monthShares[index])
        }
    }

    func expenses(spaceID: String, date: String) async throws -> [Expense] {
        try await delay()
        return live.filter { $0.date == date }
    }

    func topUps(spaceID: String) async throws -> [TopUp] {
        try await delay()
        let indexed = counted.topUps.enumerated().sorted { ($0.element.date, $0.offset) > ($1.element.date, $1.offset) }
        return indexed.map(\.element)
    }

    func day(spaceID: String, date: String) async throws -> DaySummary {
        try await delay()
        guard date <= today else { throw LedgerError.dateInFuture }
        return daySummary(date)
    }

    func days(spaceID: String, from: String, to: String, payerID: String?) async throws -> DayList {
        try await delay()
        let last = min(to, today)
        guard from <= last else { throw LedgerError.validation }
        var rows: [DayTotal] = []
        var day = from
        while day <= last {
            guard rows.count < 62 else { throw LedgerError.validation }
            let list = live.filter { $0.date == day && (payerID == nil || $0.payer.id == payerID) }
            rows.append(DayTotal(date: day, total: list.reduce(0) { $0 + $1.amount }, count: list.count))
            day = calendar.addingDays(1, to: day)
        }
        rows.reverse()
        return DayList(items: rows, total: rows.reduce(0) { $0 + $1.total })
    }

    /// Fake log: 45 lines, newest first, with one code this app does not know. Fake names only.
    func activity(spaceID: String, limit: Int, cursor: String?) async throws -> ActivityPage {
        try await delay()
        guard (1...50).contains(limit) else { throw LedgerError.validation }
        let codes = [
            "expense.create", "attendance.set", "topup.create", "expense.update", "expense.delete", "member.join", "space.create",
            "space.rename", "balance.reset", "future.thing", "request.create", "member.role_change"
        ]
        let names = ["Me", "Aye", "Ko Min", "Hla"]
        let now = Date.now
        let all = (0..<45).map { index in
            ActivityItem(
                id: "a-\(index)",
                actor: .init(id: "m-\(index % names.count + 1)", displayName: names[index % names.count]),
                action: ActivityAction(code: codes[index % codes.count]),
                at: now.addingTimeInterval(-Double(index) * 5_400))
        }
        let start = cursor.flatMap { Int($0) } ?? 0
        guard start >= 0, start < all.count else { throw LedgerError.validation }
        let end = min(start + limit, all.count)
        return ActivityPage(items: Array(all[start..<end]), nextCursor: end < all.count ? String(end) : nil)
    }

    /// Real entries from last month on, and an invented pattern before that (about three years).
    func history(spaceID: String, from: String, to: String, group: HistoryGroup, cursor: String?) async throws -> HistoryPage {
        try await delay()
        let last = min(to, today)
        guard from <= last, calendar.addingDays(1_100, to: from) >= last else { throw LedgerError.validation }
        struct Bucket { var start: String; var end: String; var spent = 0; var topUps = 0; var count = 0 }
        var buckets: [String: Bucket] = [:]
        var total = HistoryTotal(spent: 0, topUps: 0, expenseCount: 0)
        var spentSum = 0, topUpSum = 0, countSum = 0
        var day = from
        while day <= last {
            let (spent, count, topUp) = figures(day)
            let key: String
            switch group {
            case .week: key = calendar.monday(of: day)
            case .month: key = String(day.prefix(7))
            case .year: key = String(day.prefix(4))
            }
            var bucket = buckets[key] ?? Bucket(start: day, end: day)
            bucket.end = day
            bucket.spent += spent
            bucket.topUps += topUp
            bucket.count += count
            buckets[key] = bucket
            spentSum += spent
            topUpSum += topUp
            countSum += count
            day = calendar.addingDays(1, to: day)
        }
        total = HistoryTotal(spent: spentSum, topUps: topUpSum, expenseCount: countSum)
        let rows = buckets.map { key, bucket in
            HistoryRow(
                key: key, group: group.rawValue, startDate: bucket.start, endDate: bucket.end,
                spent: bucket.spent, topUps: bucket.topUps, expenseCount: bucket.count)
        }.sorted { $0.key > $1.key }
        let pageSize = 20
        let offset = cursor.flatMap(Int.init) ?? 0
        let page = Array(rows.dropFirst(offset).prefix(pageSize))
        let next = offset + pageSize < rows.count ? String(offset + pageSize) : nil
        let resets = lastReset.map { $0.date >= from && $0.date <= last ? [$0] : [] } ?? []
        return HistoryPage(items: page, nextCursor: next, total: total, resets: resets)
    }

    /// Real entries from last month on, an invented pattern before that.
    private func figures(_ day: String) -> (spent: Int, count: Int, topUp: Int) {
        guard day >= lastMonthStart else { return invented(day) }
        let list = live.filter { $0.date == day }
        return (list.reduce(0) { $0 + $1.amount }, list.count, topUpList.filter { $0.date == day }.reduce(0) { $0 + $1.amount })
    }

    /// A stable made-up day: spending on most days, a top-up of 100,000 on the first of each month.
    private func invented(_ day: String) -> (spent: Int, count: Int, topUp: Int) {
        let digits = day.filter(\.isNumber).compactMap { $0.wholeNumberValue }
        let seed = digits.enumerated().reduce(0) { $0 + ($1.offset + 1) * $1.element }
        let spent = seed % 5 == 0 ? 0 : (8_000 + (seed * 1_913) % 22_000) / 500 * 500
        let count = spent == 0 ? 0 : 1 + seed % 3
        return (spent, count, day.hasSuffix("-01") ? 100_000 : 0)
    }

    // MARK: Writes

    func recordTopUp(spaceID: String, draft: TopUpDraft) async throws -> TopUpResult {
        try await delay()
        let key = draft.id.uuidString.lowercased()
        if let existing = topUpList.first(where: { $0.id == key }) {
            guard existing.member.id == draft.memberID, existing.amount == draft.amount, existing.date == draft.date else {
                throw AuthError.conflict
            }
            return TopUpResult(topUp: existing, summary: try snapshot())
        }
        guard draft.amount > 0 else { throw LedgerError.validation }
        try checkWindow(draft.date)
        guard let member = people.first(where: { $0.id == draft.memberID }) else { throw LedgerError.notFound }
        let topUp = TopUp(
            id: key, member: Person(id: member.id, displayName: member.name), amount: draft.amount,
            date: draft.date, recordedBy: me)
        topUpList.append(topUp)
        recordOrder.append(key)
        return TopUpResult(topUp: topUp, summary: try snapshot())
    }

    func setAttendance(spaceID: String, date: String, memberID: String, present: Bool) async throws -> AttendanceResult {
        try await delay()
        try checkWindow(date)
        guard people.contains(where: { $0.id == memberID }) else { throw LedgerError.notFound }
        var set = absent[date] ?? []
        if present { set.remove(memberID) } else { set.insert(memberID) }
        absent[date] = set.isEmpty ? nil : set
        return AttendanceResult(day: daySummary(date), summary: try snapshot())
    }

    func addExpense(spaceID: String, draft: ExpenseDraft) async throws -> ExpenseResult {
        try await delay()
        let key = draft.id.uuidString.lowercased()
        if let existing = items.first(where: { $0.id == key }) {
            // Same id and body replays the first result. A different body is a conflict.
            guard matches(existing, draft) else { throw AuthError.conflict }
            return ExpenseResult(expense: existing, summary: try snapshot())
        }
        if draft.note == "forbidden" { throw LedgerError.forbidden }
        let payer = try validated(draft)
        let expense = Expense(
            id: key, amount: draft.amount, fundingSource: draft.fundingSource, payer: payer, date: draft.date,
            note: draft.note, createdBy: me, version: 1, deleted: false)
        items.append(expense)
        recordOrder.append(key)
        if draft.note == "replay", lostReplies.insert(key).inserted { throw AuthError.network }
        return ExpenseResult(expense: expense, summary: try snapshot())
    }

    func updateExpense(spaceID: String, id: String, version: Int, draft: ExpenseDraft) async throws -> ExpenseResult {
        try await delay()
        let index = try find(id, version: version)
        if items[index].note == "closed" || draft.note == "closed" { throw LedgerError.periodLocked }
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
        return ExpenseResult(expense: items[index], summary: try snapshot())
    }

    func deleteExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult {
        try await delay()
        let index = try find(id, version: version)
        if items[index].note == "closed" { throw LedgerError.periodLocked }
        bump(index) { $0 = copy($0, deleted: true) }
        return ExpenseResult(expense: items[index], summary: try snapshot())
    }

    func restoreExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult {
        try await delay()
        let index = try find(id, version: version)
        bump(index) { $0 = copy($0, deleted: false) }
        return ExpenseResult(expense: items[index], summary: try snapshot())
    }

    func resetBalance(spaceID: String, confirmName: String, note: String?) async throws -> LedgerSummary {
        try await delay()
        guard !confirmName.isEmpty else { throw LedgerError.validation }
        let now = try snapshot(month: nil)
        lastReset = .init(date: today, left: now.status.left, over: now.status.over, note: note)
        resetCut = recordOrder.count
        return try snapshot(month: nil)
    }

    // MARK: Server-side rules, mimicked

    private var live: [Expense] { items.filter { !$0.deleted } }

    private var today: String { calendar.today() }
    private var lastMonthStart: String { calendar.firstOfMonth(adding: -1, to: today) }
    /// The first day that accepts changes: last month's first, or the last reset if later (6.4).
    private var editableFrom: String { max(lastMonthStart, lastReset?.date ?? "") }
    private var shareStart: String { lastReset?.date ?? lastMonthStart }

    /// Entries that count towards the balance: recorded since the last reset.
    private var counted: (topUps: [TopUp], expenses: [Expense]) {
        let ids = Set(recordOrder.dropFirst(resetCut))
        return (topUpList.filter { ids.contains($0.id) }, live.filter { ids.contains($0.id) })
    }

    private func checkWindow(_ date: String) throws {
        if date > today { throw LedgerError.dateInFuture }
        if date < editableFrom { throw LedgerError.periodLocked }
    }

    /// The summary can be asked for this month and last month. Members for any past month (History month rows).
    private func monthRange(_ month: String?, anyMonth: Bool = false) throws -> (key: String, start: String, end: String) {
        let key = month ?? String(today.prefix(7))
        let recent = key == String(today.prefix(7)) || key == String(lastMonthStart.prefix(7))
        guard recent || (anyMonth && key.count == 7 && key <= String(today.prefix(7))) else { throw LedgerError.validation }
        let start = key + "-01"
        return (key, start, calendar.lastOfMonth(start))
    }

    private func validated(_ draft: ExpenseDraft) throws -> Person {
        guard draft.amount > 0 else { throw LedgerError.validation }
        try checkWindow(draft.date)
        let payerID = draft.payerID ?? "m-1"
        guard let payer = people.first(where: { $0.id == payerID }) else { throw LedgerError.notFound }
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
    private func snapshot(month: String? = nil) throws -> LedgerSummary {
        let range = try monthRange(month)
        enum Event { case topUp(Int), expense(Expense) }
        let topUpsByID = Dictionary(uniqueKeysWithValues: topUpList.map { ($0.id, $0) })
        let expensesByID = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0) })
        var events: [Event] = []
        for id in recordOrder.dropFirst(resetCut) {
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
        let counted = counted
        let available = counted.topUps.reduce(0) { $0 + $1.amount }
        let over = advances.reduce(0, +)
        let spent = counted.expenses.reduce(0) { $0 + $1.amount }
        let mine = try memberSummaries(month: month)[0]
        let inMonth = live.filter { $0.date >= range.start && $0.date <= range.end }
        let days = Dictionary(grouping: inMonth, by: \.date).map { date, list in
            DayTotal(date: date, total: list.reduce(0) { $0 + $1.amount }, count: list.count)
        }.sorted { $0.date > $1.date }
        let monthTopUps = topUpList.filter { $0.date >= range.start && $0.date <= range.end }.reduce(0) { $0 + $1.amount }
        return LedgerSummary(
            period: .init(month: range.key, startDate: range.start, endDate: range.end, editableFrom: editableFrom),
            status: .init(available: available, spent: spent, over: over, left: over > 0 ? 0 : fund),
            month: .init(spent: inMonth.reduce(0) { $0 + $1.amount }, topUps: monthTopUps),
            me: .init(yourCost: mine.share, paidIn: mine.paidIn, overBy: max(0, mine.share - mine.paidIn), credit: max(0, mine.paidIn - mine.share)),
            days: days, lastReset: lastReset)
    }

    /// Person-days (7.1): a member is present on every day up to today unless marked absent.
    private func personDays(from first: String, to last: String) -> [Int] {
        var days: [String] = []
        var day = first
        let last = min(last, today)
        while day <= last, days.count < 400 {
            days.append(day)
            day = calendar.addingDays(1, to: day)
        }
        return people.map { person in days.filter { !(absent[$0]?.contains(person.id) ?? false) }.count }
    }

    /// 7.2: `X x PD(m) / PD_total`, rounded down, leftover units to the largest remainders
    /// (ties by order). Shares sum exactly to the cost. Nobody present: equal split.
    private func sharesOf(_ total: Int, from first: String, to last: String) -> [Int] {
        let pd = personDays(from: first, to: last)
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
