import Foundation

/// Playback phase used by recovery rules. Mirrors the app's player state without UI types.
public enum PlaybackPhase: Equatable, Sendable {
    case idle
    case connecting
    case playing
    case paused
    case reconnecting
    case failed
}

/// Decisions for reconnecting after the network returns, and for applying audio-only immediately.
public enum PlaybackRecovery: Sendable {
    /// True when the path has just become satisfied and a listener who still wants audio
    /// is connecting, retrying, or has already exhausted retries.
    public static func shouldRestartAfterNetworkReturns(
        becameSatisfied: Bool,
        userIntendedToPlay: Bool,
        phase: PlaybackPhase
    ) -> Bool {
        guard becameSatisfied, userIntendedToPlay else { return false }
        switch phase {
        case .connecting, .reconnecting, .failed:
            return true
        case .idle, .playing, .paused:
            return false
        }
    }

    /// Audio-only should retune the current session, and should not start playback from pause or idle.
    public static func shouldApplyAudioOnlyImmediately(
        userIntendedToPlay: Bool,
        phase: PlaybackPhase
    ) -> Bool {
        guard userIntendedToPlay else { return false }
        switch phase {
        case .playing, .connecting, .reconnecting:
            return true
        case .idle, .paused, .failed:
            return false
        }
    }
}

/// What to do after a short stall, instead of tearing down the player immediately.
public enum StallRecovery: Sendable {
    public static let graceInterval: TimeInterval = 5

    public enum ItemHealth: Equatable, Sendable {
        case ready
        case unknown
        case failed
        case gone
    }

    public enum Action: Equatable, Sendable {
        /// The current item is still usable. Call `player.play()` and do not resolve a new URL.
        case resume
        case reconnect
        case ignore
    }

    public static func action(
        userIntendedToPlay: Bool,
        item: ItemHealth,
        alreadyPlaying: Bool
    ) -> Action {
        guard userIntendedToPlay else { return .ignore }
        if alreadyPlaying { return .resume }
        switch item {
        case .gone:
            return .ignore
        case .failed:
            return .reconnect
        case .ready, .unknown:
            return .resume
        }
    }
}
