import AVFoundation
import Combine
import Foundation
import LotRadioCore
import Network
import SwiftUI

enum PlaybackState: Equatable {
    case idle
    case connecting
    case playing
    case paused
    case reconnecting(attempt: Int)
    case failed(String)
}

@MainActor
final class AppModel: ObservableObject {
    @Published var playbackState: PlaybackState = .idle
    @Published var volume: Double
    @Published var nowPlaying: Show?
    @Published var resolved: StreamResolution?
    @Published var settings: AppSettings
    @Published var isMiniPlayerVisible = false
    @Published var schedule: [Show] = []
    @Published var overrideDraft: String
    @Published var overrideError: String?

    let player = AVPlayer()
    let logger: any EventLogging

    private let resolver: StreamResolver
    private let store: SettingsStore
    private let policy: ReconnectPolicy
    private var reconnectAttempt = 0
    private var reconnectTask: Task<Void, Never>?
    private var stallTask: Task<Void, Never>?
    private var scheduleTask: Task<Void, Never>?
    private var itemEndObserver: NSObjectProtocol?
    private var stallObserver: NSObjectProtocol?
    private var statusCancellable: AnyCancellable?
    private var timeControlCancellable: AnyCancellable?
    private var pathMonitor: NWPathMonitor?
    private var lastPathSatisfied: Bool?
    private var userWantsPlayback = false
    private var didStart = false
    private var didShutdown = false

    var isPlaying: Bool {
        if case .playing = playbackState { return true }
        return false
    }

    var statusLine: String {
        switch playbackState {
        case .idle: return "Ready"
        case .connecting: return "Connecting…"
        case .playing: return "On air"
        case .paused: return "Paused"
        case .reconnecting(let attempt): return "Reconnecting… (\(attempt + 1))"
        case .failed(let message): return message
        }
    }

    init(
        resolver: StreamResolver = StreamResolver(),
        store: SettingsStore = UserDefaultsSettingsStore(),
        logger: any EventLogging = FileEventLogger(directory: FileEventLogger.defaultDirectory()),
        policy: ReconnectPolicy = .standard
    ) {
        self.resolver = resolver
        self.store = store
        self.logger = logger
        self.policy = policy
        let loaded = store.load()
        self.settings = loaded
        self.volume = loaded.volume
        self.overrideDraft = loaded.overrideStreamURL
        player.volume = Float(loaded.volume)
        player.automaticallyWaitsToMinimizeStalling = true
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        CrashReporting.install(logger)
        logger.event("app.start")
        NowPlayingBridge.shared.bind(model: self)
        scheduleTask?.cancel()
        scheduleTask = Task { [weak self] in
            await self?.refreshScheduleLoop()
        }
        startPathMonitor()
    }

    func shutdown() {
        guard !didShutdown else { return }
        didShutdown = true
        userWantsPlayback = false
        scheduleTask?.cancel()
        scheduleTask = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        stallTask?.cancel()
        stallTask = nil
        pathMonitor?.cancel()
        pathMonitor = nil
        NowPlayingBridge.shared.unbind()
        clearItemObservers()
        player.pause()
        player.replaceCurrentItem(with: nil)
        logger.event("app.stop")
    }

    func togglePlayback() {
        switch playbackState {
        case .playing:
            pause()
        case .paused, .idle, .failed:
            Task { await play() }
        case .connecting, .reconnecting:
            break
        }
    }

    func play() async {
        reconnectTask?.cancel()
        reconnectTask = nil
        stallTask?.cancel()
        stallTask = nil
        reconnectAttempt = 0
        userWantsPlayback = true
        playbackState = .connecting
        logger.event("play.requested")
        let resolution = await resolver.resolve(
            override: settings.overrideStreamURL,
            preferAudioOnly: settings.preferAudioOnly
        )
        guard userWantsPlayback else { return }
        resolved = resolution
        logger.event("stream.resolved", metadata: [
            "source": resolution.source.rawValue,
            "url": resolution.url.absoluteString,
        ])
        if let discoveryError = resolution.discoveryError {
            logger.error("stream.discovery", message: discoveryError)
        }
        attach(url: resolution.url)
        player.volume = Float(volume)
        player.play()
        NowPlayingBridge.shared.update()
    }

