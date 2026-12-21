import Foundation
import Observation

/// Members, roles and requests of one Space (BUSINESS_LOGIC 9.2a, 10.5). The server decides every outcome:
/// this only asks, then shows what the server answered.
@Observable
final class MembershipViewModel {
    private(set) var space: SpaceSummary
    private(set) var members: [SpaceMember] = []
    private(set) var open: [SpaceRequest] = []
    private(set) var finished: [SpaceRequest] = []
    private(set) var membersError: SpaceError?
    private(set) var requestsError: SpaceError?
    /// Error of the last action, shown where the action was started.
    private(set) var error: SpaceError?
    private(set) var isWorking = false
    /// The request the server just created or replayed, for the caller that asked.
    private(set) var lastCreated: SpaceRequest?
    private(set) var hasLoadedMembers = false
    private(set) var hasLoadedRequests = false
    /// The Space no longer exists for me (deleted or I was removed), so the screen should close.
    private(set) var isGone = false
    /// Whether deleting is allowed now, and why not. The server decides.
    private(set) var check: DeleteCheck?

    private let repository: any MembershipRepository
    private let onSpaceChanged: (SpaceSummary) -> Void
    private let onExpenseDeleted: () async -> Void
    /// Stays the same across retries so a lost reply never creates two requests.
    private var pendingIDs: [String: UUID] = [:]
    @ObservationIgnored private var requestsRevision = 0
    // A capped response can omit known open requests. Index them by request ID until the server closes them.
    private var pendingExpenseDeleteTargets: [String: String] = [:]

    init(
        space: SpaceSummary, repository: any MembershipRepository, onSpaceChanged: @escaping (SpaceSummary) -> Void,
        onExpenseDeleted: @escaping () async -> Void
    ) {
        self.space = space
        self.repository = repository
        self.onSpaceChanged = onSpaceChanged
        self.onExpenseDeleted = onExpenseDeleted
    }

    var me: SpaceMember? { members.first(where: \.isMe) }
    /// Open requests that need my vote now.
    var waitingOnMe: [SpaceRequest] { open.filter { $0.canVote && $0.myVote == .none } }
    var pendingExpenseDeleteIDs: Set<String> {
        Set(pendingExpenseDeleteTargets.values)
    }
    var canStartRemoval: Bool { space.role != .viewer }

    func member(_ id: String) -> SpaceMember? { members.first { $0.id == id } }

    func clearError() { error = nil }

    func loadCheck() async {
        do {
            check = try await repository.deleteCheck(space: space)
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            self.error = SpaceError.from(error)
        }
    }

    func leave() async -> Bool {
        await run { try await repository.leave(space: space) }
    }

    func loadMembers() async {
        do {
            members = try await repository.members(space: space)
            membersError = nil
            hasLoadedMembers = true
            syncMyRole()
        } catch {
            guard !Task.isCancelled else { return }
            note(error, into: \.membersError)
        }
    }

    func loadRequests() async {
        requestsRevision += 1
        let revision = requestsRevision
        do {
            async let openList = repository.requests(space: space, open: true)
            async let closedList = repository.requests(space: space, open: false)
            let (newOpen, newFinished) = try await (openList, closedList)
            guard !Task.isCancelled, revision == requestsRevision else { return }
            // A request that ended since the last look may have changed the members or my own role.
            let known = Set(finished.map(\.id))
            let ended = newFinished.filter { $0.status == .approved && !known.contains($0.id) }
            let wasLoaded = hasLoadedRequests
            // The two reads can straddle a vote. Prefer the terminal status in that case.
            let closedIDs = Set(newFinished.map(\.id))
            (open, finished) = (newOpen.filter { !closedIDs.contains($0.id) }, newFinished)
            if newOpen.count < 200 { pendingExpenseDeleteTargets.removeAll() }
            for request in open + finished { updatePendingExpenseDelete(request) }
            requestsError = nil
            hasLoadedRequests = true
            if wasLoaded {
                if ended.contains(where: { $0.type == .deleteSpace }) { isGone = true }
                else if ended.contains(where: { $0.type != .expenseDelete }) { await loadMembers() }
            }
            // Include the first load: an approval may have landed after opening the ledger, before seeing Requests.
            if !isGone, ended.contains(where: { $0.type == .expenseDelete }) {
                await onExpenseDeleted()
            }
        } catch {
            guard !Task.isCancelled else { return }
            guard revision == requestsRevision else { return }
            note(error, into: \.requestsError)
        }
    }

    func rename(to name: String) async -> Bool {
        await run {
            let updated = try await repository.rename(space: space, name: name)
            adopt(updated)
        }
    }

    func setRole(of member: SpaceMember, to role: SpaceRole) async -> Bool {
        await run {
            let updated = try await repository.setRole(space: space, memberID: member.id, role: role)
            if let index = members.firstIndex(where: { $0.id == updated.id }) { members[index] = updated }
            syncMyRole()
        } onNotFound: { .memberNotFound }
    }

