import AppKit
import LotRadioCore
import SwiftUI

/// Borderless, but it can become key so the mini player activates like a normal window.
final class MiniPlayerWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

/// A normal, activating window. Borderless and draggable, 16:9, no traffic lights. Not always on top.
@MainActor
final class MiniPlayerPanelController: NSObject, NSWindowDelegate {
    private var panel: NSWindow?
    private var isClamping = false
    private var hideGeneration = 0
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
            hideGeneration += 1
            show()
        } else {
            hideGeneration += 1
            let token = hideGeneration
            let panel = panel
            // Wait until the ••• menu has closed. Ordering the window out
            // while the menu is still tracking flashes a black screen.
            DispatchQueue.main.async { [weak self] in
                guard let self, self.hideGeneration == token else { return }
                panel?.orderOut(nil)
                SharedPlayerLayer.shared.releaseIfHostIsHidden()
                self.model?.logger.event("miniPlayer.hide")
            }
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
        applyWindowLevel(to: panel)
        applyLayout(.video, restoringFrame: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        restoreFrame(on: panel)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(nil)
        panel.contentView?.layoutSubtreeIfNeeded()
        model?.logger.event("miniPlayer.shown", metadata: [
            "visible": String(panel.isVisible),
            "width": String(Int(panel.frame.width)),
            "height": String(Int(panel.frame.height)),
        ])
    }

    private func makePanel() -> NSWindow {
        let initial = MiniPlayerMetrics.size(forWidth: 480)
        let panel = MiniPlayerWindow(
            contentRect: NSRect(x: 0, y: 0, width: initial.width, height: initial.height),
            styleMask: [.borderless, .resizable],
            backing: .buffered,
            defer: false
        )
        panel.identifier = NSUserInterfaceItemIdentifier("lot-radio-mini")
        panel.title = "Mini Player"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        applySizeLimits(to: panel)
        applyWindowLevel(to: panel)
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
        applySizeLimits(to: panel)
        if restoringFrame {
            restoreFrame(on: panel)
        }
    }

    func setPinned(_ on: Bool) {
        _ = on
        guard let panel else { return }
        applyWindowLevel(to: panel)
    }

    /// The picture stays 16:9. The window is that picture plus the bar, so a single
    /// content aspect ratio would squash the bar. The resize clamp holds the video ratio.
    private func applySizeLimits(to panel: NSWindow) {
        panel.contentMinSize = NSSize(width: CGFloat(MiniPlayerMetrics.minWidth), height: CGFloat(MiniPlayerMetrics.minHeight))
        panel.minSize = panel.contentMinSize
        panel.contentMaxSize = NSSize(width: CGFloat(MiniPlayerMetrics.maxWidth), height: CGFloat(MiniPlayerMetrics.maxHeight))
        panel.maxSize = panel.contentMaxSize
    }

    private func applyWindowLevel(to panel: NSWindow) {
        panel.level = .normal
        // Bring the window onto the space the user is already on. Do not show it on every space.
        var behavior = NSWindow.CollectionBehavior.moveToActiveSpace
        behavior.remove(.canJoinAllSpaces)
        panel.collectionBehavior = behavior
    }

    private func installContent(on panel: NSWindow) {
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

    private func stripSystemButtons(_ panel: NSWindow) {
        for kind: NSWindow.ButtonType in [.closeButton, .miniaturizeButton, .zoomButton] {
            guard let button = panel.standardWindowButton(kind) else { continue }
            button.isHidden = true
            button.removeFromSuperview()
        }
    }

    private func restoreFrame(on panel: NSWindow) {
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
        let fitted = MiniPlayerMetrics.size(forWidth: saved.width)
        let candidate = NSRect(x: saved.origin.x, y: saved.origin.y, width: fitted.width, height: fitted.height)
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

    private func placeDefault(_ panel: NSWindow) {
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
        guard let panel, !isClamping else {
            saveFrame()
            return
        }
        let fitted = MiniPlayerMetrics.size(forWidth: panel.frame.width)
        if abs(panel.frame.width - fitted.width) > 1 || abs(panel.frame.height - fitted.height) > 1 {
            isClamping = true
            var frame = panel.frame
            let oldHeight = frame.height
            frame.size = NSSize(width: fitted.width, height: fitted.height)
            frame.origin.y -= fitted.height - oldHeight
            panel.setFrame(frame, display: true)
            isClamping = false
        }
        saveFrame()
    }

    func windowWillClose(_ notification: Notification) {
        saveFrame()
        model?.hideMiniPlayer()
    }
}
