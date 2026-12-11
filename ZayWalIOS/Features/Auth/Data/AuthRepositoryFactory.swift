import Foundation

func makeAuthRepository() -> any AuthRepository {
    if let client = APIClient.fromConfiguration() {
        return LiveAuthRepository(client: client)
    }
    #if DEBUG
    return FakeAuthRepository()
    #else
    preconditionFailure("ZAYWAL_API_BASE_URL is missing or not https. Release builds never use the fake repository.")
    #endif
}
