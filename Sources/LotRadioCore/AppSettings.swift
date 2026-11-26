import Foundation

/// User-configurable settings stored in UserDefaults (local only).
public struct AppSettings: Equatable, Sendable {
    public var volume: Double
    public var isMuted: Bool
    /// When true, the floating player stays above other windows and full-screen apps.
    public var keepMiniPlayerOnTop: Bool
    /// Restored on the next launch only if the player was pinned and still open at quit.
    public var reopenPinnedMiniPlayer: Bool
    public var accentTheme: AccentTheme
    public var miniLayout: MiniPlayerLayout
    /// Cmd-Shift-L stays registered while this is on.
    public var globalShortcutEnabled: Bool
    /// When true, the app also shows a Dock icon.
    public var showsDockIcon: Bool
    /// The menu-bar hint has already been shown once.
    public var didShowMenuBarHint: Bool

    public static let `default` = AppSettings(
        volume: 0.85,
        isMuted: false,
        keepMiniPlayerOnTop: true,
        reopenPinnedMiniPlayer: false,
        accentTheme: .lotYellow,
        miniLayout: .video,
        globalShortcutEnabled: true,
        showsDockIcon: false,
        didShowMenuBarHint: false
    )

    public init(
        volume: Double = 0.85,
        isMuted: Bool = false,
        keepMiniPlayerOnTop: Bool = true,
        reopenPinnedMiniPlayer: Bool = false,
        accentTheme: AccentTheme = .lotYellow,
        miniLayout: MiniPlayerLayout = .video,
        globalShortcutEnabled: Bool = true,
        showsDockIcon: Bool = false,
        didShowMenuBarHint: Bool = false
    ) {
        self.volume = VolumeControl.clamped(volume)
        self.isMuted = isMuted
        self.keepMiniPlayerOnTop = keepMiniPlayerOnTop
        self.reopenPinnedMiniPlayer = reopenPinnedMiniPlayer
        self.accentTheme = accentTheme
        self.miniLayout = miniLayout
        self.globalShortcutEnabled = globalShortcutEnabled
        self.showsDockIcon = showsDockIcon
        self.didShowMenuBarHint = didShowMenuBarHint
    }
}

public protocol SettingsStore: AnyObject {
    func load() -> AppSettings
    func save(_ settings: AppSettings)
    func purgeRetiredKeys()
}

public final class UserDefaultsSettingsStore: SettingsStore, @unchecked Sendable {
    /// Retired. Deleted on launch. The resolver no longer reads it.
    public static let overrideKey = "LotRadio.overrideStreamURL"
    public static let volumeKey = "LotRadio.volume"
    /// Retired. Deleted on launch. The resolver no longer reads it.
    public static let audioOnlyKey = "LotRadio.preferAudioOnly"
    public static let mutedKey = "LotRadio.isMuted"
    public static let keepOnTopKey = "LotRadio.keepMiniPlayerOnTop"
    public static let reopenMiniPlayerKey = "LotRadio.reopenPinnedMiniPlayer"
    public static let accentKey = "LotRadio.accentTheme"
    public static let layoutKey = "LotRadio.miniLayout"
    public static let shortcutKey = "LotRadio.globalShortcutEnabled"
    public static let dockIconKey = "LotRadio.showsDockIcon"
    public static let menuBarHintKey = "LotRadio.didShowMenuBarHint"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        purgeRetiredKeys()
        let volume: Double
        if defaults.object(forKey: Self.volumeKey) == nil {
            volume = AppSettings.default.volume
        } else {
            volume = defaults.double(forKey: Self.volumeKey)
        }
        return AppSettings(
            volume: volume,
            isMuted: defaults.bool(forKey: Self.mutedKey),
            keepMiniPlayerOnTop: defaults.object(forKey: Self.keepOnTopKey) == nil
                ? true
                : defaults.bool(forKey: Self.keepOnTopKey),
            reopenPinnedMiniPlayer: defaults.bool(forKey: Self.reopenMiniPlayerKey),
            accentTheme: AccentTheme(rawValue: defaults.string(forKey: Self.accentKey) ?? "") ?? .lotYellow,
            miniLayout: MiniPlayerLayout(rawValue: defaults.string(forKey: Self.layoutKey) ?? "") ?? .video,
            globalShortcutEnabled: defaults.object(forKey: Self.shortcutKey) == nil
                ? true
                : defaults.bool(forKey: Self.shortcutKey),
            showsDockIcon: defaults.bool(forKey: Self.dockIconKey),
            didShowMenuBarHint: defaults.bool(forKey: Self.menuBarHintKey)
        )
    }

    public func save(_ settings: AppSettings) {
        defaults.set(settings.volume, forKey: Self.volumeKey)
        defaults.set(settings.isMuted, forKey: Self.mutedKey)
        defaults.set(settings.keepMiniPlayerOnTop, forKey: Self.keepOnTopKey)
        defaults.set(settings.reopenPinnedMiniPlayer, forKey: Self.reopenMiniPlayerKey)
        defaults.set(settings.accentTheme.rawValue, forKey: Self.accentKey)
        defaults.set(settings.miniLayout.rawValue, forKey: Self.layoutKey)
        defaults.set(settings.globalShortcutEnabled, forKey: Self.shortcutKey)
        defaults.set(settings.showsDockIcon, forKey: Self.dockIconKey)
        defaults.set(settings.didShowMenuBarHint, forKey: Self.menuBarHintKey)
        purgeRetiredKeys()
    }

    public func purgeRetiredKeys() {
        defaults.removeObject(forKey: Self.overrideKey)
        defaults.removeObject(forKey: Self.audioOnlyKey)
    }
}

public enum MiniPlayerBehavior: Sendable {
    /// Closing the window or the popover never stops the stream.
    public static func closingWindowStopsPlayback() -> Bool { false }

    /// Reopen only when the player was both pinned and still open at quit.
    public static func shouldReopenOnLaunch(pinned: Bool, wasOpen: Bool) -> Bool {
        pinned && wasOpen
    }
}
