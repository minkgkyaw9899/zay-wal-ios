import Foundation

/// Parses an invite from a QR code, a pasted link or an opened URL.
/// Strict on purpose: anything that is not exactly `zaywal://join/<token>` is rejected.
nonisolated struct InviteLink: Equatable, Sendable {
    static let tokenLength = 43
    let token: String

    init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.utf8.count <= 128,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "zaywal",
              components.host?.lowercased() == "join",
              components.user == nil, components.password == nil, components.port == nil,
              components.query == nil, components.fragment == nil else { return nil }
        let parts = components.path.split(separator: "/", omittingEmptySubsequences: true)
        guard parts.count == 1 else { return nil }
        let token = String(parts[0])
        guard Self.isValid(token: token) else { return nil }
        self.token = token
    }

    init?(url: URL) { self.init(url.absoluteString) }

    /// 43 characters of base64url.
    static func isValid(token: String) -> Bool {
        token.utf8.count == tokenLength && token.utf8.allSatisfy { byte in
            (48...57).contains(byte) || (65...90).contains(byte) || (97...122).contains(byte)
                || byte == 45 || byte == 95
        }
    }
}
