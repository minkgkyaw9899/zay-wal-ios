import Observation

@Observable
final class InviteViewModel {
    private(set) var invite: Invite?
    private(set) var error: SpaceError?
    private(set) var isLoading = false

    private let spaceID: String
    private let repository: any SpaceRepository

    init(spaceID: String, repository: any SpaceRepository) {
        self.spaceID = spaceID
        self.repository = repository
    }

    func clearError() { if error != nil { error = nil } }

    /// Creates a fresh invite. Older invites keep working until they expire.
    func create() async {
        guard !isLoading else { return }
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            invite = try await repository.createInvite(spaceID: spaceID)
        } catch {
            self.error = SpaceError.from(error)
        }
    }
}
