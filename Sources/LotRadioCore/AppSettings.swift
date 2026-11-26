import Foundation

/// User-configurable settings stored in UserDefaults (local only).
public struct AppSettings: Equatable, Sendable {
    public var overrideStreamURL: String
    public var volume: Double
    public var preferAudioOnly: Bool

    public static let `default` = AppSettings(overrideStreamURL: "", volume: 0.85, preferAudioOnly: false)

    public init(overrideStreamURL: String = "", volume: Double = 0.85, preferAudioOnly: Bool = false) {
        self.overrideStreamURL = overrideStreamURL
        self.volume = min(1, max(0, volume))
        self.preferAudioOnly = preferAudioOnly
    }

    public var validatedOverride: URL? {
        StreamURLValidation.validated(overrideStreamURL)
    }
}

public protocol SettingsStore: AnyObject {
    func load() -> AppSettings
    func save(_ settings: AppSettings)
}

public final class UserDefaultsSettingsStore: SettingsStore, @unchecked Sendable {
    public static let overrideKey = "LotRadio.overrideStreamURL"
    public static let volumeKey = "LotRadio.volume"
    public static let audioOnlyKey = "LotRadio.preferAudioOnly"

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        let volume: Double
        if defaults.object(forKey: Self.volumeKey) == nil {
            volume = AppSettings.default.volume
        } else {
            volume = defaults.double(forKey: Self.volumeKey)
        }
        return AppSettings(
            overrideStreamURL: defaults.string(forKey: Self.overrideKey) ?? "",
            volume: volume,
            preferAudioOnly: defaults.bool(forKey: Self.audioOnlyKey)
        )
    }

    public func save(_ settings: AppSettings) {
        let trimmed = settings.overrideStreamURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            defaults.removeObject(forKey: Self.overrideKey)
        } else {
            defaults.set(trimmed, forKey: Self.overrideKey)
        }
        defaults.set(settings.volume, forKey: Self.volumeKey)
        defaults.set(settings.preferAudioOnly, forKey: Self.audioOnlyKey)
    }
}
