import XCTest
@testable import LotRadioCore

final class SpotifyAndScheduleTests: XCTestCase {
    func testArtistSplitting() {
        XCTAssertEqual(
            SpotifyLookup.splitArtists("Nicola Cruz & Cosmic JD"),
            ["Nicola Cruz", "Cosmic JD"]
        )
        XCTAssertEqual(SpotifyLookup.splitArtists("A b2b B"), ["A", "B"])
        XCTAssertEqual(SpotifyLookup.splitArtists("A x B"), ["A", "B"])
        XCTAssertEqual(SpotifyLookup.splitArtists("A, B"), ["A", "B"])
        XCTAssertEqual(SpotifyLookup.splitArtists("AxB"), ["AxB"])
    }

    func testSearchAndShareURLs() {
        XCTAssertEqual(MediaSearch.contextualQuery(name: "Nicola Cruz", showTitle: nil), "Nicola Cruz DJ")
        XCTAssertEqual(
            MediaSearch.contextualQuery(name: "Nicola Cruz", showTitle: "Night Shift"),
            "Nicola Cruz Night Shift"
        )
        let youtube = MediaSearch.youtube(query: "Nicola Cruz DJ")
        XCTAssertEqual(
            youtube.absoluteString,
            "https://www.youtube.com/results?search_query=Nicola%20Cruz%20DJ"
        )
        let soundcloud = MediaSearch.soundcloud(query: "House")
        XCTAssertEqual(soundcloud.absoluteString, "https://soundcloud.com/search?q=House")
        let page = MediaSearch.showPage(
            in: "Listen https://www.thelotradio.com/shows/bright-patterns tonight",
            fields: []
        )
        XCTAssertEqual(page?.absoluteString, "https://www.thelotradio.com/shows/bright-patterns")
        XCTAssertNil(MediaSearch.showPage(in: "https://www.thelotradio.com/", fields: []))
        XCTAssertNil(MediaSearch.showPage(in: nil, fields: ["http://www.thelotradio.com/shows/night"]))
        XCTAssertNil(MediaSearch.showPage(in: "http://www.thelotradio.com/shows/nope", fields: []))
        XCTAssertEqual(
            MediaSearch.showPage(
                in: nil,
                fields: ["http://www.thelotradio.com/shows/nope", "https://www.thelotradio.com/shows/yes"]
            )?.absoluteString,
            "https://www.thelotradio.com/shows/yes"
        )
        XCTAssertEqual(
            MediaSearch.shareMessage(showTitle: "Night Shift", artists: ["Nicola Cruz", "Cosmic JD"]),
            "Nicola Cruz, Cosmic JD — Night Shift on The Lot Radio"
        )
    }

    func testSpotifyURLBuilding() {
        let app = SpotifyLookup.artistURL(name: "Nicola Cruz", appInstalled: true)
        XCTAssertEqual(app.absoluteString, "spotify:search:Nicola%20Cruz")
        let web = SpotifyLookup.artistURL(name: "Nicola Cruz", appInstalled: false)
        XCTAssertEqual(web.absoluteString, "https://open.spotify.com/search/Nicola%20Cruz/artists")
        let genre = SpotifyLookup.genreURL("House", appInstalled: false)
        XCTAssertTrue(genre.absoluteString.hasPrefix("https://open.spotify.com/search/"))
        XCTAssertTrue(genre.absoluteString.hasSuffix("/playlists"))
        XCTAssertTrue(genre.absoluteString.contains("House"))
        let genreApp = SpotifyLookup.genreURL("IDM", appInstalled: true)
        XCTAssertTrue(genreApp.absoluteString.hasPrefix("spotify:search:"))
        XCTAssertTrue(genreApp.absoluteString.contains("IDM"))
    }

    func testLiveHomepageArtistsAndGenres() throws {
        let html = try fixture("live-homepage-snippet.html")
        let shows = SiteParsing.shows(in: html)
        let rest = try XCTUnwrap(shows.first { $0.title == "RESTREAM" })
        XCTAssertTrue(rest.genres.isEmpty)
        XCTAssertTrue(rest.artists.isEmpty)
        let bright = try XCTUnwrap(shows.first { $0.title.contains("Bright Patterns") })
        XCTAssertEqual(bright.artists, ["Vicki Siolos"])
        XCTAssertTrue(bright.genres.contains("Ambient"))
        XCTAssertTrue(bright.genres.contains("IDM"))
        XCTAssertNotNil(bright.blurb)
        let rip = try XCTUnwrap(shows.first { $0.title == "RIP Magic" })
        XCTAssertTrue(rip.genres.contains("Trip Hop"))
        XCTAssertTrue(rip.genres.contains("Electronica"))
    }

    func testScheduleGroupsByLocalDayAndFindsNext() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let early = Show(id: "a", title: "Early", start: date("2026-11-12T23:30:00-05:00"), end: date("2026-11-13T01:00:00-05:00"))
        let later = Show(id: "b", title: "Later", start: date("2026-11-13T10:00:00-05:00"), end: date("2026-11-13T12:00:00-05:00"))
        let days = ScheduleBoard.days(in: [later, early], calendar: calendar)
        XCTAssertEqual(days.map(\.id), ["2026-11-12", "2026-11-13"])
        var tokyo = calendar
        tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        let tokyoDays = ScheduleBoard.days(in: [early], calendar: tokyo)
        XCTAssertEqual(tokyoDays.map(\.id), ["2026-11-13"])
        let now = date("2026-11-12T23:45:00-05:00")
        XCTAssertEqual(SiteParsing.currentShow(in: [early, later], at: now)?.id, "a")
        XCTAssertEqual(ScheduleBoard.nextShow(in: [early, later], at: now)?.id, "b")
    }

    func testThemeAndLayoutPersist() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = UserDefaultsSettingsStore(defaults: defaults)
        XCTAssertEqual(store.load().accentTheme, .lotYellow)
        XCTAssertEqual(store.load().miniLayout, .video)
        var saved = AppSettings.default
        saved.accentTheme = .ocean
        saved.miniLayout = .compact
        store.save(saved)
        XCTAssertEqual(store.load().accentTheme, .ocean)
        XCTAssertEqual(store.load().miniLayout, .compact)
        defaults.removePersistentDomain(forName: suite)
    }

    private func fixture(_ name: String) throws -> String {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")
            ?? Bundle.module.url(forResource: name, withExtension: nil)
        return try String(contentsOf: XCTUnwrap(url), encoding: .utf8)
    }

    private func date(_ raw: String) -> Date {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)!
    }
}
