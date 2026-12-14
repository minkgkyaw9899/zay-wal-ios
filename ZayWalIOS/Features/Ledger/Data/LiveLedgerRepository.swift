import Foundation

/// Follows `zaywal-docs/features/ledger/spec.md`. Unverified until the server ships it.
nonisolated struct LiveLedgerRepository: LedgerRepository {
    let client: AuthenticatedClient

    private struct Items<T: Decodable>: Decodable { let items: [T] }
    private struct CreateBody: Encodable {
        let id: String
        let amount: Int
        let fundingSource: FundingSource
        let payerId: String?
        let date: String
        let note: String?
    }
    private struct UpdateBody: Encodable {
        let version: Int
        let amount: Int
        let fundingSource: FundingSource
        let payerId: String?
        let date: String
        let note: String?
    }
    private struct TopUpBody: Encodable { let id: String; let memberId: String; let amount: Int; let date: String }
    private struct AttendanceBody: Encodable { let memberId: String; let present: Bool }
    private struct DayReply: Decodable { let day: DaySummary }
    private struct VersionBody: Encodable { let version: Int }
    private struct ResetBody: Encodable { let confirmName: String; let note: String? }

    func summary(spaceID: String, month: String?) async throws -> LedgerSummary {
        var path = try base(spaceID) + "/summary"
        if let month { path += "?month=\(try Self.monthQuery(month))" }
        let url = path
        return try await call { try await client.get(url) }
    }

    func members(spaceID: String, month: String?) async throws -> [Member] {
        var path = try base(spaceID) + "/members"
        if let month { path += "?month=\(try Self.monthQuery(month))" }
        let url = path
        let reply: Items<Member> = try await call { try await client.get(url) }
        return reply.items
    }

    func expenses(spaceID: String, date: String) async throws -> [Expense] {
        guard Self.isDay(date) else { throw LedgerError.validation }
        let path = try base(spaceID) + "/expenses?date=\(date)"
        let reply: Items<Expense> = try await call { try await client.get(path) }
        return reply.items
    }

    func addExpense(spaceID: String, draft: ExpenseDraft) async throws -> ExpenseResult {
        let path = try base(spaceID) + "/expenses"
        let body = CreateBody(
            id: draft.id.uuidString.lowercased(), amount: draft.amount, fundingSource: draft.fundingSource,
            payerId: draft.payerID, date: draft.date, note: draft.note)
        return try await call { try await client.send(path, body: body) }
    }

    func updateExpense(spaceID: String, id: String, version: Int, draft: ExpenseDraft) async throws -> ExpenseResult {
        let path = try base(spaceID) + "/expenses/\(try uuid(id))/update"
        let body = UpdateBody(
            version: version, amount: draft.amount, fundingSource: draft.fundingSource,
            payerId: draft.payerID, date: draft.date, note: draft.note)
        return try await call { try await client.send(path, body: body) }
    }

    func deleteExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult {
        let path = try base(spaceID) + "/expenses/\(try uuid(id))/delete"
        return try await call { try await client.send(path, body: VersionBody(version: version)) }
    }

    func restoreExpense(spaceID: String, id: String, version: Int) async throws -> ExpenseResult {
        let path = try base(spaceID) + "/expenses/\(try uuid(id))/restore"
        return try await call { try await client.send(path, body: VersionBody(version: version)) }
    }

    func days(spaceID: String, from: String, to: String, payerID: String?) async throws -> DayList {
        guard Self.isDay(from), Self.isDay(to) else { throw LedgerError.validation }
        var path = try base(spaceID) + "/days?from=\(from)&to=\(to)"
        if let payerID { path += "&payerId=\(try uuid(payerID))" }
        let url = path
        return try await call { try await client.get(url) }
    }

    func history(spaceID: String, from: String, to: String, group: HistoryGroup, cursor: String?) async throws -> HistoryPage {
        guard Self.isDay(from), Self.isDay(to) else { throw LedgerError.validation }
        var path = try base(spaceID) + "/history?from=\(from)&to=\(to)&group=\(group.rawValue)"
        if let cursor {
            // The cursor is opaque. Encode it so it cannot change the query.
            let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
            guard let encoded = cursor.addingPercentEncoding(withAllowedCharacters: allowed) else { throw LedgerError.validation }
            path += "&cursor=\(encoded)"
        }
        let url = path
        return try await call { try await client.get(url) }
    }

    func activity(spaceID: String, limit: Int, cursor: String?) async throws -> ActivityPage {
        guard (1...50).contains(limit) else { throw LedgerError.validation }
        var path = try base(spaceID) + "/activity?limit=\(limit)"
        if let cursor {
            // The cursor is opaque. Encode it so it cannot change the query.
            let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~")
            guard let encoded = cursor.addingPercentEncoding(withAllowedCharacters: allowed) else { throw LedgerError.validation }
            path += "&cursor=\(encoded)"
        }
        let url = path
        return try await call { try await client.get(url) }
    }

    func resetBalance(spaceID: String, confirmName: String, note: String?) async throws -> LedgerSummary {
        let path = try base(spaceID) + "/reset"
        struct Reply: Decodable { let summary: LedgerSummary }
        let reply: Reply = try await call { try await client.send(path, body: ResetBody(confirmName: confirmName, note: note)) }
        return reply.summary
    }

    func topUps(spaceID: String) async throws -> [TopUp] {
        let path = try base(spaceID) + "/topups"
        let reply: Items<TopUp> = try await call { try await client.get(path) }
        return reply.items
    }

    func recordTopUp(spaceID: String, draft: TopUpDraft) async throws -> TopUpResult {
        let path = try base(spaceID) + "/topups"
        let body = TopUpBody(
            id: draft.id.uuidString.lowercased(), memberId: try uuid(draft.memberID), amount: draft.amount, date: draft.date)
        return try await call { try await client.send(path, body: body) }
    }

    func day(spaceID: String, date: String) async throws -> DaySummary {
        guard Self.isDay(date) else { throw LedgerError.validation }
        let path = try base(spaceID) + "/days/\(date)"
        let reply: DayReply = try await call { try await client.get(path) }
        return reply.day
    }

    func setAttendance(spaceID: String, date: String, memberID: String, present: Bool) async throws -> AttendanceResult {
        guard Self.isDay(date) else { throw LedgerError.validation }
        let path = try base(spaceID) + "/days/\(date)/attendance"
        let body = AttendanceBody(memberId: try uuid(memberID), present: present)
        return try await call { try await client.send(path, body: body) }
    }

    private func base(_ spaceID: String) throws -> String { "v1/spaces/\(try uuid(spaceID))" }

    /// Path ids must be UUIDs, so nothing else can reach the URL.
    private func uuid(_ value: String) throws -> String {
        guard let id = UUID(uuidString: value)?.uuidString.lowercased() else { throw LedgerError.notFound }
        return id
    }

    /// "YYYY-MM" only, so nothing else can reach the query.
    private static func monthQuery(_ value: String) throws -> String {
        guard value.count == 7, isDay(value + "-01") else { throw LedgerError.validation }
        return value
    }

    private static func isDay(_ value: String) -> Bool {
        guard value.count == 10, value.enumerated().allSatisfy({ index, character in
            index == 4 || index == 7 ? character == "-" : character.isASCII && character.isNumber
        }) else { return false }
        let parts = value.split(separator: "-").compactMap { Int($0) }
        return parts.count == 3 && (1...12).contains(parts[1]) && (1...31).contains(parts[2])
    }

    private func call<T>(_ operation: () async throws -> T) async throws -> T {
        do { return try await operation() } catch { throw LedgerError.from(error) }
    }
}
