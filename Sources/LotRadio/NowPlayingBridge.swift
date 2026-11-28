import AppKit
import Foundation
import LotRadioCore
import MediaPlayer

/// Publishes playback state to macOS Now Playing / media keys. Local only.
@MainActor
final class NowPlayingBridge {
    static let shared = NowPlayingBridge()
    private weak var model: AppModel?
    private var registered = false
    private var artwork: NSImage?
    private var didStartPosterFetch = false

    func bind(model: AppModel) {
        self.model = model
        if artwork == nil {
            artwork = Self.placeholderArtwork()
        }
        loadLivePosterIfNeeded()
        guard !registered else {
            update()
            return
        }
        registered = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            guard let model = self?.model else { return .commandFailed }
            Task { @MainActor in
                if model.playbackState == .paused {
                    model.resumeCurrentItem()
                } else if !model.isPlaying {
                    await model.play()
                }
            }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.model?.pause()
            }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                self?.model?.togglePlayback()
            }
            return .success
        }
        update()
    }

    func unbind() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
        let infoCenter = MPNowPlayingInfoCenter.default()
        infoCenter.nowPlayingInfo = nil
        infoCenter.playbackState = .stopped
        registered = false
        model = nil
    }

    func update() {
        guard let model else { return }
        let transport = transportState(for: model)
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: model.nowPlaying?.title ?? "The Lot Radio",
            MPMediaItemPropertyArtist: "The Lot Radio",
            MPNowPlayingInfoPropertyPlaybackRate: PlaybackTransportRate.rate(for: transport),
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyMediaType: NSNumber(value: MPNowPlayingInfoMediaType.video.rawValue),
        ]
        if let artwork {
            let image = artwork
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        let center = MPNowPlayingInfoCenter.default()
        center.nowPlayingInfo = info
        switch transport {
        case .playing:
            center.playbackState = .playing
        case .paused:
            center.playbackState = .paused
        case .stopped:
            center.playbackState = .stopped
        }
    }

    private func transportState(for model: AppModel) -> NowPlayingTransport {
        let hasItem = model.player.currentItem != nil
        let timeControl: ObservedTimeControl
        switch model.player.timeControlStatus {
        case .playing:
            timeControl = .playing
        case .waitingToPlayAtSpecifiedRate:
            timeControl = .waiting
        case .paused:
            timeControl = .paused
        @unknown default:
            timeControl = .paused
        }
        let intends = model.playbackState == .playing
            || model.playbackState == .connecting
            || {
                if case .reconnecting = model.playbackState { return true }
                return false
            }()
        return PlaybackTransportRate.phase(
            timeControl: timeControl,
            hasItem: hasItem,
            userIntendedToPlay: intends && model.playbackState != .paused
        )
    }

    private func loadLivePosterIfNeeded() {
        guard !didStartPosterFetch else { return }
        didStartPosterFetch = true
        let url = LotRadioDefaults.fallbackPosterURL
        Task { [weak self] in
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let image = NSImage(data: data), image.size.width > 8 else { return }
                await MainActor.run {
                    self?.artwork = image
                    self?.update()
                }
            } catch {
                // Keep the local placeholder. Nothing is uploaded.
            }
        }
    }

    private static func placeholderArtwork() -> NSImage {
        let size = NSSize(width: 600, height: 338)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor(calibratedRed: 0.07, green: 0.07, blue: 0.08, alpha: 1).setFill()
        NSRect(origin: .zero, size: size).fill()
        let title = "THE LOT RADIO" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 36, weight: .bold),
            .foregroundColor: NSColor(calibratedRed: 0.93, green: 0.68, blue: 0.28, alpha: 1),
        ]
        let textSize = title.size(withAttributes: attributes)
        title.draw(
            at: NSPoint(x: (size.width - textSize.width) / 2, y: (size.height - textSize.height) / 2),
            withAttributes: attributes
        )
        image.unlockFocus()
        return image
    }
}

enum ObservedTimeControl: Equatable {
    case paused
    case waiting
    case playing
}

enum NowPlayingTransport: Equatable {
    case stopped
    case paused
    case playing
}

enum PlaybackTransportRate {
    static func phase(
        timeControl: ObservedTimeControl,
        hasItem: Bool,
        userIntendedToPlay: Bool
    ) -> NowPlayingTransport {
        guard hasItem else { return userIntendedToPlay ? .playing : .stopped }
        switch timeControl {
        case .playing:
            return .playing
        case .waiting:
            return userIntendedToPlay ? .playing : .paused
        case .paused:
            return .paused
        }
    }

    static func rate(for transport: NowPlayingTransport) -> Double {
        transport == .playing ? 1 : 0
    }
}
