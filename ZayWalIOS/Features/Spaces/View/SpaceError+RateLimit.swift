extension SpaceError {
    var isRateLimitedSpace: Bool {
        if case .api(let error) = self { return error.isRateLimited }
        return false
    }
}
