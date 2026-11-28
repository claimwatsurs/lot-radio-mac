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
    @EnvironmentObject private var chrome: MiniPlayerChrome
    @FocusState private var compactFullScreenFocused: Bool
    @State private var showSchedule = false

    private var showControls: Bool {
        chrome.pointerInside || chrome.adjustingVolume
    }

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }

    var body: some View {
        videoBody
            .focusEffectDisabled()
        .contextMenu {
            Button("Full Screen") { toggleFullScreen() }
        }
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
        VStack(spacing: 0) {
            VideoSurface(
                player: model.player,
                gravity: .resizeAspect,
                showsPlaceholder: model.videoMissing,
                attached: true,
                generation: model.videoGeneration
            )
            .accessibilityIdentifier("video-surface")
                .aspectRatio(16.0 / 9.0, contentMode: .fit)
                .onTapGesture(count: 2) { toggleFullScreen() }
            statusStrip
            bottomBar
        }
        .background(Color.black)
    }

    private var compactBody: some View {
        VStack(spacing: 0) {
            statusStrip
            bottomBar
        }
        .background(Color.black)
    }

    private var statusStrip: some View {
        let status = OnAirStatus.make(
            isPlaying: model.isPlaying,
            isReconnecting: {
                if case .reconnecting = model.playbackState { return true }
                return false
            }(),
            showTitle: model.nowPlaying?.title
        )
        return HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(model.nowPlaying?.title ?? "The Lot Radio")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(status.subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            Text(status.title)
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(status == .live ? Color.black : .white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(statusColor(status), in: Capsule())
                .accessibilityLabel(status.title)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .onChange(of: status) { _, newValue in
            AccessibilityNotification.Announcement(newValue.title).post()
        }
    }

    private func statusColor(_ status: OnAirStatus) -> Color {
        switch status {
        case .live: return Color(red: 0.35, green: 0.78, blue: 0.42)
        case .restream: return accent
        case .offline: return Color.gray.opacity(0.7)
        case .reconnecting: return Color.gray.opacity(0.85)
        }
    }

    private var bottomBar: some View {
        HStack {
            Button(action: toggleFullScreen) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .accessibilityLabel("Full screen")
            Spacer()
            Button(action: model.togglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .foregroundStyle(.white)
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            Spacer()
            VolumeBar(
                value: Binding(get: { model.volume }, set: { model.setVolume($0) }),
                accent: accent
            )
            .frame(width: 90)
            AirPlayControl()
            NativeMenuButton(surface: .mini, onSchedule: { showSchedule.toggle() }, onMiniPlayer: toggleFromOwnMenu)
                .frame(width: 28, height: 28)
            Button(action: model.hideMiniPlayer) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white)
            .accessibilityLabel(MiniPlayerClose.accessibilityLabel)
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 8)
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

    private var themeSwatches: some View {
        HStack(spacing: 6) {
            ForEach(AccentTheme.allCases, id: \.self) { theme in
                Button {
                    model.setAccent(theme)
                } label: {
                    Circle()
                        .fill(Theme.accentColor(for: theme))
                        .frame(width: 12, height: 12)
                        .overlay(
                            Circle().stroke(Color.white.opacity(model.settings.accentTheme == theme ? 0.9 : 0), lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.title)
            }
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
