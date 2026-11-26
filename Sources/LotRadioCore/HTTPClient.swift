import Foundation

public protocol HTTPClient: Sendable {
    func data(from url: URL, headers: [String: String]) async throws -> (Data, URLResponse)
}

public struct URLSessionHTTPClient: HTTPClient, Sendable {
    private let session: URLSession

    public init(session: URLSession = .shared) {
        self.session = session
    }

    public func data(from url: URL, headers: [String: String]) async throws -> (Data, URLResponse) {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.cachePolicy = .reloadIgnoringLocalCacheData
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        return try await session.data(for: request)
    }
}

public enum HTTPClientError: Error, Equatable, Sendable {
    case badStatus(Int)
    case emptyBody
}
