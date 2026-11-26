import AppKit
import AVFoundation
import SwiftUI

/// A rounded AVPlayerLayer hosted in SwiftUI. Shares the app's single AVPlayer.
struct VideoSurface: NSViewRepresentable {
    let player: AVPlayer
    var gravity: AVLayerVideoGravity = .resizeAspectFill

    func makeNSView(context: Context) -> PlayerView {
        let view = PlayerView()
        view.wantsLayer = true
        view.playerLayer.player = player
        view.playerLayer.videoGravity = gravity
        view.playerLayer.backgroundColor = CGColor(gray: 0.05, alpha: 1)
        view.playerLayer.cornerRadius = 0
        view.playerLayer.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: PlayerView, context: Context) {
        if nsView.playerLayer.player !== player {
            nsView.playerLayer.player = player
        }
        nsView.playerLayer.videoGravity = gravity
    }

    final class PlayerView: NSView {
        let playerLayer = AVPlayerLayer()

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            wantsLayer = true
            layer?.addSublayer(playerLayer)
        }

        required init?(coder: NSCoder) {
            super.init(coder: coder)
            wantsLayer = true
            layer?.addSublayer(playerLayer)
        }

        override func layout() {
            super.layout()
            playerLayer.frame = bounds
        }
    }
}
