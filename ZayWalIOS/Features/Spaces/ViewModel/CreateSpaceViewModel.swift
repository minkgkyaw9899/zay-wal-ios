import Foundation
import Observation

@Observable
final class CreateSpaceViewModel {
    static let maximumNameLength = 60

    var name = "" { didSet { if name != oldValue { requestID = UUID() } } }
    var currency: Currency = .mmk { didSet { if currency != oldValue { requestID = UUID() } } }
    private(set) var error: SpaceError?
    private(set) var isLoading = false

    /// Idempotency key for this request. Kept across retries so a lost reply never makes a second
    /// space. A new key is made when the name or currency changes, or after a conflict.
    private var requestID = UUID()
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
                id: requestID, name: trimmedName, currency: currency, timezone: TimeZone.current.identifier)
            onCreated(space)
        } catch {
            let failure = SpaceError.from(error)
            if failure == .api(.conflict) { requestID = UUID() }
            self.error = failure
        }
    }
}
