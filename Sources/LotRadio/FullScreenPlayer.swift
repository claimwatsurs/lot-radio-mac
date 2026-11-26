import AppKit
import AVFoundation
import SwiftUI

/// A black full-screen window on the same AVPlayer. Closing it does not stop audio.
@MainActor
final class FullScreenPlayerController: NSObject {
    static let shared = FullScreenPlayerController()

    private var window: NSWindow?
    private var escapeMonitor: Any?

    func toggle(player: AVPlayer) {
        if window?.isVisible == true {
            exitFullScreen()
        } else {
            enter(player: player)
        }
    }

    func enter(player: AVPlayer) {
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
        let host = NSHostingView(rootView: FullScreenVideo(player: player) { [weak self] in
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

private struct FullScreenVideo: View {
    let player: AVPlayer
    var onExit: () -> Void
    @State private var hovering = false

    var body: some View {
        ZStack {
            Color.black
            VideoSurface(player: player, gravity: .resizeAspect)
                .onTapGesture(count: 2) { onExit() }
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
                    Button {
                        if player.timeControlStatus == .playing {
                            player.pause()
                        } else {
                            player.play()
                        }
                    } label: {
                        Image(systemName: player.timeControlStatus == .playing ? "pause.fill" : "play.fill")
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
            .opacity(hovering ? 1 : 0)
            .animation(.easeInOut(duration: 0.2), value: hovering)
        }
        .onHover { hovering = $0 }
        .ignoresSafeArea()
    }
}
