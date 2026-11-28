import AppKit
import AVFoundation
import AVKit
import SwiftUI

/// One AVPlayerLayer for the whole app. Several layers on one player leave the mini player black.
@MainActor
final class SharedPlayerLayer {
    static let shared = SharedPlayerLayer()
    let layer = AVPlayerLayer()
    private weak var host: NSView?

    func claim(view: NSView, player: AVPlayer, gravity: AVLayerVideoGravity) {
        guard view.window?.isVisible == true else { return }
        layer.player = player
        layer.videoGravity = gravity
        layer.backgroundColor = CGColor(gray: 0, alpha: 1)
        view.wantsLayer = true
        layer.removeFromSuperlayer()
        view.layer?.addSublayer(layer)
        host = view
        layer.frame = view.bounds
        view.setAccessibilityIdentifier("video-player")
        view.setAccessibilityValue(layer.player == nil ? "detached" : "attached")
    }

    /// Drop the layer when its host window is gone so the next visible surface can take it.
    func releaseIfHostIsHidden() {
        guard host?.window?.isVisible != true else { return }
        layer.removeFromSuperlayer()
        host = nil
    }

    func releaseIfHost(_ view: NSView) {
        guard host === view else { return }
        layer.removeFromSuperlayer()
        host = nil
    }
}

/// The shared picture, or a defined placeholder when the stream has no video frames.
struct VideoSurface: View {
    let player: AVPlayer
    var gravity: AVLayerVideoGravity = .resizeAspect
    var showsPlaceholder: Bool = false
    var attached: Bool = true
    var generation: Int = 0

    var body: some View {
        ZStack {
            Color.black
            if attached {
                PlayerLayerHost(player: player, gravity: gravity)
                    .id(generation)
            }
            if !attached || showsPlaceholder || player.currentItem == nil {
                NoVideoPlaceholder()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("video-surface")
    }
}

struct NoVideoPlaceholder: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(nsImage: MenuBarIcon.image(isPlaying: false))
                .renderingMode(.template)
                .resizable()
                .frame(width: 28, height: 28)
                .foregroundStyle(Theme.muted)
            Text("No video in this stream")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
                .padding(.horizontal, 16)
        }
        .accessibilityLabel("No video in this stream")
    }
}

private struct PlayerLayerHost: NSViewRepresentable {
    let player: AVPlayer
    var gravity: AVLayerVideoGravity

    func makeNSView(context: Context) -> PlayerHostView {
        let view = PlayerHostView()
        view.player = player
        view.gravity = gravity
        return view
    }

    func updateNSView(_ nsView: PlayerHostView, context: Context) {
        nsView.player = player
        nsView.gravity = gravity
        nsView.claim()
    }

    final class PlayerHostView: NSView {
        var player: AVPlayer?
        var gravity: AVLayerVideoGravity = .resizeAspect

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            claim()
        }

        override func layout() {
            super.layout()
            claim()
        }

        override func removeFromSuperview() {
            SharedPlayerLayer.shared.releaseIfHost(self)
            super.removeFromSuperview()
        }

        func claim() {
            guard let player else { return }
            SharedPlayerLayer.shared.releaseIfHostIsHidden()
            SharedPlayerLayer.shared.claim(view: self, player: player, gravity: gravity)
        }
    }
}

struct AirPlayControl: View {
    @Environment(\.releaseScreenshot) private var releaseScreenshot

    var body: some View {
        Group {
            if releaseScreenshot {
                Image(systemName: "airplayaudio")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
            } else {
                AirPlayButton()
                    .frame(width: 28, height: 28)
            }
        }
        .accessibilityLabel("AirPlay")
    }
}

struct AirPlayButton: NSViewRepresentable {
    func makeNSView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.setRoutePickerButtonColor(.white, for: .normal)
        picker.setRoutePickerButtonColor(.white, for: .normalHighlighted)
        return picker
    }

    func updateNSView(_ nsView: AVRoutePickerView, context: Context) {}
}
