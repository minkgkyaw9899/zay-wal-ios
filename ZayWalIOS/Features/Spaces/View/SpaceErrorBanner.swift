import SwiftUI

/// Shows a Space error. Auth-level problems (network, rate limit) reuse `ErrorBanner`.
struct SpaceErrorBanner: View {
    let error: SpaceError
    var onRateLimitEnd: () -> Void = {}

    var body: some View {
        if case .api(let auth) = error {
            ErrorBanner(error: auth, onRateLimitEnd: onRateLimitEnd)
        } else {
            StatusBanner(kind: .error, message: error.message)
        }
    }
}