    func pause() {
        userWantsPlayback = false
        reconnectTask?.cancel()
        reconnectTask = nil
        stallTask?.cancel()
        stallTask = nil
        player.pause()
        playbackState = .paused
        logger.event("pause")
        NowPlayingBridge.shared.update()
    }

    func setVolume(_ value: Double) {
        volume = min(1, max(0, value))
        player.volume = Float(volume)
        var next = settings
        next.volume = volume
        settings = next
        store.save(settings)
    }

    func applySettings() {
        let trimmed = overrideDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !StreamURLValidation.isValid(trimmed) {
            overrideError = "Enter a valid https stream address, or leave this blank to auto-discover."
            return
        }
        overrideError = nil
        settings.overrideStreamURL = trimmed
        store.save(settings)
        logger.event("settings.saved", metadata: [
            "hasOverride": String(settings.validatedOverride != nil),
            "audioOnly": String(settings.preferAudioOnly),
        ])
        Task { await play() }
    }

    func setPreferAudioOnly(_ value: Bool) {
        let changed = settings.preferAudioOnly != value
        settings.preferAudioOnly = value
        store.save(settings)
        guard changed else { return }
        logger.event("settings.audioOnly", metadata: ["enabled": String(value)])
        guard PlaybackRecovery.shouldApplyAudioOnlyImmediately(
            userIntendedToPlay: userWantsPlayback,
            phase: phase
        ) else { return }
        Task { await play() }
    }

    func showMiniPlayer() {
        isMiniPlayerVisible = true
        logger.event("miniPlayer.open")
    }

    func hideMiniPlayer() {
        isMiniPlayerVisible = false
        logger.event("miniPlayer.close")
    }

    func retryNow() {
        Task { await play() }
    }

    // MARK: - Private

    private func attach(url: URL) {
        clearItemObservers()
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)

        itemEndObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] notification in
            let info = notification.userInfo
            MainActor.assumeIsolated {
                self?.handleFailure(info)
            }
        }
        stallObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemPlaybackStalled,
            object: item,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.handleStall()
            }
        }
        statusCancellable = item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                if status == .failed {
                    self?.handleFailure(["error": item.error as Any])
                }
            }
        timeControlCancellable = player.publisher(for: \.timeControlStatus)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                self?.handleTimeControl(status)
            }
    }

    private func handleTimeControl(_ status: AVPlayer.TimeControlStatus) {
        switch status {
        case .playing:
            reconnectAttempt = 0
            playbackState = .playing
        case .paused:
            if case .connecting = playbackState { break }
            if case .reconnecting = playbackState { break }
            if case .failed = playbackState { break }
            if player.rate == 0, playbackState == .playing {
                playbackState = .paused
            }
        case .waitingToPlayAtSpecifiedRate:
            if isPlaying || playbackState == .paused {
                // buffering; keep current semantic state unless we were playing
            }
        @unknown default:
            break
        }
    }

    private func handleStall() {
        logger.error("stream.stalled", message: "Playback stalled")
        guard stallTask == nil else { return }
        let item = player.currentItem
        stallTask = Task { [weak self] in
            let nanos = UInt64(StallRecovery.graceInterval * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }
            await self?.finishStallGrace(for: item)
        }
    }

    private func finishStallGrace(for item: AVPlayerItem?) {
        stallTask = nil
        let health: StallRecovery.ItemHealth
        if let item, player.currentItem === item {
            switch item.status {
            case .readyToPlay:
                health = .ready
            case .failed:
                health = .failed
            case .unknown:
                health = .unknown
            @unknown default:
                health = .unknown
            }
        } else {
            health = .gone
        }
        let decision = StallRecovery.action(
            userIntendedToPlay: userWantsPlayback,
            item: health,
            alreadyPlaying: player.timeControlStatus == .playing
        )
        switch decision {
        case .resume:
            logger.event("stream.stall.resumed")
            player.play()
            playbackState = .playing
        case .reconnect:
            scheduleReconnect()
        case .ignore:
            break
        }
    }

    private func handleFailure(_ info: [AnyHashable: Any]?) {
        stallTask?.cancel()
        stallTask = nil
        let message = (info?["error"] as? Error)?.localizedDescription
            ?? (info?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? Error)?.localizedDescription
            ?? "The live stream could not be played."
        logger.error("stream.failed", message: message)
        scheduleReconnect()
    }

    private func scheduleReconnect() {
        guard userWantsPlayback else { return }
        guard policy.shouldRetry(attempt: reconnectAttempt) else {
            playbackState = .failed("The live stream dropped and could not be restored.")
            logger.error("stream.reconnect.gaveUp", message: "Reached retry limit")
            return
        }
        let attempt = reconnectAttempt
        let delay = policy.delay(forAttempt: attempt)
        playbackState = .reconnecting(attempt: attempt)
        logger.event("stream.reconnect", metadata: [
            "attempt": String(attempt + 1),
            "delaySeconds": String(Int(delay)),
        ])
        reconnectTask?.cancel()
        reconnectTask = Task { [weak self] in
            let nanos = UInt64(delay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }
            await self?.resumeAfterFailure()
        }
    }

    private func resumeAfterFailure() async {
        guard userWantsPlayback else { return }
        reconnectAttempt += 1
        let forceRefreshOverride = settings.overrideStreamURL
        let resolution = await resolver.resolve(
            override: forceRefreshOverride,
            preferAudioOnly: settings.preferAudioOnly
        )
        guard userWantsPlayback else { return }
        resolved = resolution
        logger.event("stream.resolved", metadata: [
            "source": resolution.source.rawValue,
            "url": resolution.url.absoluteString,
            "reason": "reconnect",
        ])
        attach(url: resolution.url)
        player.volume = Float(volume)
        player.play()
    }

    private func refreshScheduleLoop() async {
        while !Task.isCancelled {
            do {
                let shows = try await resolver.fetchSchedule()
                schedule = shows
                nowPlaying = SiteParsing.currentShow(in: shows, at: Date())
                NowPlayingBridge.shared.update()
            } catch {
                logger.error("schedule.refresh", message: error.localizedDescription)
            }
            try? await Task.sleep(nanoseconds: 120 * 1_000_000_000)
        }
    }

    private var phase: PlaybackPhase {
        switch playbackState {
        case .idle:
            return .idle
        case .connecting:
            return .connecting
        case .playing:
            return .playing
        case .paused:
            return .paused
        case .reconnecting:
            return .reconnecting
        case .failed:
            return .failed
        }
    }

    private func startPathMonitor() {
        guard pathMonitor == nil else { return }
        let monitor = NWPathMonitor()
        pathMonitor = monitor
        monitor.pathUpdateHandler = { [weak self] path in
            let satisfied = path.status == .satisfied
            Task { @MainActor [weak self] in
                self?.handlePath(satisfied: satisfied)
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.carlosramirez.LotRadio.network"))
    }

    private func handlePath(satisfied: Bool) {
        let previous = lastPathSatisfied
        lastPathSatisfied = satisfied
        let becameSatisfied = satisfied && previous == false
        guard PlaybackRecovery.shouldRestartAfterNetworkReturns(
            becameSatisfied: becameSatisfied,
            userIntendedToPlay: userWantsPlayback,
            phase: phase
        ) else { return }
        logger.event("network.restored")
        reconnectAttempt = 0
        reconnectTask?.cancel()
        reconnectTask = nil
        Task { await play() }
    }

    private func clearItemObservers() {
        if let itemEndObserver {
            NotificationCenter.default.removeObserver(itemEndObserver)
            self.itemEndObserver = nil
        }
        if let stallObserver {
            NotificationCenter.default.removeObserver(stallObserver)
            self.stallObserver = nil
        }
        statusCancellable = nil
        timeControlCancellable = nil
    }
}
