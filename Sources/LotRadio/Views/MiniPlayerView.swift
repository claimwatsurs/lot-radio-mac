import AppKit
import LotRadioCore
import SwiftUI

@MainActor
final class MiniPlayerChrome: ObservableObject {
    @Published var pointerInside = false
    @Published var adjustingVolume = false
    @Published var showInfo = false
}

struct MiniPlayerView: View {
    @EnvironmentObject private var model: AppModel
    @State private var showSchedule = false

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }

    var body: some View {
        videoBody
            .focusEffectDisabled()
        .overlay {
            if showSchedule {
                ScheduleOverlay(onClose: { showSchedule = false })
            }
        }
        .overlay(alignment: .top) {
            if model.showMenuBarHint {
                menuBarHint
            }
        }
    }

    private var menuBarHint: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Lot Radio lives in your menu bar. If you don't see the icon, press Cmd-Shift-L or reopen the app.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
            Button("OK") { model.dismissMenuBarHint() }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(accent)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.black.opacity(0.82), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .padding(8)
    }

    private var videoBody: some View {
        GeometryReader { geo in
            let videoHeight = geo.size.width * 9.0 / 16.0
            VStack(spacing: 0) {
                Color.black
                    .frame(width: geo.size.width, height: videoHeight)
                    .overlay {
                        VideoSurface(
                            player: model.player,
                            gravity: .resizeAspect,
                            showsPlaceholder: model.videoMissing || model.player.currentItem == nil,
                            attached: true,
                            generation: model.videoGeneration
                        )
                    }
                    .overlay(alignment: .bottomTrailing) {
                        MiniResizeGrip().frame(width: 18, height: 18)
                    }
                    .onTapGesture(count: 2) { toggleFullScreen() }
                bottomBar
                    .frame(width: geo.size.width, height: max(geo.size.height - videoHeight, CGFloat(MiniPlayerMetrics.barHeight)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .onAppear {
            DispatchQueue.main.async {
                NSApp.keyWindow?.makeFirstResponder(nil)
            }
        }
    }

    private var onAir: OnAirStatus {
        let reconnecting: Bool
        if case .reconnecting = model.playbackState { reconnecting = true } else { reconnecting = false }
        return OnAirStatus.make(isPlaying: model.isPlaying, isReconnecting: reconnecting, showTitle: model.nowPlaying?.title)
    }

    private var bottomBar: some View {
        let name = model.nowPlaying?.title ?? "The Lot Radio"
        let swatch = OnAirSwatch.forStatus(onAir)
        return HStack(spacing: 8) {
            Circle()
                .fill(Color(red: swatch.red, green: swatch.green, blue: swatch.blue))
                .frame(width: 8, height: 8)
                .accessibilityLabel(onAir.subtitle)
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
                .layoutPriority(0)
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                .help(name)
            Button(action: model.togglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .foregroundStyle(.white)
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            .accessibilityIdentifier("play-pause")
            .focusable(false)
            .layoutPriority(2)
            VolumeBar(
                value: Binding(get: { model.volume }, set: { model.setVolume($0) }),
                accent: accent
            )
            .frame(minWidth: 120, idealWidth: 120, maxWidth: 160)
            .layoutPriority(2)
            Button(action: toggleFullScreen) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .foregroundStyle(.white)
            .accessibilityLabel("Full screen")
            .accessibilityIdentifier("full-screen")
            .focusable(false)
            .layoutPriority(2)
            Button(action: { model.hideMiniPlayer() }) {
                Image(systemName: "xmark")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .focusable(false)
            .foregroundStyle(.white)
            .accessibilityLabel(MiniPlayerClose.accessibilityLabel)
            .accessibilityIdentifier("close-mini")
            .layoutPriority(2)
            NativeMenuButton(
                surface: .mini,
                onSchedule: { showSchedule.toggle() },
                onMiniPlayer: toggleFromOwnMenu,
                onFullScreen: toggleFullScreen
            )
            .frame(width: 28, height: 28)
            .layoutPriority(2)
        }
        .padding(.horizontal, 6)
        .frame(minWidth: CGFloat(MiniPlayerMetrics.minWidth), minHeight: CGFloat(MiniPlayerMetrics.barHeight))
        .background(.black.opacity(0.72))
    }

    private func toggleFromOwnMenu() {
        if model.isMiniPlayerVisible {
            model.hideMiniPlayer()
        } else {
            model.showMiniPlayer()
        }
    }

    private func toggleFullScreen() {
        let screen = NSApp.windows.first { $0.identifier?.rawValue == "lot-radio-mini" }?.screen
            ?? NSApp.keyWindow?.screen
        FullScreenPlayerController.shared.toggle(
            player: model.player,
            onTogglePlayback: { model.togglePlayback() },
            screen: screen
        )
    }

}

/// Bottom-right grip. Drags keep the window at 16:9 and never below the minimum.
struct MiniResizeGrip: NSViewRepresentable {
    func makeNSView(context: Context) -> GripView {
        let view = GripView()
        view.setAccessibilityElement(true)
        view.setAccessibilityIdentifier("resize-mini")
        view.setAccessibilityLabel("Resize mini player")
        return view
    }

    func updateNSView(_ nsView: GripView, context: Context) {}

    final class GripView: NSView {
        private var startScreenX: CGFloat = 0
        private var startWidth: CGFloat = 0
        override var acceptsFirstResponder: Bool { false }

        override func resetCursorRects() {
            addCursorRect(bounds, cursor: .crosshair)
        }

        override func mouseDown(with event: NSEvent) {
            startScreenX = NSEvent.mouseLocation.x
            startWidth = window?.frame.width ?? 0
        }

        override func mouseDragged(with event: NSEvent) {
            guard let window else { return }
            let dx = NSEvent.mouseLocation.x - startScreenX
            let next = MiniPlayerMetrics.size(forWidth: startWidth + dx)
            var frame = window.frame
            let oldHeight = frame.height
            frame.size = NSSize(width: next.width, height: next.height)
            frame.origin.y -= next.height - oldHeight
            window.setFrame(frame, display: true)
        }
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
