import LotRadioCore
import SwiftUI
import AppKit

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel
    @State private var pulse = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            videoPreview
            controls
            footer
        }
        .padding(16)
        .frame(width: 320)
        .background(Theme.background)
        .preferredColorScheme(.dark)
        .focusable()
        .onKeyPress(.upArrow) {
            model.adjustVolume(by: 0.1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            model.adjustVolume(by: -0.1)
            return .handled
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(liveColor)
                .frame(width: 8, height: 8)
                .shadow(color: liveColor.opacity(0.9), radius: pulse && model.isPlaying ? 6 : 0)
                .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                .padding(.top, 6)
                .onAppear { pulse = true }

            VStack(alignment: .leading, spacing: 2) {
                Text("THE LOT RADIO")
                    .font(.system(size: 10, weight: .semibold, design: .default))
                    .tracking(1.4)
                    .foregroundStyle(Theme.muted)
                Text(model.nowPlaying?.title ?? "Live stream")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                Text(model.nowPlaying.map(\.timeRangeLabel) ?? model.statusLine)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
        }
        .animation(.easeInOut(duration: 0.25), value: model.nowPlaying?.id)
        .animation(.easeInOut(duration: 0.25), value: model.statusLine)
    }

    private var liveColor: Color {
        switch model.playbackState {
        case .playing: return Theme.onAir
        case .connecting, .reconnecting: return Theme.accent
        case .failed: return Theme.onAir.opacity(0.45)
        default: return Theme.muted
        }
    }

    private var videoPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.elevated)
            if model.settings.preferAudioOnly {
                VStack(spacing: 8) {
                    Image(systemName: "waveform")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Theme.accent)
                    Text("Audio only")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.muted)
                }
            } else {
                VideoSurface(player: model.player, gravity: .resizeAspect)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            Button(action: popOutToMiniPlayer) {
                Image(systemName: "pip.enter")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel("Open mini player")
            .help("Open the floating video player")
        }
        .onTapGesture(count: 2) {
            popOutToMiniPlayer()
        }
    }

    private func popOutToMiniPlayer() {
        model.showMiniPlayer()
        model.logger.event("miniPlayer.popOut")
        DispatchQueue.main.async {
            MenuBarExtraDismissal.close()
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Button(action: model.togglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(Theme.background)
                    .background(Theme.accent, in: Circle())
                    .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            .scaleEffect(model.isPlaying ? 1.0 : 0.96)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: model.isPlaying)
            .frame(maxWidth: .infinity)

            HStack(spacing: 8) {
                Button(action: model.toggleMuted) {
                    Image(systemName: model.settings.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.settings.isMuted ? "Unmute" : "Mute")
                .keyboardShortcut("m", modifiers: [])
                Slider(value: Binding(
                    get: { model.volume },
                    set: { model.setVolume($0) }
                ), in: 0...1)
                .tint(Theme.accent)
                .accessibilityLabel("Volume")
                Text("\(Int((model.volume * 100).rounded()))%")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 36, alignment: .trailing)
            }
        }
    }

    private var footer: some View {
        HStack {
            Button {
                model.showMiniPlayer()
            } label: {
                Label("Mini player", systemImage: "pip")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)

            Spacer()

            Button {
                NSWorkspace.shared.open(LotRadioCoreLink.site)
            } label: {
                Image(systemName: "safari")
                    .font(.system(size: 13, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.muted)
            .accessibilityLabel("Open official website")

            Button {
                model.shutdown()
                NSApp.terminate(nil)
            } label: {
                Text("Quit")
                    .font(.system(size: 12, weight: .medium))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.muted)
            .keyboardShortcut("q", modifiers: .command)
            .accessibilityLabel("Quit")
        }
    }
}

enum LotRadioCoreLink {
    static let site = LotRadioDefaults.siteURL
}

