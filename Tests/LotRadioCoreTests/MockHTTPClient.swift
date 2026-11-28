import Foundation
import LotRadioCore

struct MockHTTPClient: HTTPClient, Sendable {
    struct Stub: Sendable {
        var data: Data
        var status: Int
        var mime: String
    }

    var stubs: [String: Stub]
    var errors: [String: String]

    init(stubs: [String: Stub] = [:], errors: [String: String] = [:]) {
        self.stubs = stubs
        self.errors = errors
    }

    func data(from url: URL, headers: [String: String]) async throws -> (Data, URLResponse) {
        let key = url.absoluteString
        if let message = errors[key] {
            throw NSError(domain: "MockHTTPClient", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
        guard let stub = stubs[key] else {
            throw HTTPClientError.badStatus(404)
        }
        let response = HTTPURLResponse(
            url: url,
            statusCode: stub.status,
            httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": stub.mime]
        )!
        return (stub.data, response)
    }
}
