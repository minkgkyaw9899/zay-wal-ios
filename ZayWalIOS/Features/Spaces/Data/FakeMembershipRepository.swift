#if DEBUG
import Foundation

/// In-memory stand-in until the server ships Slice 4. Fake people only (no real household data).
/// It mimics the server rules: removal needs a strict majority of voters and an Owner rejection blocks it
/// (9.2), deleting a Space needs every other member (10.2), an ownership transfer needs the target (10.3),
/// the Owner's role is locked (R-ROLE-5).
/// Fake only: every time the open list is loaded, one more member votes Approve on requests that I started,
/// so a whole flow can be seen without a second device. A Space with 4 or more members starts with an open
/// removal request from Aye about Hla. Delete hook: a Space named "Sunrise House" is blocked for all four reasons, any other Space may be deleted.
actor FakeMembershipRepository: MembershipRepository {
    private struct Person {
        var id: String
        var name: String
        var role: SpaceRole
        var isMe: Bool
    }

    private struct Req {
        var id: String
        var type: RequestType
        var status: RequestStatus
        var requesterID: String
        var targetID: String?
        var created: Date
        var expires: Date
        var approvers: [String]
        var rejecters: [String]
        var reason: String?
        var targetExpenseID: String?
    }

    private struct State {
        var name: String
        var people: [Person]
        var requests: [Req]
        var deleted = false
    }

    private var states: [String: State] = [:]

    // MARK: Reads

    func deleteCheck(space: SpaceSummary) async throws -> DeleteCheck {
        try await delay()
        let state = try current(space)
        guard myRole(state) == .owner else { throw SpaceError.forbidden }
        let reasons: [DeleteBlockReason] = state.name == "Sunrise House"
            ? [.openDues, .outstandingAdvances, .fundNotZero, .recentActivity] : []
        return DeleteCheck(allowed: reasons.isEmpty, reasons: reasons)
    }

    func leave(space: SpaceSummary) async throws {
        try await delay()
        let state = try current(space)
        if myRole(state) == .owner { throw SpaceError.ownerMustTransfer }
        states[space.id]?.deleted = true
    }

    func members(space: SpaceSummary) async throws -> [SpaceMember] {
        try await delay()
        let state = try current(space)
        return state.people.map(member)
    }

    func requests(space: SpaceSummary, open: Bool) async throws -> [SpaceRequest] {
        try await delay()
        var state = try current(space)
        expire(&state)
        if open { simulateVote(&state) }
        states[space.id] = state
        let me = state.people.first(where: \.isMe)?.id
        let wanted = state.requests.filter { ($0.status == .open) == open }
        return wanted.sorted { $0.created > $1.created }.map { render($0, in: state, me: me) }
    }

    // MARK: Writes

    func rename(space: SpaceSummary, name: String) async throws -> SpaceSummary {
        try await delay()
        var state = try current(space)
        guard myRole(state) == .owner else { throw SpaceError.forbidden }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...60).contains(trimmed.count) else { throw AuthError.validationFailed }
        state.name = trimmed
        states[space.id] = state
        return SpaceSummary(
            id: space.id, name: trimmed, currency: space.currency, timezone: space.timezone,
            role: myRole(state) ?? space.role, memberCount: state.people.count)
    }

    func setRole(space: SpaceSummary, memberID: String, role: SpaceRole) async throws -> SpaceMember {
        try await delay()
        var state = try current(space)
        guard let index = state.people.firstIndex(where: { $0.id == memberID }) else { throw SpaceError.memberNotFound }
        let target = state.people[index]
        guard role != .owner, target.role != .owner else { throw SpaceError.ownerRoleLocked }
        if target.isMe {
            // Lowering your own role needs no approval. Raising it is never allowed.
            guard target.role == .editor, role == .viewer else { throw SpaceError.forbidden }
        } else {
            guard myRole(state) == .owner else { throw SpaceError.forbidden }
        }
        state.people[index].role = role
        states[space.id] = state
        return member(state.people[index])
    }

    func createRequest(
        space: SpaceSummary, id: UUID, type: RequestType, targetMemberID: String?, confirmName: String?,
        targetExpenseID: String?, version: Int?
    ) async throws -> SpaceRequest {
        try await delay()
        var state = try current(space)
        expire(&state)
        let key = id.uuidString.lowercased()
        let me = state.people.first(where: \.isMe)
        guard let me else { throw SpaceError.notFound }
        if let existing = state.requests.first(where: { $0.id == key }) { return render(existing, in: state, me: me.id) }
        let others = state.people.filter { !$0.isMe }
        var request = Req(
            id: key, type: type, status: .open, requesterID: me.id, targetID: targetMemberID, created: .now,
            expires: .now.addingTimeInterval(type == .removal ? 172_800 : 604_800), approvers: [], rejecters: [], reason: nil)
        switch type {
        case .removal:
            guard me.role != .viewer else { throw SpaceError.forbidden }
            guard let targetMemberID, targetMemberID != me.id, state.people.contains(where: { $0.id == targetMemberID }) else {
                throw AuthError.validationFailed
            }
            guard !state.requests.contains(where: { $0.type == .removal && $0.status == .open && $0.targetID == targetMemberID }) else { throw SpaceError.requestExists }
            request.approvers = [me.id]
        case .deleteSpace:
            guard me.role == .owner else { throw SpaceError.forbidden }
            guard confirmName == state.name else { throw AuthError.validationFailed }
            guard state.name != "Sunrise House" else { throw SpaceError.deleteBlocked }
            guard !state.requests.contains(where: { $0.type == .deleteSpace && $0.status == .open }) else { throw SpaceError.requestExists }
            if others.isEmpty { request.status = .approved; state.deleted = true }
        case .expenseDelete:
            // Expenses live in the ledger fake, so only the request is made here. A Reader cannot ask, and the
            // Owner deletes directly instead.
            guard me.role == .editor else { throw SpaceError.forbidden }
            guard let targetExpenseID, version != nil else { throw AuthError.validationFailed }
            guard !state.requests.contains(where: { $0.type == .expenseDelete && $0.status == .open && $0.targetExpenseID == targetExpenseID }) else {
                throw SpaceError.requestExists
            }
            request.targetExpenseID = targetExpenseID
        case .ownershipTransfer:
            guard me.role == .owner else { throw SpaceError.forbidden }
            guard let targetMemberID, targetMemberID != me.id, state.people.contains(where: { $0.id == targetMemberID }) else {
                throw AuthError.validationFailed
            }
            guard !state.requests.contains(where: { $0.type == .ownershipTransfer && $0.status == .open }) else { throw SpaceError.requestExists }
        }
        state.requests.append(request)
        evaluate(&state, at: state.requests.count - 1)
        states[space.id] = state
        return render(state.requests[state.requests.count - 1], in: state, me: me.id)
    }

    func vote(space: SpaceSummary, requestID: String, approve: Bool) async throws -> SpaceRequest {
        try await delay()
        var state = try current(space)
        expire(&state)
        guard let index = state.requests.firstIndex(where: { $0.id == requestID }) else { throw SpaceError.notFound }
        guard state.requests[index].status == .open else { throw SpaceError.requestClosed }
        guard let me = state.people.first(where: \.isMe), voters(state.requests[index], in: state).contains(where: { $0.id == me.id }),
              state.requests[index].requesterID != me.id else { throw SpaceError.notAVoter }
        let already = state.requests[index].approvers.contains(me.id) ? true : (state.requests[index].rejecters.contains(me.id) ? false : nil)
        guard already != approve else { throw SpaceError.alreadyVoted }
        cast(&state.requests[index], voter: me.id, approve: approve)
        evaluate(&state, at: index)
        states[space.id] = state
        return render(state.requests[index], in: state, me: me.id)
    }

    func cancelRequest(space: SpaceSummary, requestID: String) async throws -> SpaceRequest {
        try await delay()
        var state = try current(space)
        guard let index = state.requests.firstIndex(where: { $0.id == requestID }) else { throw SpaceError.notFound }
        guard state.requests[index].status == .open else { throw SpaceError.requestClosed }
        guard let me = state.people.first(where: \.isMe), state.requests[index].requesterID == me.id else { throw SpaceError.forbidden }
        state.requests[index].status = .cancelled
        state.requests[index].reason = "cancelled"
        states[space.id] = state
        return render(state.requests[index], in: state, me: me.id)
    }

    // MARK: Server rules, mimicked

    private func current(_ space: SpaceSummary) throws -> State {
        if let state = states[space.id] {
            guard !state.deleted else { throw SpaceError.notFound }
            return state
        }
        let names = ["Aye", "Ko Min", "Hla", "Thida", "Zaw"]
        let count = max(1, min(space.memberCount, 6))
        var people = [Person(id: "p-1", name: "Me", role: space.role, isMe: true)]
        for index in 0..<(count - 1) {
            let isFirst = index == 0
            let role: SpaceRole = isFirst && space.role != .owner ? .owner : (index == 1 || index == 4 ? .viewer : .editor)
            people.append(Person(id: "p-\(index + 2)", name: names[index], role: role, isMe: false))
        }
        var state = State(name: space.name, people: people, requests: [])
        if people.count >= 4 {
            state.requests.append(Req(
                id: UUID().uuidString.lowercased(), type: .removal, status: .open, requesterID: "p-2", targetID: "p-4",
                created: .now.addingTimeInterval(-3_600), expires: .now.addingTimeInterval(168_000), approvers: ["p-2"],
                rejecters: [], reason: nil))
        }
        states[space.id] = state
        return state
    }

    private func myRole(_ state: State) -> SpaceRole? { state.people.first(where: \.isMe)?.role }

    private func member(_ person: Person) -> SpaceMember {
        SpaceMember(id: person.id, displayName: person.name, role: person.role, isMe: person.isMe)
    }

    private func voters(_ request: Req, in state: State) -> [Person] {
        switch request.type {
        case .removal: state.people.filter { $0.id != request.targetID }
        case .deleteSpace: state.people.filter { $0.id != request.requesterID }
        case .ownershipTransfer: state.people.filter { $0.id == request.targetID }
        case .expenseDelete: state.people.filter { $0.id != request.requesterID && $0.role != .viewer }
        }
    }

    private func needed(_ request: Req, in state: State) -> Int {
        let count = voters(request, in: state).count
        switch request.type {
        case .removal: return count / 2 + 1
        case .deleteSpace: return count
        case .ownershipTransfer, .expenseDelete: return 1
        }
    }

    private func cast(_ request: inout Req, voter: String, approve: Bool) {
        request.approvers.removeAll { $0 == voter }
        request.rejecters.removeAll { $0 == voter }
        if approve { request.approvers.append(voter) } else { request.rejecters.append(voter) }
    }

    /// Applies the outcome rules after a vote or a new request.
    private func evaluate(_ state: inout State, at index: Int) {
        var request = state.requests[index]
        guard request.status == .open else { return }
        let enough = needed(request, in: state)
        let voterCount = voters(request, in: state).count
        let ownerID = state.people.first(where: { $0.role == .owner })?.id
        switch request.type {
        case .removal:
            if request.approvers.count >= enough {
                request.status = .approved
                let removedID = request.targetID
                state.people.removeAll { $0.id == removedID }
                // Removing the Owner hands ownership to the first Editor (9.4). Requests that involve the
                // removed member can no longer finish.
                if !state.people.contains(where: { $0.role == .owner }),
                   let next = state.people.firstIndex(where: { $0.role == .editor }) ?? state.people.indices.first {
                    state.people[next].role = .owner
                }
                for other in state.requests.indices where other != index && state.requests[other].status == .open
                    && (state.requests[other].requesterID == removedID || state.requests[other].targetID == removedID) {
                    state.requests[other].status = .cancelled
                    state.requests[other].reason = "member_removed"
                }
            } else if let ownerID, ownerID != request.targetID, request.rejecters.contains(ownerID) {
                request.status = .cancelled
                request.reason = "owner_rejected"
            } else if voterCount - request.rejecters.count < enough {
                request.status = .rejected
                request.reason = "rejected"
            }
        case .deleteSpace:
            if !request.rejecters.isEmpty {
                request.status = .rejected
                request.reason = "rejected"
            } else if request.approvers.count >= enough {
                request.status = .approved
                state.deleted = true
            }
        case .expenseDelete:
            // The ledger fake owns the expenses, so only the request outcome is mimicked here.
            if request.approvers.count >= 1 {
                request.status = .approved
            } else if !request.rejecters.isEmpty {
                request.status = .rejected
                request.reason = "rejected"
            }
        case .ownershipTransfer:
            if request.approvers.count >= 1 {
                request.status = .approved
                for position in state.people.indices {
                    if state.people[position].id == request.targetID { state.people[position].role = .owner }
                    else if state.people[position].role == .owner { state.people[position].role = .editor }
                }
            } else if !request.rejecters.isEmpty {
                request.status = .rejected
                request.reason = "rejected"
            }
        }
        state.requests[index] = request
    }

    private func expire(_ state: inout State) {
        for index in state.requests.indices where state.requests[index].status == .open && state.requests[index].expires < .now {
            state.requests[index].status = .expired
            state.requests[index].reason = "expired"
        }
    }

    /// Fake only: one more member approves each open request that I started.
    private func simulateVote(_ state: inout State) {
        for index in state.requests.indices {
            let request = state.requests[index]
            guard request.status == .open, state.people.first(where: \.isMe)?.id == request.requesterID else { continue }
            guard let next = voters(request, in: state).first(where: { !request.approvers.contains($0.id) && !$0.isMe }) else { continue }
            cast(&state.requests[index], voter: next.id, approve: true)
            evaluate(&state, at: index)
        }
    }

    private func render(_ request: Req, in state: State, me: String?) -> SpaceRequest {
        func ref(_ id: String?) -> PersonRef? {
            state.people.first(where: { $0.id == id }).map { PersonRef(id: $0.id, displayName: $0.name) }
        }
        let isVoter = voters(request, in: state).contains(where: { $0.id == me })
        let vote: MyVote = request.approvers.contains(me ?? "") ? .approve : (request.rejecters.contains(me ?? "") ? .reject : .none)
        let formatter = ISO8601DateFormatter()
        return SpaceRequest(
            id: request.id, type: request.type, status: request.status,
            requestedBy: ref(request.requesterID) ?? PersonRef(id: request.requesterID, displayName: "?"),
            target: ref(request.targetID), targetExpenseId: request.targetExpenseID, targetExpense: nil, createdAt: formatter.string(from: request.created),
            expiresAt: formatter.string(from: request.expires), approvals: request.approvers.count,
            needed: needed(request, in: state), myVote: vote,
            canVote: request.status == .open && isVoter && request.requesterID != me,
            canCancel: request.status == .open && request.requesterID == me, reason: request.reason)
    }

    private func delay() async throws { try await Task.sleep(for: .milliseconds(300)) }
}
#endif
