import Observation

@Observable
final class HomeViewModel {
    private(set) var spaces: [SpaceSummary] = []
    private(set) var hasLoaded = false
    private(set) var isLoading = false
    private(set) var error: SpaceError?

    private let repository: any SpaceRepository

    init(repository: any SpaceRepository) { self.repository = repository }

    func load() async {
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            spaces = try await repository.spaces()
            hasLoaded = true
            error = nil
        } catch {
            // A cancelled pull to refresh is not a failure.
            guard !Task.isCancelled else { return }
            self.error = SpaceError.from(error)
        }
    }

    /// The user left or deleted a space.
    func remove(_ id: String) { spaces.removeAll { $0.id == id } }

    /// A rename or my own role changed in Settings.
    func replace(_ space: SpaceSummary) {
        guard let index = spaces.firstIndex(where: { $0.id == space.id }) else { return }
        spaces[index] = space
    }

    func clearError() { error = nil }

    /// Shows a space right away, then the next refresh confirms it with the server.
    func add(_ space: SpaceSummary) {
        spaces.removeAll { $0.id == space.id }
        spaces.insert(space, at: 0)
        hasLoaded = true
    }
}
