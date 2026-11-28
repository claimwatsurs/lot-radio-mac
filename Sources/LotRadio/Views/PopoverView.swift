import LotRadioCore
import SwiftUI
import AppKit

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.releaseScreenshot) private var releaseScreenshot
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var showSchedule: Bool
    @State private var hoveringVideo = false

    init(showsSchedule: Bool = false) {
        _showSchedule = State(initialValue: showsSchedule)
    }

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }

    private var chromeVisible: Bool {
        releaseScreenshot || voiceOver || hoveringVideo
    }

    private var windowHeight: CGFloat {
        if showSchedule { return 320 }
        if model.settings.showsVideo { return CGFloat(MainWindowMetrics.videoWindowHeight) }
        return CGFloat(MainWindowMetrics.compactHeight)
    }

    var body: some View {
        VStack(spacing: 0) {
            if showSchedule {
                ScheduleOverlay(onClose: { showSchedule = false })
            } else if model.settings.showsVideo {
                header
                videoStage
            } else {
                compactBar
            }
            quitKey
        }
        .frame(width: CGFloat(MainWindowMetrics.width), height: windowHeight)
        .fixedSize()
        .background(Theme.background)
        .preferredColorScheme(.dark)
        .focusEffectDisabled()
        .onAppear {
            model.notePictureDemandChanged()
            model.windowMetricsChanged?()
        }
        .onChange(of: model.settings.showsVideo) { _, _ in model.windowMetricsChanged?() }
        .onChange(of: showSchedule) { _, open in model.noteScheduleOpen(open) }
        .onKeyPress(.upArrow) {
            model.adjustVolume(by: 0.1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            model.adjustVolume(by: -0.1)
            return .handled
        }
        .onKeyPress(.space) {
            model.togglePlayback()
            return .handled
        }
    }

    private var headerStatus: OnAirStatus {
        let reconnecting: Bool
        if case .reconnecting = model.playbackState {
            reconnecting = true
        } else {
            reconnecting = false
        }
        return OnAirStatus.make(
            isPlaying: model.isPlaying,
            isReconnecting: reconnecting,
            showTitle: model.nowPlaying?.title
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            statusDot
            Text("THE LOT RADIO")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 0)
            AirPlayControl()
            NativeMenuButton(surface: .main, onSchedule: toggleSchedule, onMiniPlayer: popOutToMiniPlayer)
                .frame(width: 28, height: 28)
        }
        .padding(.horizontal, 10)
        .frame(width: CGFloat(MainWindowMetrics.width), height: CGFloat(MainWindowMetrics.titleBarHeight))
    }

    private var compactBar: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                statusDot
                Text("THE LOT RADIO")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(Theme.muted)
                Text(model.nowPlaying?.title ?? "The Lot Radio")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer(minLength: 0)
                NativeMenuButton(surface: .main, onSchedule: toggleSchedule, onMiniPlayer: popOutToMiniPlayer)
                    .frame(width: 28, height: 28)
            }
            HStack(spacing: 8) {
                playButton
                VolumeBar(
                    value: Binding(get: { model.volume }, set: { model.setVolume($0) }),
                    accent: accent
                )
                .frame(minWidth: 120)
                AirPlayControl()
            }
        }
        .padding(.horizontal, 10)
        .frame(width: CGFloat(MainWindowMetrics.width), height: CGFloat(MainWindowMetrics.compactHeight))
    }

    private var statusDot: some View {
        let swatch = OnAirSwatch.forStatus(headerStatus)
        return Circle()
            .fill(Color(red: swatch.red, green: swatch.green, blue: swatch.blue))
            .frame(width: 8, height: 8)
            .accessibilityLabel(headerStatus.subtitle)
    }

    private var playButton: some View {
        Button(action: model.togglePlayback) {
            Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 13, weight: .bold))
                .frame(width: 28, height: 28)
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .foregroundStyle(.white)
        .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
        .accessibilityIdentifier("play-pause")
    }

    private var videoStage: some View {
        Color.black
            .frame(width: CGFloat(MainWindowMetrics.width), height: CGFloat(MainWindowMetrics.videoHeight))
            .overlay {
                VideoSurface(
                    player: model.player,
                    gravity: .resizeAspect,
                    showsPlaceholder: model.videoMissing || model.player.currentItem == nil,
                    attached: true,
                    generation: model.videoGeneration
                )
            }
            .overlay { hoverControls }
            .accessibilityIdentifier("video-surface")
            .onHover { hoveringVideo = $0 }
            .onTapGesture(count: 2) { toggleFullScreen() }
    }

    private var hoverControls: some View {
        VStack {
            Spacer()
            HStack(spacing: 8) {
                playButton
                VolumeBar(
                    value: Binding(get: { model.volume }, set: { model.setVolume($0) }),
                    accent: accent
                )
                .frame(minWidth: 120, maxWidth: 160)
                Spacer(minLength: 0)
                Button(action: toggleFullScreen) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 11, weight: .bold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Full screen")
                .accessibilityIdentifier("full-screen")
                Button(action: popOutToMiniPlayer) {
                    Image(systemName: "pip.enter")
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open mini player")
                .accessibilityIdentifier("open-mini-player")
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(.black.opacity(0.55))
            .opacity(chromeVisible ? 1 : 0)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.18), value: chromeVisible)
        }
    }

    private func toggleSchedule() {
        showSchedule.toggle()
    }

    private func toggleFullScreen() {
        FullScreenPlayerController.shared.toggle(
            player: model.player,
            onTogglePlayback: { model.togglePlayback() },
            screen: NSApp.keyWindow?.screen
        )
    }

    private func popOutToMiniPlayer() {
        model.showMiniPlayer()
        model.logger.event("miniPlayer.popOut")
        DispatchQueue.main.async {
            MenuBarExtraDismissal.close()
        }
    }

    private var quitKey: some View {
        Button("Quit") {
            model.shutdown()
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
        .hidden()
    }
}

struct ScheduleRow: View {
    var show: Show
    var role: ScheduleListing.Role
    var accent: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(show.timeRangeLabel)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Text(show.title)
                .lineLimit(1)
            Spacer(minLength: 4)
            if role == .live {
                Text(OnAirStatus.isRestreamTitle(show.title) ? "RESTREAM" : "LIVE")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(accent, in: Capsule())
            } else if role == .upNext {
                Text("Up next")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .font(.system(size: 13, weight: .medium).monospacedDigit())
        .foregroundStyle(role == .past ? Theme.muted.opacity(0.7) : Theme.text)
        .opacity(role == .past ? 0.45 : 1)
        .accessibilityLabel(scheduleRowLabel)
    }

    private var scheduleRowLabel: String {
        let badge: String
        if role == .live {
            badge = OnAirStatus.isRestreamTitle(show.title) ? ", RESTREAM" : ", LIVE"
        } else if role == .upNext {
            badge = ", Up next"
        } else {
            badge = ""
        }
        return "\(show.timeRangeLabel) \(show.title)\(badge)"
    }
}

enum LotRadioCoreLink {
    static let site = LotRadioDefaults.siteURL
    static let terms = URL(string: "https://www.thelotradio.com/terms-of-use")!
}
