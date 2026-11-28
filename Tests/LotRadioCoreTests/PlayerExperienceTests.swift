import Foundation
import XCTest
@testable import LotRadioCore

final class PlayerExperienceTests: XCTestCase {
    func testMenuItemsAreStable() {
        let first = PlayerMenuModel.items().map(\.id)
        let second = PlayerMenuModel.items().map(\.id)
        XCTAssertEqual(first, second)
        XCTAssertEqual(first, [
            .share, .miniPlayer, .fullScreen, .schedule, .theme, .dock, .shortcut, .showInfo, .website, .about, .quit,
        ])
        XCTAssertEqual(
            PlayerMenuModel.items().filter(\.opensSubmenu).map(\.id),
            [.share, .theme, .showInfo, .about]
        )
        XCTAssertEqual(PlayerMenuModel.items().first { $0.id == .theme }?.title, "Theme")
        XCTAssertFalse(PlayerMenuModel.items().contains { $0.title == "Layout" || $0.title == "Themes" || $0.title == "Show video" })
        XCTAssertFalse(PlayerMenuModel.items(for: .fullScreen).contains { $0.id == .fullScreen })
        XCTAssertTrue(PlayerMenuModel.items(for: .fullScreen).contains { $0.id == .miniPlayer })
        XCTAssertTrue(PlayerMenuModel.items(for: .main).contains { $0.id == .miniPlayer })
        XCTAssertTrue(PlayerMenuModel.items(for: .main).contains { $0.id == .fullScreen })
        XCTAssertTrue(PlayerMenuModel.items(for: .mini).contains { $0.id == .fullScreen })
        XCTAssertTrue(PlayerMenuModel.items(for: .mini).contains { $0.id == .miniPlayer })
        XCTAssertFalse(PlayerMenuModel.items().contains { $0.title.localizedCaseInsensitiveContains("airplay") })
        XCTAssertFalse(PlayerMenuModel.items().contains { $0.title.localizedCaseInsensitiveContains("pin") })
        XCTAssertEqual(PlayerMenuModel.sections().map(\.name), ["Share", "Player", "Lot Radio", "Quit"])
    }

    func testDockLockoutRefusesHidingBothEntrances() {
        XCTAssertFalse(DockLockout.canTurnDockOff(menuBarIconOnScreen: false))
        XCTAssertTrue(DockLockout.canTurnDockOff(menuBarIconOnScreen: true))
        XCTAssertTrue(DockLockout.refusal.contains("Dock"))
    }

