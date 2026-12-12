import SwiftUI

/// Spacing scale. Views use these names, never raw numbers.
enum Space {
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 24
    static let xxl: CGFloat = 32
}

/// Corner radii.
enum Radius {
    static let field: CGFloat = 14
    static let card: CGFloat = 20
}

/// Type styles. Built on Dynamic Type text styles, so they always scale.
enum Typeface {
    static let display = Font.system(.largeTitle, design: .rounded).bold()
    static let title = Font.system(.title, design: .rounded).bold()
    static let headline = Font.system(.headline, design: .rounded)
}
