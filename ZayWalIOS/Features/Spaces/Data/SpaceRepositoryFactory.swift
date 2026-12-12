import Foundation

/// Live when the server URL is configured, the in-memory fake in Debug otherwise.
/// Release never uses the fake (the auth factory already stops a Release build with no URL).
func makeSpaceRepository(session: SessionStore) -> any SpaceRepository {
    if let client = APIClient.fromConfiguration() {
        return LiveSpaceRepository(client: AuthenticatedClient(client: client, tokens: session))
    }
    #if DEBUG
    return FakeSpaceRepository()
    #else
    preconditionFailure("ZAYWAL_API_BASE_URL is missing or not https. Release builds never use the fake repository.")
    #endif
}
