import Foundation
import XCTest
@testable import LotRadioCore

final class StreamResolverTests: XCTestCase {
    private let site = URL(string: "https://www.thelotradio.com/")!
    private let fallback = URL(string: "https://live-test.thelotradio.com/live/vsource_video/index.m3u8")!

    func testUserOverrideWins() async throws {
        let html = try fixture("homepage-sample.html")
        let client = MockHTTPClient(stubs: [
            site.absoluteString: .init(data: Data(html.utf8), status: 200, mime: "text/html"),
        ])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let result = await resolver.resolve(override: "https://example.com/custom/index.m3u8")
        XCTAssertEqual(result.source, .userOverride)
        XCTAssertEqual(result.url.absoluteString, "https://example.com/custom/index.m3u8")
    }

    func testBlankOverrideFallsThroughToDiscovery() async throws {
        let html = try fixture("homepage-sample.html")
        let client = MockHTTPClient(stubs: [
            site.absoluteString: .init(data: Data(html.utf8), status: 200, mime: "text/html"),
        ])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let result = await resolver.resolve(override: "   ")
        XCTAssertEqual(result.source, .discovered)
        XCTAssertEqual(result.url.absoluteString, "https://live-test.thelotradio.com/live/index.m3u8")
        XCTAssertEqual(result.posterURL?.absoluteString, "https://live-test.thelotradio.com/live/latest.png")
    }

    func testInvalidOverrideIsIgnored() async throws {
        let html = try fixture("homepage-sample.html")
        let client = MockHTTPClient(stubs: [
            site.absoluteString: .init(data: Data(html.utf8), status: 200, mime: "text/html"),
        ])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let result = await resolver.resolve(override: "not a url")
        XCTAssertEqual(result.source, .discovered)
    }

    func testFallbackWhenSiteFetchFails() async {
        let client = MockHTTPClient(errors: [site.absoluteString: "offline"])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let result = await resolver.resolve(override: nil)
        XCTAssertEqual(result.source, .fallback)
        XCTAssertEqual(result.url, fallback)
        XCTAssertNotNil(result.discoveryError)
    }

    func testFallbackWhenPageHasNoLiveURL() async {
        let html = "<html><body>no streams here</body></html>"
        let client = MockHTTPClient(stubs: [
            site.absoluteString: .init(data: Data(html.utf8), status: 200, mime: "text/html"),
        ])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let result = await resolver.resolve(override: nil)
        XCTAssertEqual(result.source, .fallback)
        XCTAssertEqual(result.url, fallback)
    }

    func testPreferAudioOnlyUsesAudioVariant() async throws {
        let html = try fixture("homepage-sample.html")
        let master = try fixture("master.m3u8")
        let masterURL = "https://live-test.thelotradio.com/live/index.m3u8"
        let client = MockHTTPClient(stubs: [
            site.absoluteString: .init(data: Data(html.utf8), status: 200, mime: "text/html"),
            masterURL: .init(data: Data(master.utf8), status: 200, mime: "application/vnd.apple.mpegurl"),
        ])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let result = await resolver.resolve(override: nil, preferAudioOnly: true)
        XCTAssertEqual(result.source, .discovered)
        XCTAssertEqual(result.url.absoluteString, "https://live-test.thelotradio.com/live/vaudio/index.m3u8")
    }

    func testFetchSchedule() async throws {
        let html = try fixture("homepage-sample.html")
        let client = MockHTTPClient(stubs: [
            site.absoluteString: .init(data: Data(html.utf8), status: 200, mime: "text/html"),
        ])
        let resolver = StreamResolver(client: client, siteURL: site, fallbackURL: fallback)
        let shows = try await resolver.fetchSchedule()
        XCTAssertEqual(shows.count, 2)
    }

    private func fixture(_ name: String) throws -> String {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")
            ?? Bundle.module.url(forResource: name, withExtension: nil)
        return try String(contentsOf: XCTUnwrap(url), encoding: .utf8)
    }
}
