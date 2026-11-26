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

/// User intent plus a generation so a pause cannot be undone by a recovery that was already queued.
public struct PlaybackSessionToken: Equatable, Sendable {
    public var generation: UInt = 0
    public var userWantsPlayback: Bool = false

    public init() {}
}

public enum PlaybackSession: Sendable {
    @discardableResult
    public static func userDidStart(_ token: inout PlaybackSessionToken) -> UInt {
        token.userWantsPlayback = true
        token.generation &+= 1
        return token.generation
    }

    @discardableResult
    public static func userDidPause(_ token: inout PlaybackSessionToken) -> UInt {
        token.userWantsPlayback = false
        token.generation &+= 1
        return token.generation
    }

    /// Recovery must not turn intent back on. It continues only for the generation it started in.
    public static func recoveryMayApply(startedGeneration: UInt, token: PlaybackSessionToken) -> Bool {
        token.userWantsPlayback && token.generation == startedGeneration
    }

    /// Offline waits should not consume a backoff attempt.
    public static func shouldDeferReconnect(pathSatisfied: Bool?) -> Bool {
        pathSatisfied == false
    }

    public static func shouldResumeExistingItem(_ health: StallRecovery.ItemHealth) -> Bool {
        switch health {
        case .ready, .unknown:
            return true
        case .failed, .gone:
            return false
        }
    }
}

public enum VolumeControl: Sendable {
    public static func clamped(_ value: Double) -> Double {
        min(1, max(0, value))
    }

    public static func adjusted(_ current: Double, by delta: Double) -> Double {
        clamped(current + delta)
    }
}
