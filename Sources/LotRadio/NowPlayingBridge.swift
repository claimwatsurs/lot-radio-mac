import Foundation
import MediaPlayer

/// Publishes playback state to macOS Now Playing / media keys. Local only.
@MainActor
final class NowPlayingBridge {
    static let shared = NowPlayingBridge()
    private weak var model: AppModel?
    private var registered = false

    func bind(model: AppModel) {
        self.model = model
        guard !registered else { return }
        registered = true
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.isEnabled = true
        center.pauseCommand.isEnabled = true
        center.togglePlayPauseCommand.isEnabled = true
        center.playCommand.addTarget { [weak self] _ in
            guard let model = self?.model else { return .commandFailed }
            Task { @MainActor in await model.play() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            self?.model?.pause()
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.model?.togglePlayback()
            return .success
        }
    }

    func unbind() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.removeTarget(nil)
        center.pauseCommand.removeTarget(nil)
        center.togglePlayPauseCommand.removeTarget(nil)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        registered = false
        model = nil
    }

    func update() {
        guard let model else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: model.nowPlaying?.title ?? "The Lot Radio",
            MPMediaItemPropertyArtist: "The Lot Radio",
            MPNowPlayingInfoPropertyPlaybackRate: model.isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyIsLiveStream: true,
        ]
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = model.isPlaying ? .playing : .paused
        _ = info
    }
}
