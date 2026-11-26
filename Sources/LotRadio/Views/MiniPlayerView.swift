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

    private var showControls: Bool {
        chrome.pointerInside || chrome.adjustingVolume
    }

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }

    var body: some View {
        Group {
            if model.settings.miniLayout == .compact {
                compactBody
            } else {
                videoBody
            }
        }
        .animation(.easeInOut(duration: 0.25), value: model.settings.miniLayout)
        .contextMenu {
            Button("Full Screen") { toggleFullScreen() }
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
        ZStack {
            VideoSurface(player: model.player, gravity: .resizeAspect)
                .onTapGesture(count: 2) {
                    toggleFullScreen()
                }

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
                        chrome.showInfo.toggle()
                    } label: {
                        Image(systemName: "info.circle")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Show artist and genre")
                    Button {
                        toggleFullScreen()
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Full screen")
                    Button {
                        model.cycleMiniLayout()
                    } label: {
                        Image(systemName: "rectangle.3.group")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Change mini player layout")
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

                    Button {
                        let message = MediaSearch.shareMessage(showTitle: model.nowPlaying?.title, artists: model.nowPlaying?.artists ?? [])
                        SharePresenter.present(message: message) { reason in
                            model.logger.event("share.fallback", metadata: ["reason": reason])
                        }
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Share")

                    VolumeBar(
                        value: Binding(
                            get: { model.volume },
                            set: { model.setVolume($0) }
                        ),
                        accent: accent,
                        onEditingChanged: { editing in
                            chrome.adjustingVolume = editing
                        }
                    )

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
                if model.settings.miniLayout == .videoInfo || chrome.showInfo, let show = model.nowPlaying {
                    VStack(alignment: .leading, spacing: 4) {
                        ArtistLine(artists: show.artists, showTitle: show.title, showPage: show.pageURL)
                        GenrePills(genres: show.genres, accent: accent, showTitle: show.title, showPage: show.pageURL)
                        ShareRow(show: show)
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 4)
                }
                themeSwatches
                    .padding(.bottom, 6)
            }
            .opacity(showControls ? 1 : 0)
            .allowsHitTesting(showControls)
        }
        .animation(.easeInOut(duration: 0.2), value: showControls)
    }

    private var compactBody: some View {
        HStack(spacing: 8) {
            VideoSurface(player: model.player, gravity: .resizeAspect)
                .frame(width: 72, height: 40)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(model.nowPlaying?.title ?? "The Lot Radio")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let show = model.nowPlaying, let artist = show.artists.first {
                    ArtistLine(
                        artists: [artist],
                        showTitle: show.title,
                        showPage: show.pageURL,
                        font: .system(size: 10),
                        color: .white.opacity(0.8)
                    )
                }
            }
            Button {
                toggleFullScreen()
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 16, height: 16)
                    .opacity(chrome.pointerInside || compactFullScreenFocused ? 1 : 0)
            }
            .buttonStyle(.plain)
            .focusable()
            .focused($compactFullScreenFocused)
            .accessibilityLabel("Full screen")
            Button(action: model.togglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)
            VolumeBar(value: Binding(get: { model.volume }, set: { model.setVolume($0) }), accent: accent)
                .frame(width: 80)
            Button {
                model.hideMiniPlayer()
            } label: {
                Image(systemName: "xmark").foregroundStyle(.white)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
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
