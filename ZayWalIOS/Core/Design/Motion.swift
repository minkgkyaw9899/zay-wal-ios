import SwiftUI

/// Animation timings and transitions, in one place.
enum Motion {
    static let step = Animation.smooth(duration: 0.35)
    static let quick = Animation.easeOut(duration: 0.15)

    /// Slide between steps, or a plain fade when Reduce Motion is on.
    static func stepTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity)
    }
}