    func testFullScreenBarAutoHidesUnlessHeld() {
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertTrue(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(1.9),
            lastActivity: start,
            hovering: false,
            menuOpen: false,
            voiceOver: false
        ))
        XCTAssertFalse(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(2),
            lastActivity: start,
            hovering: false,
            menuOpen: false,
            voiceOver: false
        ))
        XCTAssertTrue(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(9),
            lastActivity: start,
            hovering: true,
            menuOpen: false,
            voiceOver: false
        ))
        XCTAssertTrue(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(9),
            lastActivity: start,
            hovering: false,
            menuOpen: true,
            voiceOver: false
        ))
        XCTAssertTrue(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(9),
            lastActivity: start,
            hovering: false,
            menuOpen: false,
            voiceOver: true
        ))
        XCTAssertFalse(FullScreenChromeTimer.animatesFade(reduceMotion: true))
        XCTAssertTrue(FullScreenChromeTimer.animatesFade(reduceMotion: false))
        XCTAssertEqual(FullScreenChromeTimer.hideAfter, 2)
    }

    func testShowVideoDefaultsOffAndFullScreenTemporarilyOwnsThePicture() {
        var presentation = VideoPresentation()
        XCTAssertNil(presentation.owner)
        XCTAssertFalse(presentation.decodesVideo)
        presentation.fullScreen = true
        XCTAssertEqual(presentation.owner, .fullScreen)
        presentation.miniVisible = true
        XCTAssertEqual(presentation.owner, .fullScreen)
        presentation.fullScreen = false
        XCTAssertEqual(presentation.owner, .mini)
        presentation.miniVisible = false
        presentation.showsVideo = true
        XCTAssertNil(presentation.owner)
        XCTAssertTrue(MainWindowMetrics.isSixteenByNine(width: MainWindowMetrics.width, height: MainWindowMetrics.videoHeight))
        XCTAssertEqual(MainWindowMetrics.videoWindowHeight, MainWindowMetrics.titleBarHeight + MainWindowMetrics.videoHeight)
        XCTAssertGreaterThanOrEqual(MainWindowMetrics.width, 360)
        let clamped = MiniPlayerMetrics.size(forWidth: 40)
        XCTAssertEqual(clamped.width, MiniPlayerMetrics.minWidth)
        XCTAssertEqual(clamped.height, MiniPlayerMetrics.minHeight)
        let videoHeight = clamped.height - MiniPlayerMetrics.barHeight
        XCTAssertEqual(videoHeight, MiniPlayerMetrics.videoMinHeight)
        XCTAssertTrue(MiniPlayerMetrics.isSixteenByNine(width: clamped.width, height: videoHeight))
        XCTAssertGreaterThanOrEqual(videoHeight, 200)
    }

    func testBarStaysUpWhileScheduleOrTheSettingsMenuIsOpen() {
        let start = Date(timeIntervalSince1970: 1_000)
        let later = start.addingTimeInterval(9)
        for pair in [(true, false), (false, true), (true, true)] {
            let held = FullScreenChromeTimer.holdsBar(scheduleOpen: pair.0, settingsMenuOpen: pair.1)
            XCTAssertTrue(held)
            XCTAssertTrue(FullScreenChromeTimer.isBarVisible(
                now: later,
                lastActivity: start,
                hovering: false,
                menuOpen: held,
                voiceOver: false
            ))
        }
        XCTAssertFalse(FullScreenChromeTimer.holdsBar(scheduleOpen: false, settingsMenuOpen: false))
        XCTAssertFalse(FullScreenChromeTimer.isBarVisible(
            now: later,
            lastActivity: start,
            hovering: false,
            menuOpen: false,
            voiceOver: false
        ))
    }

    func testStillPointerOverTheVideoHidesTheBar() {
        let start = Date(timeIntervalSince1970: 1_000)
        XCTAssertFalse(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(2),
            lastActivity: start,
            hovering: false,
            menuOpen: false,
            voiceOver: false
        ))
        XCTAssertTrue(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(2.5),
            lastActivity: start.addingTimeInterval(1),
            hovering: false,
            menuOpen: false,
            voiceOver: false
        ))
        XCTAssertFalse(FullScreenChromeTimer.animatesFade(reduceMotion: true))
        XCTAssertFalse(FullScreenChromeTimer.isBarVisible(
            now: start.addingTimeInterval(3),
            lastActivity: start,
            hovering: false,
            menuOpen: false,
            voiceOver: false
        ))
    }

    func testLiveStatusColors() {
        XCTAssertEqual(OnAirSwatch.forStatus(.live), .live)
        XCTAssertEqual(OnAirSwatch.forStatus(.restream), .restream)
        XCTAssertEqual(OnAirSwatch.forStatus(.offline), .offline)
        XCTAssertEqual(OnAirSwatch.forStatus(.reconnecting), .offline)
        XCTAssertGreaterThan(OnAirSwatch.live.green, OnAirSwatch.live.red)
        XCTAssertGreaterThan(OnAirSwatch.restream.red, OnAirSwatch.restream.blue)
        XCTAssertEqual(OnAirSwatch.offline.red, OnAirSwatch.offline.green)
    }

    func testCentralTimeLabelDropsStandardOrDaylight() {
        let chicago = TimeZone(identifier: "America/Chicago")!
        let winter = ISO8601DateFormatter().date(from: "2026-01-15T18:00:00Z")!
        let summer = ISO8601DateFormatter().date(from: "2026-07-15T18:00:00Z")!
        XCTAssertEqual(ScheduleBoardListing.timeZoneNote(chicago, at: winter), "Times in CT")
        XCTAssertEqual(ScheduleBoardListing.timeZoneNote(chicago, at: summer), "Times in CT")
        let newYork = TimeZone(identifier: "America/New_York")!
        XCTAssertEqual(ScheduleBoardListing.shortZoneName(newYork, at: winter), "ET")
    }

    func testClosingTheMiniPlayerHidesItWithoutStoppingAudio() {
        let playing = MiniPlayerClose.hide(wasPlaying: true)
        XCTAssertFalse(playing.windowVisible)
        XCTAssertTrue(playing.keepsPlayback)
        let paused = MiniPlayerClose.hide(wasPlaying: false)
        XCTAssertFalse(paused.windowVisible)
        XCTAssertFalse(paused.keepsPlayback)
        XCTAssertEqual(MiniPlayerClose.accessibilityLabel, "Close")
        XCTAssertFalse(MiniPlayerBehavior.closingWindowStopsPlayback())
    }

    func testStaffPicksRestreamIsNotLive() throws {
        let html = """
        <html><script>{"schedule":[
        {"id":"picks","summary":"Staff Picks Restream","description":"","start":"2026-11-26T14:00:00Z","end":"2026-11-27T04:00:00Z"}
        ]}</script></html>
        """
        let title = try XCTUnwrap(SiteParsing.shows(in: html).first?.title)
        XCTAssertEqual(title, "Staff Picks Restream")
        XCTAssertTrue(OnAirStatus.isRestreamTitle(title))
        XCTAssertTrue(OnAirStatus.isRestreamTitle("RESTREAM"))
        XCTAssertFalse(OnAirStatus.isRestreamTitle("Restreamed"))
        XCTAssertFalse(OnAirStatus.isRestreamTitle("Night Shift"))
        XCTAssertEqual(OnAirStatus.make(isPlaying: true, isReconnecting: false, showTitle: title), .restream)
    }

    func testSingleRestreamSlotAndMidnightRollover() throws {
        let html = """
        <html><script>{"schedule":[
        {"id":"restream","summary":"RESTREAM","description":"","start":"2026-11-26T14:00:00Z","end":"2026-11-27T04:00:00Z"},
        {"id":"night","summary":"Night Shift","description":"with Nicola Cruz","start":"2026-11-27T04:00:00Z","end":"2026-11-27T07:00:00Z"},
        {"id":"morning","summary":"Morning Cycle","description":"","start":"2026-11-27T15:00:00Z","end":"2026-11-27T17:00:00Z"}
        ]}</script></html>
        """
        let shows = SiteParsing.shows(in: html)
        XCTAssertEqual(shows.map(\.title), ["RESTREAM", "Night Shift", "Morning Cycle"])
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: -5 * 3600)!
        let duringRestream = ISO8601DateFormatter().date(from: "2026-11-26T18:00:00Z")!
        let restreamDay = ScheduleBoardListing.today(in: shows, at: duringRestream, calendar: calendar)
        XCTAssertEqual(restreamDay.map(\.show.title), ["RESTREAM", "Night Shift"])
        XCTAssertEqual(restreamDay.map(\.role), [.live, .upNext])
        XCTAssertEqual(shows.filter { $0.title == "RESTREAM" }.count, 1)
        let afterMidnight = ISO8601DateFormatter().date(from: "2026-11-27T05:00:00Z")!
        let rolled = ScheduleBoardListing.today(in: shows, at: afterMidnight, calendar: calendar)
        XCTAssertEqual(rolled.map(\.role), [.live, .upNext])
        XCTAssertEqual(rolled.map(\.show.title), ["Night Shift", "Morning Cycle"])
        XCTAssertTrue(OnAirStatus.isRestreamTitle("RESTREAM"))
        XCTAssertEqual(OnAirStatus.make(isPlaying: true, isReconnecting: false, showTitle: "RESTREAM"), .restream)
        XCTAssertEqual(OnAirStatus.make(isPlaying: true, isReconnecting: false, showTitle: "Night Shift"), .live)
        XCTAssertEqual(OnAirStatus.make(isPlaying: false, isReconnecting: true, showTitle: "Night Shift"), .reconnecting)
    }

    func testVideoVariantPrefersTheLargestPicture() throws {
        let master = try fixture("master.m3u8")
        let base = URL(string: "https://live-test.thelotradio.com/live/index.m3u8")!
        let video = SiteParsing.videoVariantURL(in: master, relativeTo: base)
        XCTAssertEqual(video?.absoluteString, "https://live-test.thelotradio.com/live/vsource_video/index.m3u8")
    }

    private func fixture(_ name: String) throws -> String {
        let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures")
            ?? Bundle.module.url(forResource: name, withExtension: nil)
        return try String(contentsOf: XCTUnwrap(url), encoding: .utf8)
    }
}
