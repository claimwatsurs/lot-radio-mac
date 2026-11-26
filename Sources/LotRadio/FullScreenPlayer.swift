import AppKit
import AVFoundation
import Combine
import SwiftUI

/// A black full-screen window on the same AVPlayer. Closing it does not stop audio.
@MainActor
final class FullScreenPlayerController: NSObject {
    static let shared = FullScreenPlayerController()

    private var window: NSWindow?
    private var escapeMonitor: Any?

    func toggle(player: AVPlayer, onTogglePlayback: @escaping () -> Void) {
        if window?.isVisible == true {
            exitFullScreen()
        } else {
            enter(player: player, onTogglePlayback: onTogglePlayback)
        }
    }

    func enter(player: AVPlayer, onTogglePlayback: @escaping () -> Void) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        let frame = screen?.frame ?? NSRect(x: 0, y: 0, width: 1280, height: 720)
        let window = NSWindow(
            contentRect: frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.identifier = NSUserInterfaceItemIdentifier("lot-radio-fullscreen")
        window.level = .floating
        window.backgroundColor = .black
        window.isOpaque = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.title = ""
        window.isReleasedWhenClosed = false
        let host = NSHostingView(rootView: FullScreenVideo(player: player, onTogglePlayback: onTogglePlayback) { [weak self] in
            self?.exitFullScreen()
        })
        window.contentView = host
        window.setFrame(frame, display: true)
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.exitFullScreen()
                return nil
            }
            return event
        }
    }

    func exitFullScreen() {
        if let escapeMonitor {
            NSEvent.removeMonitor(escapeMonitor)
            self.escapeMonitor = nil
        }
        window?.orderOut(nil)
        window = nil
    }
}

struct FullScreenVideo: View {
    let player: AVPlayer
    var controlsVisible: Bool
    var onTogglePlayback: () -> Void
    var onExit: () -> Void
    @State private var hovering: Bool
    @State private var playing = false

    init(
        player: AVPlayer,
        controlsVisible: Bool = false,
        onTogglePlayback: @escaping () -> Void,
        onExit: @escaping () -> Void
    ) {
        self.player = player
        self.controlsVisible = controlsVisible
        self.onTogglePlayback = onTogglePlayback
        self.onExit = onExit
        _hovering = State(initialValue: controlsVisible)
    }

    var body: some View {
        ZStack {
            Color.black
            VideoSurface(player: player, gravity: .resizeAspect)
            VStack {
                HStack {
                    Spacer()
                    Button(action: onExit) {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(.black.opacity(0.45), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Leave full screen")
                    .padding(16)
                }
                Spacer()
                HStack {
                    Button(action: onTogglePlayback) {
                        Image(systemName: playing ? "pause.fill" : "play.fill")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .padding(20)
                .background(
                    LinearGradient(colors: [.clear, .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                )
            }
            .opacity(hovering || controlsVisible ? 1 : 0)
            .animation(.easeInOut(duration: 0.2), value: hovering)
        }
        .onTapGesture(count: 2) { onExit() }
        .onHover { hovering = $0 }
        .onReceive(player.publisher(for: \.timeControlStatus)) { status in
            playing = status == .playing
        }
        .ignoresSafeArea()
    }
}
