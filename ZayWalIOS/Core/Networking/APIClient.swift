import Foundation

/// One client for all server calls. HTTPS only, typed errors, no force unwraps.
/// Never logs request or response bodies (they contain emails and tokens).
nonisolated struct APIClient: Sendable {
    let baseURL: URL
    private let session: URLSession

    /// Reads the base URL from the app configuration. Returns nil when it is
    /// missing or not https, so the app falls back to the fake repository.
    static func fromConfiguration(bundle: Bundle = .main) -> APIClient? {
        guard let raw = bundle.object(forInfoDictionaryKey: "ZAYWAL_API_BASE_URL") as? String,
              let url = URL(string: raw), url.scheme == "https" else { return nil }
        return APIClient(baseURL: url)
    }

    init(baseURL: URL, session: URLSession = .shared) {
        self.baseURL = baseURL
        self.session = session
    }

    func send<Response: Decodable>(
        _ path: String,
        body: some Encodable,
        accessToken: String? = nil
    ) async throws -> Response {
        let data = try await perform(path, body: body, accessToken: accessToken)
        do {
            return try JSONDecoder().decode(SuccessEnvelope<Response>.self, from: data).data
        } catch {
            throw AuthError.server
        }
    }

    func sendDiscardingResponse(
        _ path: String,
        body: some Encodable,
        accessToken: String? = nil
    ) async throws {
        _ = try await perform(path, body: body, accessToken: accessToken)
    }

    private func perform(_ path: String, body: some Encodable, accessToken: String?) async throws -> Data {
        var request = URLRequest(url: baseURL.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let accessToken {
            request.setValue("Bearer \(accessToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw AuthError.network
        }
        guard let http = response as? HTTPURLResponse else { throw AuthError.server }
        guard (200..<300).contains(http.statusCode) else {
            throw Self.error(from: data, status: http.statusCode)
        }
        return data
    }

    /// Success envelope from `zaywal-docs/api/CONVENTIONS.md`: `{ success, data, meta }`.
    private struct SuccessEnvelope<Payload: Decodable>: Decodable {
        let data: Payload
    }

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
                attemptsLeft: body.error.details?.attemptsLeft)
        }
        return status == 401 ? .sessionExpired : .server
    }
}
