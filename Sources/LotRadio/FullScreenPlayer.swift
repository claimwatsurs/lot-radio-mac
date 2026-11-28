import AppKit
import AVFoundation
import Combine
import LotRadioCore
import SwiftUI

/// A black full-screen window on the same AVPlayer. Closing it does not stop audio.
@MainActor
final class FullScreenEscapeRelay: ObservableObject {
    @Published var closeRequest = 0
    @Published var menuOpen = false
}

@MainActor
final class FullScreenPlayerController: NSObject {
    static let shared = FullScreenPlayerController()

    private weak var model: AppModel?
    let escapeRelay = FullScreenEscapeRelay()
    private var window: NSWindow?
    private var escapeMonitor: Any?
    private var savedPresentation: NSApplication.PresentationOptions?

    func bind(_ model: AppModel) {
        self.model = model
    }

    func toggle(player: AVPlayer, onTogglePlayback: @escaping () -> Void, screen: NSScreen? = nil) {
        if window?.isVisible == true {
            exitFullScreen()
        } else {
            enter(player: player, onTogglePlayback: onTogglePlayback, screen: screen)
        }
    }

    func enter(player: AVPlayer, onTogglePlayback: @escaping () -> Void, screen: NSScreen? = nil) {
        let display = screen
            ?? NSApp.keyWindow?.screen
            ?? NSScreen.main
            ?? NSScreen.screens.first
        model?.setFullScreenActive(true)
        model?.hideMiniPlayer(keepingPicture: true)
        let frame = display?.frame ?? NSRect(x: 0, y: 0, width: 1280, height: 720)
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.identifier = NSUserInterfaceItemIdentifier("lot-radio-fullscreen")
        window.level = .screenSaver
        window.backgroundColor = .black
        window.isOpaque = true
        window.hasShadow = false
        window.hidesOnDeactivate = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        window.title = ""
        window.isReleasedWhenClosed = false
        escapeRelay.menuOpen = false
        let video = FullScreenVideo(
            player: player,
            escapeRelay: escapeRelay,
            onTogglePlayback: onTogglePlayback
        ) { [weak self] in
            self?.exitFullScreen()
        }
        let host: NSView
        if let model {
            host = NSHostingView(rootView: video.environmentObject(model))
        } else {
            host = NSHostingView(rootView: video.environmentObject(AppModel()))
        }
        window.contentView = host
        window.setFrame(frame, display: true)
        savedPresentation = NSApp.presentationOptions
        NSApp.presentationOptions = [.hideMenuBar, .hideDock]
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
        self.window = window
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard event.keyCode == 53, let self, let window = self.window, window.isKeyWindow, event.window === window else {
                return event
            }
            if self.escapeRelay.menuOpen {
                return event
            }
            self.exitFullScreen()
            return nil
        }
    }

    func exitFullScreen() {
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
            self.escapeMonitor = nil
        }
        if let savedPresentation {
            NSApp.presentationOptions = savedPresentation
            self.savedPresentation = nil
        }
        window?.orderOut(nil)
        SharedPlayerLayer.shared.releaseIfHostIsHidden()
        window = nil
        model?.setFullScreenActive(false)
    }
}

struct FullScreenVideo: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    let player: AVPlayer
    var controlsVisible: Bool
    @ObservedObject var escapeRelay: FullScreenEscapeRelay
    var onTogglePlayback: () -> Void
    var onExit: () -> Void
    @State private var hovering = false
    @State private var lastActivity = Date()
    @State private var now = Date()
    @State private var showSchedule = false
    @State private var cursorHidden = false
    @State private var lastPointer: CGPoint?

    init(
        player: AVPlayer,
        controlsVisible: Bool = false,
        escapeRelay: FullScreenEscapeRelay,
        onTogglePlayback: @escaping () -> Void,
        onExit: @escaping () -> Void
    ) {
        self.player = player
        self.controlsVisible = controlsVisible
        self.escapeRelay = escapeRelay
        self.onTogglePlayback = onTogglePlayback
        self.onExit = onExit
        _hovering = State(initialValue: controlsVisible)
    }

    private var barVisible: Bool {
        controlsVisible || FullScreenChromeTimer.isBarVisible(
            now: now,
            lastActivity: lastActivity,
            hovering: hovering,
            menuOpen: FullScreenChromeTimer.holdsBar(
                scheduleOpen: showSchedule,
                settingsMenuOpen: escapeRelay.menuOpen
            ),
            voiceOver: voiceOver
        )
    }

    var body: some View {
        ZStack {
            Color.black
            VideoSurface(
                player: player,
                gravity: .resizeAspect,
                showsPlaceholder: model.videoMissing,
                attached: true,
                generation: model.videoGeneration
            )
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack {
                Spacer()
                if showSchedule {
                    ScheduleOverlay(onClose: { showSchedule = false })
                        .frame(maxWidth: 420)
                        .padding(24)
                }
                bottomBar
                    .opacity(barVisible ? 1 : 0)
                    .animation(
                        FullScreenChromeTimer.animatesFade(reduceMotion: reduceMotion) ? .easeInOut(duration: 0.2) : nil,
                        value: barVisible
                    )
            }
        }
        .onContinuousHover { phase in
            if case .active(let point) = phase {
                if lastPointer != point {
                    lastPointer = point
                    noteActivity()
                }
            } else {
                lastPointer = nil
            }
        }
        .onKeyPress(phases: .down) { press in
            if press.key == .escape {
                if showSchedule {
                    showSchedule = false
                } else {
                    onExit()
                }
                return .handled
            }
            if !showSchedule { noteActivity() }
            return .ignored
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 200_000_000)
                now = Date()
                let hideCursor = !barVisible && !voiceOver
                if hideCursor != cursorHidden {
                    if hideCursor { NSCursor.hide() } else { NSCursor.unhide() }
                    cursorHidden = hideCursor
                }
            }
        }
        .ignoresSafeArea()
    }

    private var bottomBar: some View {
        HStack(spacing: 12) {
            Button(action: onExit) {
                Image(systemName: "xmark")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .focusable(false)
            .layoutPriority(1)
            .accessibilityLabel("Leave full screen")
            .accessibilityIdentifier("exit-full-screen")
            Button {
                model.showMiniPlayer()
                FullScreenPlayerController.shared.exitFullScreen()
            } label: {
                Image(systemName: "pip.enter")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .focusable(false)
            .layoutPriority(1)
            .accessibilityLabel("Mini Player")
            .accessibilityIdentifier("open-mini-player")
            Button(action: onTogglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .frame(width: 28, height: 28)
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .focusable(false)
            .layoutPriority(1)
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            .accessibilityIdentifier("play-pause")
            VolumeBar(value: Binding(get: { model.volume }, set: { model.setVolume($0) }), accent: Theme.accentColor(for: model.settings.accentTheme))
                .frame(minWidth: 120, maxWidth: 180)
                .layoutPriority(1)
            NativeMenuButton(
                surface: .fullScreen,
                onSchedule: { showSchedule.toggle() },
                onMiniPlayer: {
                    model.showMiniPlayer()
                    FullScreenPlayerController.shared.exitFullScreen()
                },
                onFullScreen: onExit
            )
            .frame(width: 28, height: 28)
            .layoutPriority(1)
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(minWidth: 360)
        .background(.black.opacity(0.55))
        .onHover { inside in
            hovering = inside
            if inside { noteActivity() }
        }
    }

    private func noteActivity() {
        lastActivity = Date()
        now = Date()
    }
}