    func requestRemoval(of member: SpaceMember) async -> Bool {
        await createRequest(.removal, target: member.id, confirmName: nil)
    }

    func requestTransfer(to member: SpaceMember) async -> Bool {
        await createRequest(.ownershipTransfer, target: member.id, confirmName: nil)
    }

    /// `confirmName` must be the exact Space name.
    func requestDelete(confirmName: String) async -> Bool {
        await createRequest(.deleteSpace, target: nil, confirmName: confirmName)
    }

    /// An Editor asks for an expense to be deleted. One approval from another Editor or the Owner deletes it.
    func requestExpenseDelete(_ expense: Expense) async -> Bool {
        await createRequest(.expenseDelete, target: nil, confirmName: nil, expenseID: expense.id, version: expense.version)
    }

    func vote(on request: SpaceRequest, approve: Bool) async -> Bool {
        let done = await run {
            let updated = try await repository.vote(space: space, requestID: request.id, approve: approve)
            await afterChange(updated)
        } onNotFound: { .requestClosed }
        if !done { await loadRequests() }
        return done
    }

    func cancel(_ request: SpaceRequest) async -> Bool {
        let done = await run {
            let updated = try await repository.cancelRequest(space: space, requestID: request.id)
            await afterChange(updated)
        } onNotFound: { .requestClosed }
        if !done { await loadRequests() }
        return done
    }

    // MARK: Private

    private func createRequest(
        _ type: RequestType, target: String?, confirmName: String?, expenseID: String? = nil, version: Int? = nil
    ) async -> Bool {
        // Another action is in flight: do nothing, and do not touch the retry id of the one that is.
        guard !isWorking else { return false }
        let key = "\(type.rawValue)-\(target ?? "")-\(expenseID ?? "")-\(version.map(String.init) ?? "")"
        lastCreated = nil
        let id = pendingIDs[key] ?? UUID()
        pendingIDs[key] = id
        let done = await run {
            let created = try await repository.createRequest(
                space: space, id: id, type: type, targetMemberID: target, confirmName: confirmName,
                targetExpenseID: expenseID, version: version)
            pendingIDs[key] = nil
            lastCreated = created
            await afterChange(created)
        } onNotFound: { type == .deleteSpace ? nil : .memberNotFound }
        // A lost connection, a server error, a busy server or a rate limit keep the key, so a retry cannot create a
        // second request (5.2). Any real answer frees it.
        if !done, !isTransient(error) { pendingIDs[key] = nil }
        return done
    }

    private func isTransient(_ failure: SpaceError?) -> Bool {
        guard case .api(let auth)? = failure else { return false }
        switch auth {
        case .network, .server, .unavailable, .rateLimited: return true
        default: return false
        }
    }

    /// Show the server's new request, and refresh what an approved request may have changed.
    private func afterChange(_ request: SpaceRequest) async {
        // A list read started before this reply must not replace the request with stale state.
        requestsRevision += 1
        updatePendingExpenseDelete(request)
        open.removeAll { $0.id == request.id }
        finished.removeAll { $0.id == request.id }
        if request.isOpen { open.insert(request, at: 0) } else { finished.insert(request, at: 0) }
        if request.status == .approved {
            switch request.type {
            case .removal, .ownershipTransfer: await loadMembers()
            case .deleteSpace: isGone = true
            case .expenseDelete: await onExpenseDeleted()
            }
        }
    }

    private func updatePendingExpenseDelete(_ request: SpaceRequest) {
        guard request.type == .expenseDelete else { return }
        pendingExpenseDeleteTargets[request.id] = request.isOpen ? request.targetExpenseId : nil
    }

    /// My own role may change by a transfer or a self downgrade. Tell the screen and Home.
    private func syncMyRole() {
        guard let me, me.role != space.role || members.count != space.memberCount else { return }
        adopt(SpaceSummary(
            id: space.id, name: space.name, currency: space.currency, timezone: space.timezone,
            role: me.role, memberCount: members.count))
    }

    private func adopt(_ updated: SpaceSummary) {
        space = updated
        onSpaceChanged(updated)
    }

    /// `onNotFound` says what a 404 means for this action. nil means the Space itself is gone for me.
    private func run(_ operation: () async throws -> Void, onNotFound: () -> SpaceError? = { nil }) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await operation()
            error = nil
            return true
        } catch {
            let failure = SpaceError.from(error)
            // Gone for me (deleted or removed): close the screen instead of showing an error on a dead Space.
            if failure == .notFound {
                if let meaning = onNotFound() { self.error = meaning; return false }
                isGone = true
                return true
            }
            self.error = failure
            return false
        }
    }

    private func note(_ failure: Error, into path: ReferenceWritableKeyPath<MembershipViewModel, SpaceError?>) {
        let mapped = SpaceError.from(failure)
        if mapped == .notFound { isGone = true } else { self[keyPath: path] = mapped }
    }
}
