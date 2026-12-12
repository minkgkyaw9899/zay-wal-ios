import SwiftUI

/// Semantic colour tokens. Values live in Assets.xcassets (Light and Dark).
/// Views use these names only, never hex literals.
enum Token {
    static let primary = Color("BrandPrimary")
    static let onPrimary = Color("OnPrimary")
    static let background = Color("Background")
    static let surface = Color("Surface")
    static let surfaceRaised = Color("SurfaceRaised")
    static let textPrimary = Color("TextPrimary")
    static let textSecondary = Color("TextSecondary")
    static let separator = Color("Divider")
    static let within = Color("Within")
    static let over = Color("Over")
}
