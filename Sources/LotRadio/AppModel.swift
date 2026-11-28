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
    @Published var showMenuBarHint = false
    @Published var scheduleError: String?
    @Published var videoMissing = false
    /// Bumped whenever the picture should move to a different surface.
    @Published var videoGeneration = 0
    @Published var isFullScreen = false
    var mainScheduleOpen = false
    @Published var hotkeyNotice: String?
    @Published var dockRefusal: String?
    @Published var menuBarIconOnScreen = true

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
    private var session = PlaybackSessionToken()
    private var didStart = false
    private var didShutdown = false
    private var isTerminating = false
    private var didRestoreMiniPlayer = false
    private var videoCheckTask: Task<Void, Never>?
    private var triedVideoVariant = false
    private var audioStreamURL: URL?
    private var usingVideoRendition = false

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
        store.purgeRetiredKeys()
        self.settings = loaded
        self.volume = loaded.volume
        player.volume = Float(loaded.volume)
        player.isMuted = loaded.isMuted
        player.automaticallyWaitsToMinimizeStalling = true
    }

    private var userWantsPlayback: Bool {
        session.userWantsPlayback
    }

    func start() {
        guard !didStart else { return }
        didStart = true
        CrashReporting.install(logger)
        store.purgeRetiredKeys()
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
        PlaybackSession.userDidPause(&session)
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
        if isPlaying {
            pause()
            return
        }
        if playbackState == .paused, PlaybackSession.shouldResumeExistingItem(currentItemHealth) {
            resumeCurrentItem()
            return
        }
        Task { await play() }
    }

    func play() async {
        let generation = PlaybackSession.userDidStart(&session)
        await resolveAndStart(generation: generation)
    }

    /// Retune or reconnect without turning playback back on after a pause.
    private func recoverPlayback() async {
        let generation = session.generation
        guard PlaybackSession.recoveryMayApply(startedGeneration: generation, token: session) else { return }
        await resolveAndStart(generation: generation)
    }

    private func resolveAndStart(generation: UInt) async {
        reconnectTask?.cancel()
        reconnectTask = nil
        stallTask?.cancel()
        stallTask = nil
        reconnectAttempt = 0
        guard PlaybackSession.recoveryMayApply(startedGeneration: generation, token: session) else { return }
        playbackState = .connecting
        logger.event("play.requested")
        let resolution = await resolver.resolve()
        guard PlaybackSession.recoveryMayApply(startedGeneration: generation, token: session) else { return }
        resolved = resolution
        audioStreamURL = resolution.url
        usingVideoRendition = false
        logger.event("stream.resolved", metadata: [
            "source": resolution.source.rawValue,
            "url": resolution.url.absoluteString,
        ])
        if let discoveryError = resolution.discoveryError {
            logger.error("stream.discovery", message: discoveryError)
        }
        attach(url: resolution.url)
        applyOutput()
        player.play()
        NowPlayingBridge.shared.update()
    }

    func pause() {
        PlaybackSession.userDidPause(&session)
        reconnectTask?.cancel()
        reconnectTask = nil
        stallTask?.cancel()
        stallTask = nil
        player.pause()
        playbackState = .paused
        logger.event("pause")
        NowPlayingBridge.shared.update()
    }

    /// Continue the current item. Does not rediscover the stream URL.
    func resumeCurrentItem() {
        guard PlaybackSession.shouldResumeExistingItem(currentItemHealth) else {
            Task { await play() }
            return
        }
        PlaybackSession.userDidStart(&session)
        reconnectTask?.cancel()
        reconnectTask = nil
        stallTask?.cancel()
        stallTask = nil
        applyOutput()
        player.play()
        playbackState = .playing
        logger.event("play.resumed")
        NowPlayingBridge.shared.update()
    }

    func setVolume(_ value: Double) {
        volume = VolumeControl.clamped(value)
        var next = settings
        next.volume = volume
        if volume > 0 {
            next.isMuted = false
        }
        settings = next
        store.save(settings)
        applyOutput()
    }

    func adjustVolume(by delta: Double) {
        setVolume(VolumeControl.adjusted(volume, by: delta))
    }

    func toggleMuted() {
        var next = settings
        next.isMuted.toggle()
        settings = next
        store.save(settings)
        applyOutput()
        logger.event("volume.mute", metadata: ["muted": String(settings.isMuted)])
    }

    private func applyOutput() {
        player.volume = Float(volume)
        player.isMuted = settings.isMuted
    }

    /// Called when the player is already visible and should be ordered front again.
    var bringMiniPlayerForward: (() -> Void)?
    var pinChanged: ((Bool) -> Void)?
    var layoutChanged: ((MiniPlayerLayout) -> Void)?
    var shortcutChanged: ((Bool) -> Void)?
    var dockIconChanged: ((Bool) -> Void)?

    func showMiniPlayer() {
        let alreadyVisible = isMiniPlayerVisible
        isMiniPlayerVisible = true
        rememberOpenState()
        notePictureDemandChanged()
        logger.event("miniPlayer.open")
        if alreadyVisible {
            bringMiniPlayerForward?()
        }
    }

    /// Hides the window only. Playback continues.
    /// `keepingPicture` is for the moment full screen takes over, so the audio
    /// rendition is not bounced off and back on.
    func hideMiniPlayer(keepingPicture: Bool = false) {
        isMiniPlayerVisible = false
        if !keepingPicture {
            notePictureDemandChanged()
        }
        if !isTerminating {
            var next = settings
            next.reopenPinnedMiniPlayer = false
            settings = next
            store.save(settings)
        }
        logger.event("miniPlayer.close")
    }

    func setKeepMiniPlayerOnTop(_ on: Bool) {
        _ = on
        var next = settings
        next.keepMiniPlayerOnTop = false
        next.reopenPinnedMiniPlayer = false
        settings = next
        store.save(settings)
        pinChanged?(false)
        logger.event("miniPlayer.pin", metadata: ["on": "false"])
    }

    var windowMetricsChanged: (() -> Void)?

    /// Persisted picture for the menu-bar window. Off is the compact audio bar.
    func setShowsVideo(_ on: Bool) {
        var next = settings
        next.showsVideo = on
        settings = next
        store.save(settings)
        notePictureDemandChanged()
        windowMetricsChanged?()
        logger.event("video.shown", metadata: ["on": String(on)])
    }

    func noteScheduleOpen(_ open: Bool) {
        mainScheduleOpen = open
        windowMetricsChanged?()
    }

    func setFullScreenActive(_ on: Bool) {
        guard isFullScreen != on else { return }
        isFullScreen = on
        notePictureDemandChanged()
    }

    var wantsPicture: Bool {
        VideoPresentation(
            showsVideo: settings.showsVideo,
            miniVisible: isMiniPlayerVisible,
            fullScreen: isFullScreen
        ).decodesVideo
    }

    func notePictureDemandChanged() {
        videoGeneration += 1
        if wantsPicture {
            if isPlaying { scheduleVideoCheck(after: 0.4) }
        } else {
            restoreAudioOnly()
        }
    }

    func setShowsDockIcon(_ on: Bool) {
        if !on && !DockLockout.canTurnDockOff(menuBarIconOnScreen: menuBarIconOnScreen) {
            dockRefusal = DockLockout.refusal
            logger.event("dockIcon.refused")
            return
        }
        dockRefusal = nil
        var next = settings
        next.showsDockIcon = on
        settings = next
        store.save(settings)
        dockIconChanged?(on)
        logger.event("dockIcon", metadata: ["on": String(on)])
    }

    func noteMenuBarHintShown() {
        guard !settings.didShowMenuBarHint else { return }
        var next = settings
        next.didShowMenuBarHint = true
        settings = next
        store.save(settings)
        showMenuBarHint = true
    }

    func dismissMenuBarHint() {
        showMenuBarHint = false
    }

    func setGlobalShortcutEnabled(_ on: Bool) {
        var next = settings
        next.globalShortcutEnabled = on
        settings = next
        store.save(settings)
        shortcutChanged?(on)
        logger.event("hotkey.enabled", metadata: ["on": String(on)])
    }

    func setAccent(_ theme: AccentTheme) {
        var next = settings
        next.accentTheme = theme
        settings = next
        store.save(settings)
    }

    func cycleMiniLayout() {
        let all = MiniPlayerLayout.allCases
        let index = all.firstIndex(of: settings.miniLayout) ?? 0
        setMiniLayout(all[(index + 1) % all.count])
    }

    func setMiniLayout(_ layout: MiniPlayerLayout) {
        var next = settings
        next.miniLayout = layout
        settings = next
        store.save(settings)
        layoutChanged?(layout)
        logger.event("miniPlayer.layout", metadata: ["layout": layout.rawValue])
    }

    func restoreMiniPlayerIfNeeded() {
        guard !didRestoreMiniPlayer else { return }
        didRestoreMiniPlayer = true
        guard MiniPlayerBehavior.shouldReopenOnLaunch(
            pinned: settings.keepMiniPlayerOnTop,
            wasOpen: settings.reopenPinnedMiniPlayer
        ) else { return }
        showMiniPlayer()
    }

    /// Quit no longer restores the mini player from the retired pin flag.
    func noteTermination() {
        isTerminating = true
        var next = settings
        next.keepMiniPlayerOnTop = false
        next.reopenPinnedMiniPlayer = false
        settings = next
        store.save(settings)
    }

    private func rememberOpenState() {}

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
            if wantsPicture { scheduleVideoCheck(after: 5) }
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
        NowPlayingBridge.shared.update()
    }

    private func handleStall() {
        logger.error("stream.stalled", message: "Playback stalled")
        guard stallTask == nil else { return }
        let item = player.currentItem
        stallTask = Task { @MainActor [weak self] in
            let nanos = UInt64(StallRecovery.graceInterval * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanos)
            guard !Task.isCancelled else { return }
            self?.finishStallGrace(for: item)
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
        if PlaybackSession.shouldDeferReconnect(pathSatisfied: lastPathSatisfied) {
            reconnectTask?.cancel()
            reconnectTask = nil
            playbackState = .reconnecting(attempt: reconnectAttempt)
            logger.event("stream.reconnect.waitForPath")
            return
        }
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
        let generation = session.generation
        guard PlaybackSession.recoveryMayApply(startedGeneration: generation, token: session) else { return }
        if PlaybackSession.shouldDeferReconnect(pathSatisfied: lastPathSatisfied) {
            scheduleReconnect()
            return
        }
        reconnectAttempt += 1
        let resolution = await resolver.resolve()
        guard PlaybackSession.recoveryMayApply(startedGeneration: generation, token: session) else { return }
        resolved = resolution
        logger.event("stream.resolved", metadata: [
            "source": resolution.source.rawValue,
            "url": resolution.url.absoluteString,
            "reason": "reconnect",
        ])
        attach(url: resolution.url)
        applyOutput()
        player.play()
        NowPlayingBridge.shared.update()
    }

    private func refreshScheduleLoop() async {
        while !Task.isCancelled {
            do {
                let shows = try await resolver.fetchSchedule()
                schedule = shows
                scheduleError = nil
                let now = Date()
                nowPlaying = SiteParsing.currentShow(in: shows, at: now)
                NowPlayingBridge.shared.update()
                let delay = ScheduleBoard.refreshDelay(shows: shows, now: now)
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                continue
            } catch {
                scheduleError = error.localizedDescription
                logger.error("schedule.refresh", message: error.localizedDescription)
            }
            try? await Task.sleep(nanoseconds: 600 * 1_000_000_000)
        }
    }

    private func scheduleVideoCheck(after seconds: Double) {
        videoCheckTask?.cancel()
        videoCheckTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, self.isPlaying, self.wantsPicture else { return }
            await self.promoteVideoIfNeeded()
        }
    }

    private func restoreAudioOnly() {
        videoCheckTask?.cancel()
        triedVideoVariant = false
        videoMissing = false
        guard usingVideoRendition, let audioStreamURL else { return }
        usingVideoRendition = false
        attach(url: audioStreamURL)
        applyOutput()
        if isPlaying { player.play() }
    }

    /// The master playlist defaults to an audio rendition, so the picture stays black until we select video.
    private func promoteVideoIfNeeded() async {
        guard wantsPicture else { return }
        let size = player.currentItem?.presentationSize ?? .zero
        guard size == .zero else {
            videoMissing = false
            return
        }
        guard !triedVideoVariant, let current = resolved?.url else {
            videoMissing = true
            logger.event("video.missing", metadata: ["reason": "no frames"])
            return
        }
        triedVideoVariant = true
        if current.path.contains("vsource_video") {
            videoMissing = true
            logger.event("video.missing", metadata: ["reason": "variant has no frames"])
            return
        }
        guard let video = await resolver.videoRendition(for: current), video != current else {
            videoMissing = true
            logger.event("video.missing", metadata: ["reason": "no video rendition"])
            return
        }
        logger.event("video.fallback", metadata: ["url": video.absoluteString])
        usingVideoRendition = true
        attach(url: video)
        applyOutput()
        player.play()
        try? await Task.sleep(nanoseconds: 5_000_000_000)
        let again = player.currentItem?.presentationSize ?? .zero
        videoMissing = again == .zero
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
        if !satisfied {
            reconnectTask?.cancel()
            reconnectTask = nil
            return
        }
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
        Task { await recoverPlayback() }
    }

    private var currentItemHealth: StallRecovery.ItemHealth {
        guard let item = player.currentItem else { return .gone }
        switch item.status {
        case .readyToPlay:
            return .ready
        case .failed:
            return .failed
        case .unknown:
            return .unknown
        @unknown default:
            return .unknown
        }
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
