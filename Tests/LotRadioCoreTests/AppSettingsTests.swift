import XCTest
@testable import LotRadioCore

final class AppSettingsTests: XCTestCase {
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
        XCTAssertFalse(store.load().showsDockIcon)
        XCTAssertFalse(store.load().didShowMenuBarHint)
        XCTAssertFalse(store.load().showsVideo)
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

    func testEverySettingPersistsAcrossANewStore() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let store = UserDefaultsSettingsStore(defaults: defaults)
        var saved = AppSettings.default
        saved.volume = 0.33
        saved.isMuted = true
        saved.accentTheme = .ocean
        saved.miniLayout = .compact
        saved.globalShortcutEnabled = false
        saved.showsDockIcon = true
        saved.didShowMenuBarHint = true
        saved.showsVideo = true
        store.save(saved)
        let reloaded = UserDefaultsSettingsStore(defaults: defaults).load()
        XCTAssertEqual(reloaded.volume, 0.33)
        XCTAssertTrue(reloaded.isMuted)
        XCTAssertEqual(reloaded.accentTheme, .ocean)
        XCTAssertEqual(reloaded.miniLayout, .compact)
        XCTAssertFalse(reloaded.globalShortcutEnabled)
        XCTAssertTrue(reloaded.showsDockIcon)
        XCTAssertTrue(reloaded.didShowMenuBarHint)
        XCTAssertTrue(reloaded.showsVideo)
        XCTAssertFalse(reloaded.keepMiniPlayerOnTop)
        defaults.removePersistentDomain(forName: suite)
    }

    func testStalePinIsIgnoredAndDoesNotReopen() {
        let suite = "LotRadioTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set(true, forKey: UserDefaultsSettingsStore.keepOnTopKey)
        defaults.set(true, forKey: UserDefaultsSettingsStore.reopenMiniPlayerKey)
        let store = UserDefaultsSettingsStore(defaults: defaults)
        let loaded = store.load()
        XCTAssertFalse(loaded.keepMiniPlayerOnTop)
        XCTAssertFalse(loaded.reopenPinnedMiniPlayer)
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.keepOnTopKey))
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.reopenMiniPlayerKey))
        XCTAssertFalse(MiniPlayerBehavior.closingWindowStopsPlayback())
        XCTAssertFalse(MiniPlayerBehavior.shouldReopenOnLaunch(pinned: true, wasOpen: true))
        XCTAssertFalse(MiniPlayerBehavior.shouldReopenOnLaunch(pinned: true, wasOpen: false))
        XCTAssertFalse(MiniPlayerBehavior.shouldReopenOnLaunch(pinned: false, wasOpen: true))

        var saved = AppSettings.default
        saved.keepMiniPlayerOnTop = true
        saved.reopenPinnedMiniPlayer = true
        store.save(saved)
        XCTAssertFalse(store.load().keepMiniPlayerOnTop)
        XCTAssertFalse(store.load().reopenPinnedMiniPlayer)
        XCTAssertNil(defaults.object(forKey: UserDefaultsSettingsStore.keepOnTopKey))
        defaults.removePersistentDomain(forName: suite)
    }
}
