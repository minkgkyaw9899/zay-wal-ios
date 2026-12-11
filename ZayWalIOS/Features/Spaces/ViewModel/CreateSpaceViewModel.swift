import Foundation
import Observation

@Observable
final class CreateSpaceViewModel {
    static let maximumNameLength = 60

    var name = ""
    var currency: Currency = .mmk
    private(set) var error: SpaceError?
    private(set) var isLoading = false

    private let repository: any SpaceRepository
    private let onCreated: (SpaceSummary) -> Void

    init(repository: any SpaceRepository, onCreated: @escaping (SpaceSummary) -> Void) {
        self.repository = repository
        self.onCreated = onCreated
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// 1 to 60 characters, at least one letter or number, no control or invisible characters.
    var canSubmit: Bool {
        let value = trimmedName
        return (1...Self.maximumNameLength).contains(value.count)
            && value.contains { $0.isLetter || $0.isNumber }
            && !value.unicodeScalars.contains { [.control, .format].contains($0.properties.generalCategory) }
    }

    func clearError() { if error != nil { error = nil } }

    func endRateLimit() { clearError() }

    func create() async {
        guard canSubmit, !isLoading else { return }
        isLoading = true
        error = nil
        defer { isLoading = false }
        do {
            let space = try await repository.createSpace(
                name: trimmedName, currency: currency, timezone: TimeZone.current.identifier)
            onCreated(space)
        } catch {
            self.error = SpaceError.from(error)
        }
    }
}
