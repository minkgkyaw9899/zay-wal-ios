import Observation

/// Settings actions on one Space: leave and delete. The server is the gate, this only asks and shows.
@Observable
final class SpaceAdminViewModel {
    private(set) var check: DeleteCheck?
    private(set) var error: SpaceError?
    private(set) var isWorking = false

    private let space: SpaceSummary
    private let repository: any SpaceRepository

    init(space: SpaceSummary, repository: any SpaceRepository) {
        self.space = space
        self.repository = repository
    }

    func loadCheck() async {
        do {
            check = try await repository.deleteCheck(spaceID: space.id)
            error = nil
        } catch {
            guard !Task.isCancelled else { return }
            self.error = SpaceError.from(error)
        }
    }

    func leave() async -> Bool {
        await run { try await repository.leaveSpace(spaceID: space.id) }
    }

    /// `confirmName` must be the exact space name. On a refusal the reasons are loaded again.
    func delete(confirmName: String) async -> Bool {
        let done = await run { try await repository.deleteSpace(spaceID: space.id, confirmName: confirmName) }
        if !done, error == .deleteBlocked { await loadCheck(keepingError: true) }
        return done
    }

    private func loadCheck(keepingError: Bool) async {
        let kept = error
        await loadCheck()
        if keepingError { error = kept }
    }

    private func run(_ operation: () async throws -> Void) async -> Bool {
        guard !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        do {
            try await operation()
            error = nil
            return true
        } catch {
            let failure = SpaceError.from(error)
            // Already gone (left or deleted on another device): the goal is met, so let the screen close.
            if failure == .notFound { return true }
            self.error = failure
            return false
        }
    }
}
