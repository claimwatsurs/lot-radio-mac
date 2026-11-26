import XCTest
@testable import LotRadioCore

final class AppSettingsTests: XCTestCase {
    func testURLValidation() {
        XCTAssertNotNil(StreamURLValidation.validated("https://example.com/live/index.m3u8"))
        XCTAssertNotNil(StreamURLValidation.validated("  https://example.com/a.m3u8  "))
        XCTAssertNil(StreamURLValidation.validated("  http://example.com/a.m3u8  "))
        XCTAssertNil(StreamURLValidation.validated("http://example.com/a.m3u8"))
        XCTAssertFalse(StreamURLValidation.isValid("http://example.com/a.m3u8"))
        XCTAssertNil(StreamURLValidation.validated(""))
        XCTAssertNil(StreamURLValidation.validated("   "))
        XCTAssertNil(StreamURLValidation.validated("ftp://example.com/a.m3u8"))
        XCTAssertNil(StreamURLValidation.validated("not a url"))
        XCTAssertTrue(StreamURLValidation.isValid(""))
        XCTAssertTrue(StreamURLValidation.isValid(nil))
        XCTAssertFalse(StreamURLValidation.isValid("nope"))
    }

    func testSettingsStoreRoundTrip() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = UserDefaultsSettingsStore(defaults: defaults)

        XCTAssertEqual(store.load(), .default)

        var saved = AppSettings.default
        saved.volume = 0.4
        saved.isMuted = true
        saved.keepMiniPlayerOnTop = false
        saved.globalShortcutEnabled = false
        saved.accentTheme = .ocean
        saved.miniLayout = .compact
        store.save(saved)
        XCTAssertEqual(store.load(), saved)
        defaults.removePersistentDomain(forName: suite)
    }

    func testLaunchDeletesRetiredStreamKeys() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set("https://example.com/custom.m3u8", forKey: UserDefaultsSettingsStore.overrideKey)
        defaults.set(true, forKey: UserDefaultsSettingsStore.audioOnlyKey)
        let store = UserDefaultsSettingsStore(defaults: defaults)
        _ = store.load()
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.overrideKey))
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.audioOnlyKey))
        XCTAssertTrue(store.load().globalShortcutEnabled)

        defaults.set("https://example.com/again.m3u8", forKey: UserDefaultsSettingsStore.overrideKey)
        defaults.set(false, forKey: UserDefaultsSettingsStore.audioOnlyKey)
        store.purgeRetiredKeys()
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.overrideKey))
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.audioOnlyKey))
        defaults.removePersistentDomain(forName: suite)
    }

    func testVolumeIsClamped() {
        XCTAssertEqual(AppSettings(volume: 1.8).volume, 1)
        XCTAssertEqual(AppSettings(volume: -0.2).volume, 0)
        XCTAssertEqual(VolumeControl.adjusted(0.95, by: 0.1), 1)
        XCTAssertEqual(VolumeControl.adjusted(0.05, by: -0.1), 0)
    }

    func testMuteAndVolumePersist() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = UserDefaultsSettingsStore(defaults: defaults)
        XCTAssertFalse(store.load().isMuted)
        XCTAssertTrue(store.load().globalShortcutEnabled)
        defaults.set(false, forKey: UserDefaultsSettingsStore.shortcutKey)
        XCTAssertFalse(store.load().globalShortcutEnabled)

        var saved = AppSettings.default
        saved.volume = 0.25
        saved.isMuted = true
        store.save(saved)
        let loaded = store.load()
        XCTAssertEqual(loaded.volume, 0.25)
        XCTAssertTrue(loaded.isMuted)
        defaults.removePersistentDomain(forName: suite)
    }

    func testKeepOnTopDefaultsOnAndReopenRequiresBoth() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = UserDefaultsSettingsStore(defaults: defaults)
        XCTAssertTrue(store.load().keepMiniPlayerOnTop)
        XCTAssertFalse(store.load().reopenPinnedMiniPlayer)
        XCTAssertFalse(MiniPlayerBehavior.closingWindowStopsPlayback())
        XCTAssertFalse(MiniPlayerBehavior.shouldReopenOnLaunch(pinned: true, wasOpen: false))
        XCTAssertFalse(MiniPlayerBehavior.shouldReopenOnLaunch(pinned: false, wasOpen: true))
        XCTAssertTrue(MiniPlayerBehavior.shouldReopenOnLaunch(pinned: true, wasOpen: true))

        var saved = AppSettings.default
        saved.keepMiniPlayerOnTop = true
        saved.reopenPinnedMiniPlayer = true
        store.save(saved)
        let loaded = store.load()
        XCTAssertTrue(loaded.keepMiniPlayerOnTop)
        XCTAssertTrue(loaded.reopenPinnedMiniPlayer)

        saved.keepMiniPlayerOnTop = false
        saved.reopenPinnedMiniPlayer = false
        store.save(saved)
        XCTAssertFalse(store.load().keepMiniPlayerOnTop)
        XCTAssertFalse(store.load().reopenPinnedMiniPlayer)
        defaults.removePersistentDomain(forName: suite)
    }
}
