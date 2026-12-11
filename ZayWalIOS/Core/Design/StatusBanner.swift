import SwiftUI

/// Inline message. Colour is never the only signal: always an icon plus words,
/// and the message is announced to VoiceOver when it appears.
struct StatusBanner: View {
    enum Kind {
        case error, success

        var icon: String {
            switch self {
            case .error: "exclamationmark.triangle.fill"
            case .success: "checkmark.circle.fill"
            }
        }

        var color: Color {
            switch self {
            case .error: Token.over
            case .success: Token.within
            }
        }

        var word: LocalizedStringKey {
            switch self {
            case .error: "Error"
            case .success: "Success"
            }
        }
    }

    let kind: Kind
    let message: LocalizedStringResource
    @Environment(\.locale) private var locale

    /// The message resolved in the app language the user chose.
    private var resolved: LocalizedStringResource {
        var copy = message
        copy.locale = locale
        return copy
    }

    var body: some View {
        Label {
            Text(resolved).foregroundStyle(Token.textPrimary)
        } icon: {
            Image(systemName: kind.icon)
                .foregroundStyle(kind.color)
                .accessibilityLabel(kind.word)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Space.l)
        .background(Token.surface, in: .rect(cornerRadius: Radius.field))
        .accessibilityElement(children: .combine)
        .onAppear {
            AccessibilityNotification.Announcement(String(localized: resolved)).post()
        }
    }
}
