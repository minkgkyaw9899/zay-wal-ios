import Foundation

extension AuthError {
    /// Says what happened and what to do.
    var message: LocalizedStringResource {
        switch self {
        case .otpExpired:
            "This code has expired. Send a new code to continue."
        case .otpInvalid(let attemptsLeft?):
            "That code is not right. Tries left: \(attemptsLeft)."
        case .otpInvalid(nil):
            "That code is not right. Check it and try again."
        case .otpLocked:
            "Too many wrong codes. Send a new code to continue."
        case .rateLimited:
            "Too many tries. Wait a moment, then try again."
        case .invalidCredentials:
            "Email or password is not right. Check them, or reset your password."
        case .weakPassword:
            "Password must be at least \(Password.minimumLength) characters."
        case .validationFailed:
            "Some details are not valid. Check them and try again."
        case .conflict:
            "An account with this email already exists. Go back and log in instead."
        case .unavailable:
            "The service is busy right now. Try again later."
        case .sessionExpired:
            "This step expired. Start again from your email."
        case .unauthorized, .tokenInvalid:
            "Your session ended. Log in again to continue."
        case .rejected:
            "Something went wrong on our side. Try again in a moment."
        case .network:
            "No connection. Check your internet and try again."
        case .server:
            "Something went wrong on our side. Try again in a moment."
        case .notConfigured:
            "The app is not set up to reach the server."
        }
    }
}

extension AppLanguage {
    /// Languages the app UI supports right now (Vietnamese comes later).
    static let selectable: [AppLanguage] = [.english, .burmese]

    /// Language names are shown in their own script, not translated.
    var nativeName: String {
        switch self {
        case .burmese: "မြန်မာ"
        case .english: "English"
        case .vietnamese: "Tiếng Việt"
        }
    }
}
