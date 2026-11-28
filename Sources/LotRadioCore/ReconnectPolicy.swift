import Foundation

/// Exponential backoff for stream reconnects. Attempt 0 is the first retry after a failure.
public struct ReconnectPolicy: Equatable, Sendable {
    public var maxAttempts: Int
    public var initialDelay: TimeInterval
    public var multiplier: Double
    public var maxDelay: TimeInterval

    public static let standard = ReconnectPolicy(
        maxAttempts: 8,
        initialDelay: 1.0,
        multiplier: 2.0,
        maxDelay: 30.0
    )

    public init(maxAttempts: Int, initialDelay: TimeInterval, multiplier: Double, maxDelay: TimeInterval) {
        self.maxAttempts = maxAttempts
        self.initialDelay = initialDelay
        self.multiplier = multiplier
        self.maxDelay = maxDelay
    }

    public func shouldRetry(attempt: Int) -> Bool {
        attempt >= 0 && attempt < maxAttempts
    }

    public func delay(forAttempt attempt: Int) -> TimeInterval {
        let raw = initialDelay * pow(multiplier, Double(max(0, attempt)))
        return min(maxDelay, raw)
    }
}
