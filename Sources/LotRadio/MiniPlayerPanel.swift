import AppKit
import SwiftUI

/// Always-on-top, draggable, resizable floating video panel.
@MainActor
final class MiniPlayerPanelController: NSObject, NSWindowDelegate {
    private var panel: NSPanel?
    private weak var model: AppModel?

    func attach(model: AppModel) {
        self.model = model
    }

    func setVisible(_ visible: Bool) {
        if visible {
            show()
        } else {
            panel?.orderOut(nil)
        }
    }

    private func show() {
        if panel == nil {
            panel = makePanel()
        }
        panel?.makeKeyAndOrderFront(nil)
        panel?.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 236),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView, .nonactivatingPanel, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = "Lot Radio"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.minSize = NSSize(width: 280, height: 158)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.standardWindowButton(.miniaturizeButton)?.isHidden = true
        panel.standardWindowButton(.zoomButton)?.isHidden = true
        panel.delegate = self
        if let model {
            let view = MiniPlayerView()
                .environmentObject(model)
            let hosting = NSHostingView(rootView: view)
            hosting.wantsLayer = true
            hosting.layer?.cornerRadius = 16
            hosting.layer?.masksToBounds = true
            panel.contentView = hosting
        }
        if let screen = NSScreen.main?.visibleFrame {
            let origin = NSPoint(x: screen.maxX - 440, y: screen.maxY - 280)
            panel.setFrameOrigin(origin)
        }
        return panel
    }

    func windowWillClose(_ notification: Notification) {
        model?.hideMiniPlayer()
    }
}
