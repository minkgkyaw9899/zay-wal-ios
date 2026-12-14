import Foundation

/// Debug builds use the in-memory fake until the server ships the Slice 4 endpoints, even when the API
/// URL is set. Set `ZAYWAL_LIVE_MEMBERSHIP=1` in the scheme to try the live path.
/// Release builds are always live and stop when the URL is missing.
func makeMembershipRepository(session: SessionStore) -> any MembershipRepository {
    #if DEBUG
    if ProcessInfo.processInfo.environment["ZAYWAL_LIVE_MEMBERSHIP"] != "1" {
        return FakeMembershipRepository()
    }
    #endif
    guard let client = APIClient.fromConfiguration() else {
        preconditionFailure("ZAYWAL_API_BASE_URL is missing or not https.")
    }
    return LiveMembershipRepository(client: AuthenticatedClient(client: client, tokens: session))
}
