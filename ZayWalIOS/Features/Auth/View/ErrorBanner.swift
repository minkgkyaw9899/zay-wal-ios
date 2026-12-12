import SwiftUI

/// Shows an auth error. A rate limit shows a live countdown and calls
/// `onRateLimitEnd` when the wait is over. Nothing is retried automatically.
struct ErrorBanner: View {
    let error: AuthError
    var onRateLimitEnd: () -> Void = {}

    var body: some View {
        if case .rateLimited(let retryAfter) = error {
            RateLimitBanner(seconds: max(1, retryAfter ?? 60), onFinished: onRateLimitEnd)
        } else {
            StatusBanner(kind: .error, message: error.message)
        }
    }
}

private struct RateLimitBanner: View {
    let onFinished: () -> Void
    @State private var until: Date
    @Environment(\.locale) private var locale

    init(seconds: Int, onFinished: @escaping () -> Void) {
        _until = State(initialValue: Date.now.addingTimeInterval(Double(seconds)))
        self.onFinished = onFinished
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let left = max(0, Int(until.timeIntervalSince(context.date).rounded(.up)))
            let text = Duration.seconds(left).formatted(.time(pattern: .minuteSecond).locale(locale))
            StatusBanner(kind: .error, message: "Too many tries. Try again in \(text).")
                .monospacedDigit()
        }
        .task {
            try? await Task.sleep(until: .now + .seconds(max(0, until.timeIntervalSinceNow)), clock: .continuous)
            onFinished()
        }
    }
}
