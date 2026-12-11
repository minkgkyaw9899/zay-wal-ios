import Foundation
import Observation

/// The language the user picked inside the app. It is a display preference,
/// not sensitive, so UserDefaults is fine (tokens still live in the Keychain only).
@Observable
final class LanguageStore {
    private(set) var language: AppLanguage
    private let defaults: UserDefaults
    nonisolated private static let key = "appLanguage"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: Self.key).flatMap(AppLanguage.init(rawValue:))
        language = saved ?? Self.systemDefault
    }

    var locale: Locale { Locale(identifier: language.rawValue) }

    func select(_ newLanguage: AppLanguage) {
        language = newLanguage
        defaults.set(newLanguage.rawValue, forKey: Self.key)
    }

    /// Language code for network headers. Safe to call from any thread.
    nonisolated static func currentCode(defaults: UserDefaults = .standard) -> String {
        if let saved = defaults.string(forKey: key), AppLanguage(rawValue: saved) != nil { return saved }
        return systemDefault.rawValue
    }

    /// First launch: follow the phone if it is Burmese, otherwise English.
    nonisolated private static var systemDefault: AppLanguage {
        Locale.preferredLanguages.first?.hasPrefix("my") == true ? .burmese : .english
    }
}
