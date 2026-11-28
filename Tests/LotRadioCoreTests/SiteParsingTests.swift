import Foundation
import XCTest
@testable import LotRadioCore

final class SiteParsingTests: XCTestCase {
    func testPrefersOfficialMasterPlaylistAndIgnoresArchiveEpisodes() throws {
        let html = try fixture("homepage-sample.html")
        let urls = SiteParsing.liveStreamURLs(in: html)
        XCTAssertEqual(urls.first?.absoluteString, "https://live-test.thelotradio.com/live/index.m3u8")
        XCTAssertTrue(urls.contains { $0.absoluteString.contains("vsource_video") })
        XCTAssertFalse(urls.contains { $0.path.contains("/episodes/") })
    }

    func testPreferredURLHelper() throws {
        let html = try fixture("homepage-sample.html")
        XCTAssertEqual(
            SiteParsing.preferredLiveStreamURL(in: html)?.absoluteString,
            "https://live-test.thelotradio.com/live/index.m3u8"
        )
    }

    func testPosterURL() throws {
        let html = try fixture("homepage-sample.html")
        XCTAssertEqual(
            SiteParsing.posterURL(in: html)?.absoluteString,
            "https://live-test.thelotradio.com/live/latest.png"
        )
    }

    func testScheduleAndCurrentShow() throws {
        let html = try fixture("homepage-sample.html")
        let shows = SiteParsing.shows(in: html)
        XCTAssertEqual(shows.map(\.title), ["Morning Set", "Afternoon Set"])
        let morning = iso("2026-11-25T10:30:00-05:00")
        let afternoon = iso("2026-11-25T12:00:00-05:00")
        let later = iso("2026-11-25T16:00:00-05:00")
        XCTAssertEqual(SiteParsing.currentShow(in: shows, at: morning)?.title, "Morning Set")
        XCTAssertEqual(SiteParsing.currentShow(in: shows, at: afternoon)?.title, "Afternoon Set")
        XCTAssertNil(SiteParsing.currentShow(in: shows, at: later))
    }

    func testLiveHomepageScheduleKeepsEscapedHTMLQuotes() throws {
        let html = try fixture("live-homepage-snippet.html")
        XCTAssertEqual(
            SiteParsing.preferredLiveStreamURL(in: html)?.absoluteString,
            "https://live-test.thelotradio.com/live/index.m3u8"
        )
        let shows = SiteParsing.shows(in: html)
        XCTAssertEqual(
            shows.map(\.title),
            ["RESTREAM", "7 Years of Bright Patterns with Vicki Siolos", "RIP Magic"]
        )
        let rip = try XCTUnwrap(shows.first { $0.title == "RIP Magic" })
        XCTAssertTrue(rip.descriptionHTML?.contains("href=\"https://www.instagram.com/rip__magic/\"") == true)
        let during = iso("2026-11-12T11:30:00-05:00")
        XCTAssertEqual(SiteParsing.currentShow(in: shows, at: during)?.title, "RIP Magic")
    }

    func testEscapedScheduleJSON() throws {
        let html = try fixture("escaped-homepage.html")
        let shows = SiteParsing.shows(in: html)
        XCTAssertEqual(shows.count, 2)
        XCTAssertEqual(shows[1].title, "Disco Afternoon")
        let during = iso("2026-11-25T13:00:00-05:00")
        XCTAssertEqual(SiteParsing.currentShow(in: shows, at: during)?.id, "live-1")
    }

    func testAudioVariantFromMasterPlaylist() throws {
        let master = try fixture("master.m3u8")
        let base = URL(string: "https://live-test.thelotradio.com/live/index.m3u8")!
        let audio = SiteParsing.audioVariantURL(in: master, relativeTo: base)
        XCTAssertEqual(audio?.absoluteString, "https://live-test.thelotradio.com/live/vaudio/index.m3u8")
    }

    func testHTTPURLScannerStopsAtDelimiters() {
        let text = #"before https://example.com/live/index.m3u8"after and (https://example.com/x.m3u8)"#
        let urls = SiteParsing.httpURLs(in: text)
        XCTAssertEqual(urls, [
            "https://example.com/live/index.m3u8",
            "https://example.com/x.m3u8",
        ])
    }

    private func fixture(_ name: String) throws -> String {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")
            ?? Bundle.module.url(forResource: name, withExtension: nil)
        let resolved = try XCTUnwrap(url, "Missing fixture \(name)")
        return try String(contentsOf: resolved, encoding: .utf8)
    }

    private func iso(_ raw: String) -> Date {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: raw)!
    }
}
