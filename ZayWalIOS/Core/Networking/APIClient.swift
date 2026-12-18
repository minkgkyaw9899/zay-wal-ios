import Foundation

/// One client for all server calls. HTTPS only, typed errors, no force unwraps.
/// Never logs request or response bodies (they contain emails and tokens).
nonisolated struct APIClient: Sendable {
    let baseURL: URL
    private let session: URLSession
    /// App language code (`my`, `en`, `vi`) sent as `Accept-Language` for the OTP email.
    private let languageCode: @Sendable () -> String

    /// Reads the base URL from the app configuration. Returns nil when it is
    /// missing or not https, so the app falls back to the fake repository.
    static func fromConfiguration(bundle: Bundle = .main) -> APIClient? {
        guard let raw = bundle.object(forInfoDictionaryKey: "ZAYWAL_API_BASE_URL") as? String,
              let url = URL(string: raw), url.scheme == "https", url.host() != nil else { return nil }
        return APIClient(baseURL: url, languageCode: { LanguageStore.currentCode() })
    }

    init(
        baseURL: URL,
        session: URLSession = .shared,
        languageCode: @escaping @Sendable () -> String = { "en" }
    ) {
        self.baseURL = baseURL
        self.session = session
        self.languageCode = languageCode
    }

    private enum Method: String { case get = "GET", post = "POST" }

    /// Reads with no body (`GET`), for protected routes.
    func get<Response: Decodable>(_ path: String, accessToken: String? = nil) async throws -> Response {
        try decode(try await perform(path, method: .get, body: nil, accessToken: accessToken))
    }

    func send<Response: Decodable>(
        _ path: String,
        body: some Encodable,
        accessToken: String? = nil
    ) async throws -> Response {
        let data = try await perform(path, method: .post, body: try JSONEncoder().encode(body), accessToken: accessToken)
        return try decode(data)
    }

    private func decode<Response: Decodable>(_ data: Data) throws -> Response {
        do {
            return try JSONDecoder().decode(SuccessEnvelope<Response>.self, from: data).data
        } catch {
            // A 2xx that is not the envelope (proxy page, captive portal) is a network problem.
            throw AuthError.network
        }
    }

    func sendDiscardingResponse(
        _ path: String,
        body: some Encodable,
        accessToken: String? = nil
    ) async throws {
        let data = try await perform(path, method: .post, body: try JSONEncoder().encode(body), accessToken: accessToken)
        guard (try? JSONDecoder().decode(SuccessEnvelope<Ignored>.self, from: data)) != nil else {
            throw AuthError.network
        }
    }

    private func perform(_ path: String, method: Method, body: Data?, accessToken: String?) async throws -> Data {
        // Repositories pass relative routes with already encoded query values, such as pagination cursors.
        guard let route = URLComponents(string: path), route.scheme == nil, route.host == nil, route.fragment == nil,
              var components = URLComponents(url: baseURL.appending(path: route.path), resolvingAgainstBaseURL: false)
        else { throw AuthError.network }
        components.percentEncodedQuery = route.percentEncodedQuery
        guard let url = components.url else { throw AuthError.network }
        var request = URLRequest(url: url)
        request.httpMethod = method.rawValue
        request.timeoutInterval = 20
        request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(languageCode(), forHTTPHeaderField: "Accept-Language")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AuthError.network
        }
        guard let http = response as? HTTPURLResponse else { throw AuthError.network }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.error(from: data, status: http.statusCode)
        }
        return data
    }

    /// Success envelope from `zaywal-docs/api/CONVENTIONS.md`: `{ success, data, meta }`.
    private struct SuccessEnvelope<Payload: Decodable>: Decodable {
        let data: Payload
    }

    /// Payload we do not read (for example `{}` after logout).
    private struct Ignored: Decodable {}

    /// Error envelope: `{ success: false, error: { code, message, details? }, meta }`.
    /// Clients switch on `code` and show their own localized text, never `message`.
    private struct ErrorEnvelope: Decodable {
        struct Detail: Decodable {
            let code: String
            let details: Details?
        }
        struct Details: Decodable {
            let retryAfter: Int?
            let attemptsLeft: Int?
        }
        let error: Detail
    }

    private static func error(from data: Data, status: Int) -> AuthError {
        if let body = try? JSONDecoder().decode(ErrorEnvelope.self, from: data) {
            return AuthError(
                code: body.error.code,
                retryAfter: body.error.details?.retryAfter,
                attemptsLeft: body.error.details?.attemptsLeft,
                status: status)
        }
        // Not the envelope (proxy page, captive portal, TLS middlebox): treat as a network error.
        return .network
    }
}
