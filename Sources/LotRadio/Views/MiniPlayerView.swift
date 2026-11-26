import AppKit
import SwiftUI

@MainActor
final class MiniPlayerChrome: ObservableObject {
    @Published var pointerInside = false
    @Published var adjustingVolume = false
}

struct MiniPlayerView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var chrome: MiniPlayerChrome

    private var showControls: Bool {
        chrome.pointerInside || chrome.adjustingVolume
    }

    var body: some View {
        ZStack {
            VideoSurface(player: model.player, gravity: .resizeAspect)

            VStack {
                HStack {
                    Button {
                        model.setKeepMiniPlayerOnTop(!model.settings.keepMiniPlayerOnTop)
                    } label: {
                        Image(systemName: model.settings.keepMiniPlayerOnTop ? "pin.fill" : "pin")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Keep on top")
                    .help(model.settings.keepMiniPlayerOnTop ? "Stop keeping on top" : "Keep on top")
                    Spacer()
                    Button {
                        model.hideMiniPlayer()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Close")
                }
                .padding(10)
                Spacer()
            }
            .opacity(showControls ? 1 : 0)
            .allowsHitTesting(showControls)

            VStack {
                Spacer()
                HStack(spacing: 10) {
                    Button(action: model.togglePlayback) {
                        Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .accessibilityLabel(model.isPlaying ? "Pause" : "Play")

                    Button(action: model.toggleMuted) {
                        Image(systemName: model.settings.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                            .font(.system(size: 12, weight: .medium))
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .accessibilityLabel(model.settings.isMuted ? "Unmute" : "Mute")

                    Slider(
                        value: Binding(
                            get: { model.volume },
                            set: { model.setVolume($0) }
                        ),
                        in: 0...1,
                        onEditingChanged: { editing in
                            chrome.adjustingVolume = editing
                        }
                    )
                    .tint(Theme.accent)
                    .accessibilityLabel("Volume")

                    Text(model.nowPlaying?.title ?? "The Lot Radio")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    LinearGradient(
                        colors: [.clear, .black.opacity(0.55)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            }
            .opacity(showControls ? 1 : 0)
            .allowsHitTesting(showControls)
        }
        .animation(.easeInOut(duration: 0.2), value: showControls)
    }
}

/// Full-window tracking so controls stay up while the pointer is over the video or the overlay.
final class MiniPlayerTrackingView: NSView {
    var onHover: ((Bool) -> Void)?
    let hosted: NSView

    init(hosted: NSView) {
        self.hosted = hosted
        super.init(frame: hosted.frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        hosted.frame = bounds
        hosted.autoresizingMask = [.width, .height]
        addSubview(hosted)
    }

    required init?(coder: NSCoder) {
        return nil
    }

    override func layout() {
        super.layout()
        hosted.frame = bounds
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        for area in trackingAreas {
            removeTrackingArea(area)
        }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        onHover?(true)
    }

    override func mouseExited(with event: NSEvent) {
        onHover?(false)
    }
}
