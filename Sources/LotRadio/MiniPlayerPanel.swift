import AppKit
import LotRadioCore
import SwiftUI

/// Always-on-top, draggable, resizable floating video panel. Borderless, 16:9, no traffic lights.
@MainActor
final class MiniPlayerPanelController: NSObject, NSWindowDelegate {
    static let aspect = NSSize(width: 16, height: 9)
    static let compactAspect = NSSize(width: 16, height: 3)

    private var panel: NSPanel?
    private var layout: MiniPlayerLayout = .video
    private weak var model: AppModel?
    private let defaults: UserDefaults
    private let chrome = MiniPlayerChrome()
    private var screenObserver: NSObjectProtocol?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        super.init()
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.reclampToVisibleScreens()
            }
        }
    }

    func attach(model: AppModel) {
        self.model = model
    }

    func setVisible(_ visible: Bool) {
        if visible {
            show()
        } else {
            panel?.orderOut(nil)
            model?.logger.event("miniPlayer.hide")
        }
    }

    private func show() {
        NSApp.activate(ignoringOtherApps: true)
        if panel == nil {
            panel = makePanel()
        }
        guard let panel else {
            model?.logger.event("miniPlayer.failed", metadata: ["reason": "panel was not created"])
            return
        }
        if panel.contentView == nil {
            installContent(on: panel)
        }
        stripSystemButtons(panel)
        applyPin(model?.settings.keepMiniPlayerOnTop ?? true, to: panel)
        applyLayout(model?.settings.miniLayout ?? .video, restoringFrame: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        restoreFrame(on: panel)
        panel.orderFrontRegardless()
        panel.makeKeyAndOrderFront(nil)
        panel.contentView?.layoutSubtreeIfNeeded()
        model?.logger.event("miniPlayer.shown", metadata: [
            "visible": String(panel.isVisible),
            "width": String(Int(panel.frame.width)),
            "height": String(Int(panel.frame.height)),
        ])
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 270),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.identifier = NSUserInterfaceItemIdentifier("lot-radio-mini")
        panel.title = ""
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.contentAspectRatio = Self.aspect
        panel.minSize = NSSize(width: 320, height: 180)
        applyPin(true, to: panel)
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        stripSystemButtons(panel)
        installContent(on: panel)
        return panel
    }

    func applyLayout(_ layout: MiniPlayerLayout, restoringFrame: Bool = true) {
        if panel != nil, self.layout != layout {
            saveFrame()
        }
        self.layout = layout
        guard let panel else { return }
        if layout.locksSixteenByNine {
            panel.contentAspectRatio = Self.aspect
            panel.minSize = NSSize(width: 320, height: 180)
        } else {
            panel.contentAspectRatio = Self.compactAspect
            panel.minSize = NSSize(width: 320, height: 60)
        }
        if restoringFrame {
            restoreFrame(on: panel)
        }
    }

    func setPinned(_ on: Bool) {
        guard let panel else { return }
        applyPin(on, to: panel)
    }

    private func applyPin(_ on: Bool, to panel: NSPanel) {
        if on {
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        } else {
            panel.level = .normal
            panel.collectionBehavior = [.moveToActiveSpace]
        }
    }

    private func installContent(on panel: NSPanel) {
        guard let model else { return }
        let view = MiniPlayerView()
            .environmentObject(model)
            .environmentObject(chrome)
        let hosting = NSHostingView(rootView: view)
        hosting.wantsLayer = true
        hosting.layer?.backgroundColor = NSColor.clear.cgColor
        let tracker = MiniPlayerTrackingView(hosted: hosting)
        tracker.onHover = { [weak self] inside in
            Task { @MainActor in
                self?.chrome.pointerInside = inside
            }
        }
        panel.contentView = tracker
        stripSystemButtons(panel)
    }

    private func stripSystemButtons(_ panel: NSPanel) {
        for kind: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = panel.standardWindowButton(kind) else { continue }
            button.isHidden = true
            button.removeFromSuperview()
        }
    }

    private func restoreFrame(on panel: NSPanel) {
        guard let raw = defaults.string(forKey: frameKey()) else {
            placeDefault(panel)
            return
        }
        let parts = raw.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 4 else {
            placeDefault(panel)
            return
        }
        let saved = NSRect(x: parts[0], y: parts[1], width: parts[2], height: parts[3])
        let minHeight: CGFloat = layout == .compact ? 56 : 160
        let candidate: NSRect
        if saved.width >= 280, saved.height >= minHeight {
            candidate = saved
        } else {
            candidate = NSRect(origin: saved.origin, size: panel.frame.size)
        }
        panel.setFrame(clamped(candidate, fallbackSize: panel.frame.size), display: false)
    }

    private func reclampToVisibleScreens() {
        guard let panel else { return }
        let next = clamped(panel.frame, fallbackSize: panel.frame.size)
        guard !framesMatch(next, panel.frame) else { return }
        panel.setFrame(next, display: true)
        saveFrame()
    }

    private func clamped(_ frame: NSRect, fallbackSize: NSSize) -> NSRect {
        let screens = NSScreen.screens.map(\.visibleFrame)
        guard let main = NSScreen.main?.visibleFrame ?? screens.first else { return frame }
        let size = frame.width > 1 && frame.height > 1 ? frame.size : fallbackSize
        let saved = NSRect(origin: frame.origin, size: size)
        return MiniPlayerFrameClamp.restored(saved: saved, visibleScreens: screens, mainVisibleFrame: main)
    }

    private func framesMatch(_ lhs: NSRect, _ rhs: NSRect) -> Bool {
        abs(lhs.origin.x - rhs.origin.x) < 0.5
            && abs(lhs.origin.y - rhs.origin.y) < 0.5
            && abs(lhs.width - rhs.width) < 0.5
            && abs(lhs.height - rhs.height) < 0.5
    }

    private func placeDefault(_ panel: NSPanel) {
        guard let screen = NSScreen.main?.visibleFrame else { return }
        let size = panel.frame.size
        let origin = NSPoint(x: screen.maxX - size.width - 24, y: screen.maxY - size.height - 48)
        panel.setFrameOrigin(origin)
    }

    private func frameKey() -> String {
        "LotRadio.miniPlayerFrame.\(layout.rawValue)"
    }

    private func saveFrame() {
        guard let panel else { return }
        let frame = panel.frame
        let raw = "\(frame.origin.x),\(frame.origin.y),\(frame.size.width),\(frame.size.height)"
        defaults.set(raw, forKey: frameKey())
    }

    func windowDidMove(_ notification: Notification) {
        saveFrame()
    }

    func windowDidResize(_ notification: Notification) {
        saveFrame()
    }

    func windowWillClose(_ notification: Notification) {
        saveFrame()
        model?.hideMiniPlayer()
    }
}
