import SwiftUI

/// The look the person chose: follow the phone, or always light or dark.
/// A plain preference, so it is kept in UserDefaults (nothing secret).
enum AppTheme: String, CaseIterable {
    case system, light, dark

    static let storageKey = "appTheme"

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
}
