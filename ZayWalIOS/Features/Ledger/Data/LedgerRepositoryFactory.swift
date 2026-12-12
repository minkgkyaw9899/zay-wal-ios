import Foundation

/// Debug builds use the in-memory fake until the server ships the ledger endpoints, even when the
/// API URL is set (auth and spaces stay live). Set `ZAYWAL_LIVE_LEDGER=1` in the scheme to try the live path.
/// Release builds are always live and stop when the URL is missing.
func makeLedgerRepository(session: SessionStore) -> any LedgerRepository {
    #if DEBUG
    if ProcessInfo.processInfo.environment["ZAYWAL_LIVE_LEDGER"] != "1" {
        return FakeLedgerRepository()
    }
    #endif
    guard let client = APIClient.fromConfiguration() else {
        preconditionFailure("ZAYWAL_API_BASE_URL is missing or not https.")
    }
    return LiveLedgerRepository(client: AuthenticatedClient(client: client, tokens: session))
}
