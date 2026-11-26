import LotRadioCore
import SwiftUI
import AppKit

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel
    @State private var pulse = false
    @State private var showAbout = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            videoPreview
            controls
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
        .overlay {
            if showAbout {
                aboutSheet
            }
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
            overflowMenu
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

    private var overflowMenu: some View {
        Menu {
            Button("Open Mini Player (Cmd-Shift-L)") {
                popOutToMiniPlayer()
            }
            Button {
                model.setKeepMiniPlayerOnTop(!model.settings.keepMiniPlayerOnTop)
            } label: {
                Label(
                    "Keep on top",
                    systemImage: model.settings.keepMiniPlayerOnTop ? "pin.fill" : "pin"
                )
            }
            Button("Open thelotradio.com") {
                NSWorkspace.shared.open(LotRadioCoreLink.site)
            }
            Button("About Lot Radio Player") {
                showAbout = true
            }
            Divider()
            Button("Quit") {
                model.shutdown()
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            Text("•••")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.muted)
                .frame(width: 28, height: 22)
                .contentShape(Rectangle())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("More")
    }

    private var aboutSheet: some View {
        ZStack {
            Color.black.opacity(0.55)
                .onTapGesture { showAbout = false }
            VStack(alignment: .leading, spacing: 12) {
                Text("About Lot Radio Player")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text("Version 0.1. A personal player for The Lot Radio. Nothing you do is collected or sent anywhere.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 6) {
                    Link("thelotradio.com", destination: LotRadioCoreLink.site)
                    Link("Terms of use", destination: LotRadioCoreLink.terms)
                }
                .font(.system(size: 12, weight: .medium))
                Button("Show logs") {
                    let url = FileEventLogger.defaultDirectory()
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(url)
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted.opacity(0.8))
                .accessibilityLabel("Show logs")
                HStack {
                    Spacer()
                    Button("Done") { showAbout = false }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(16)
            .frame(maxWidth: 280)
            .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }
}

enum LotRadioCoreLink {
    static let site = LotRadioDefaults.siteURL
    static let terms = URL(string: "https://www.thelotradio.com/terms-of-use")!
}

