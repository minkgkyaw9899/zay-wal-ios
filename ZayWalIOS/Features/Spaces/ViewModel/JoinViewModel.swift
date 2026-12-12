import Foundation
import Observation

@Observable
final class JoinViewModel {
    enum Step: Equatable {
        case enter
        case loading
        case preview(token: String, details: InvitePreview)
    }

    var input = ""
    private(set) var step: Step = .enter
    private(set) var error: SpaceError?
    private(set) var isJoining = false

    private let repository: any SpaceRepository
    private let onJoined: (JoinResult) -> Void

    init(repository: any SpaceRepository, onJoined: @escaping (JoinResult) -> Void) {
        self.repository = repository
        self.onJoined = onJoined
    }

    var canContinue: Bool { !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    func clearError() { if error != nil { error = nil } }

    func endRateLimit() { clearError() }

    /// From pasted text or a scanned QR code. Never joins, only previews.
    func submit(text: String) async {
        guard let link = InviteLink(text) else {
            error = .notAnInvite
            return
        }
        await preview(token: link.token)
    }

    /// From a link opened by the system. Never joins, only previews.
    func preview(token: String) async {
        guard step != .loading else { return }
        step = .loading
        error = nil
        do {
            let details = try await repository.previewInvite(token: token)
            step = .preview(token: token, details: details)
        } catch {
            self.error = SpaceError.from(error)
            step = .enter
        }
    }

    func join() async {
        guard case .preview(let token, let details) = step, !details.alreadyMember, !isJoining else { return }
        isJoining = true
        error = nil
        defer { isJoining = false }
        do {
            onJoined(try await repository.acceptInvite(token: token))
        } catch {
            self.error = SpaceError.from(error)
        }
    }

    func startOver() {
        step = .enter
        error = nil
        input = ""
    }
}
