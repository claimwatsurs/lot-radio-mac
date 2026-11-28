import AppKit
import Carbon.HIToolbox
import LotRadioCore
import SwiftUI

enum LotRadioVersion {
    static let marketing = "0.3.7"
}

@main
enum LotRadioMain {
    static func main() {
        let args = CommandLine.arguments
        if let flag = args.firstIndex(of: "--screenshots") {
            let path = flag + 1 < args.count ? args[flag + 1] : "docs/screenshots/0.3.7"
            MainActor.assumeIsolated {
                ReleaseScreenshots.render(to: URL(fileURLWithPath: path, isDirectory: true))
            }
            return
        }
        LotRadioApp.main()
    }
}

struct LotRadioApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            PopoverView()
                .environmentObject(model)
                .onAppear {
                    model.start()
                    appDelegate.attach(model: model)
                    appDelegate.miniPanel.attach(model: model)
                    model.bringMiniPlayerForward = { [weak appDelegate, weak model] in
                        guard let model else { return }
                        appDelegate?.miniPanel.attach(model: model)
                        appDelegate?.miniPanel.setVisible(true)
                    }
                }
        } label: {
            MenuBarLabel(isPlaying: model.isPlaying)
                .onAppear {
                    model.start()
                    appDelegate.attach(model: model)
                    model.pinChanged = { [weak appDelegate] pinned in
                        appDelegate?.miniPanel.setPinned(pinned)
                    }
                    model.layoutChanged = { [weak appDelegate] layout in
                        appDelegate?.miniPanel.applyLayout(layout)
                    }
                    model.shortcutChanged = { [weak appDelegate] enabled in
                        appDelegate?.applyGlobalShortcut(enabled)
                    }
                    model.dockIconChanged = { [weak appDelegate] shown in
                        appDelegate?.applyDockIcon(shown)
                    }
                    appDelegate.applyDockIcon(model.settings.showsDockIcon)
                    model.restoreMiniPlayerIfNeeded()
                    model.windowMetricsChanged = { [weak appDelegate] in
                        appDelegate?.applyMainWindowFrame()
                    }
                    if CommandLine.arguments.contains("--uitest") {
                        appDelegate.openUITestWindow(model: model)
                    }
                    appDelegate.applyMainWindowFrame()
                }
        }
        .menuBarExtraStyle(.window)
        .commands {
            CommandGroup(replacing: .appSettings) { }
        }
        .onChange(of: model.isMiniPlayerVisible) { _, visible in
            appDelegate.miniPanel.attach(model: model)
            appDelegate.miniPanel.setVisible(visible)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let miniPanel = MiniPlayerPanelController()
    private var uiTestWindow: NSWindow?

    func openUITestWindow(model: AppModel) {
        guard uiTestWindow == nil else { return }
        attach(model: model)
        miniPanel.attach(model: model)
        let host = NSHostingView(rootView: PopoverView().environmentObject(model))
        let window = NSWindow(
            contentRect: NSRect(x: 240, y: 240, width: CGFloat(MainWindowMetrics.width), height: CGFloat(MainWindowMetrics.compactHeight)),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "Lot Radio"
        window.contentView = host
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        uiTestWindow = window
        model.showMiniPlayer()
        applyMainWindowFrame()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applyMainWindowFrame() {
        let height: Double = model?.mainScheduleOpen == true ? 320 : MainWindowMetrics.compactHeight
        let size = NSSize(width: CGFloat(MainWindowMetrics.width), height: CGFloat(height))
        if let uiTestWindow {
            uiTestWindow.contentMinSize = size
            uiTestWindow.contentMaxSize = size
            uiTestWindow.setContentSize(size)
        }
        guard let window = NSApp.keyWindow else { return }
        let id = window.identifier?.rawValue ?? ""
        if id == "lot-radio-mini" || id == "lot-radio-fullscreen" || window.title == "Mini Player" { return }
        if window === uiTestWindow { return }
        if window.frame.height > 0, window.frame.height < 24 { return }
        window.contentMinSize = size
        window.contentMaxSize = size
        let top = window.frame.maxY
        var frame = window.frame
        frame.size = size
        frame.origin.y = top - size.height
        window.setFrame(frame, display: true)
    }

    private weak var model: AppModel?

    func attach(model: AppModel) {
        self.model = model
        if let pendingHotKeyError {
            model.hotkeyNotice = "Cmd-Shift-L didn't register. Another app may be using it."
            model.logger.error("hotkey.register", message: pendingHotKeyError, stack: nil)
            self.pendingHotKeyError = nil
        }
        applyGlobalShortcut(model.settings.globalShortcutEnabled)
        FullScreenPlayerController.shared.bind(model)
        if hotKeyRef != nil, !loggedHotKey {
            loggedHotKey = true
            model.logger.event("hotkey.registered", metadata: ["keys": "cmd-shift-l", "enabled": "true"])
        }
    }

    func applyDockIcon(_ shown: Bool) {
        NSApp.setActivationPolicy(shown ? .regular : .accessory)
        if shown {
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    func applyGlobalShortcut(_ enabled: Bool) {
        if enabled {
            registerMiniPlayerHotKey()
        } else {
            unregisterMiniPlayerHotKey()
        }
    }

    private var statusClickMonitor: Any?
    private var hotKeyRef: EventHotKeyRef?
    private var hotKeyHandler: EventHandlerRef?
    private var pendingHotKeyError: String?
    private var loggedHotKey = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        let showsDock = model?.settings.showsDockIcon ?? false
        NSApp.setActivationPolicy(showsDock ? .regular : .accessory)
        installQuitMenu()
        installStatusItemClickMonitor()
        applyGlobalShortcut(model?.settings.globalShortcutEnabled ?? true)
        scheduleStatusItemCheck()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard StatusItemVisibility.shouldRevealOnReopen(hasVisibleWindows: flag) else { return true }
        NSApp.activate(ignoringOtherApps: true)
        if let model {
            model.showMiniPlayer()
            model.logger.event("app.reopen", metadata: ["hadWindows": String(flag)])
        } else {
            miniPanel.setVisible(true)
        }
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        model?.noteTermination()
        return .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.shutdown()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    @objc func quit(_ sender: Any?) {
        model?.shutdown()
        NSApp.terminate(nil)
    }

    /// Right-click or Option-click on the menu-bar icon toggles the mini player and does not open the popover.
    func installStatusItemClickMonitor() {
        statusClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            guard let self else { return event }
            guard self.eventHitsStatusItem(event) else { return event }
            let option = event.modifierFlags.contains(.option)
            let right = event.type == .rightMouseDown
            if right || option {
                DispatchQueue.main.async {
                    MainActor.assumeIsolated {
                        self.toggleMiniPlayerFromShortcut()
                    }
                }
                return nil
            }
            return event
        }
    }

    private func eventHitsStatusItem(_ event: NSEvent) -> Bool {
        guard let window = event.window else { return false }
        if window.frame.height > 48 { return false }
        let location = event.locationInWindow
        let hit = window.contentView?.hitTest(location)
        if hit is NSStatusBarButton || window.contentView is NSStatusBarButton {
            return true
        }
        let typeName = String(describing: type(of: window))
        return typeName.contains("Status")
    }

    func toggleMiniPlayerFromShortcut() {
        guard let model else { return }
        if model.isMiniPlayerVisible {
            model.hideMiniPlayer()
            model.logger.event("miniPlayer.shortcut", metadata: ["visible": "false"])
        } else {
            model.showMiniPlayer()
            model.logger.event("miniPlayer.shortcut", metadata: ["visible": "true"])
        }
    }

    private func registerMiniPlayerHotKey() {
        if hotKeyRef != nil { return }
        guard ensureHotKeyHandler() else { return }
        let hotKeyID = EventHotKeyID(signature: OSType(0x4C6F7452), id: 1)
        let status = RegisterEventHotKey(
            UInt32(kVK_ANSI_L),
            UInt32(cmdKey | shiftKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status != noErr {
            hotKeyRef = nil
            noteHotKeyFailure("RegisterEventHotKey failed (\(status))")
        } else if let model, !loggedHotKey {
            loggedHotKey = true
            model.hotkeyNotice = nil
            model.logger.event("hotkey.registered", metadata: ["keys": "cmd-shift-l", "enabled": "true"])
        }
    }

    private func scheduleStatusItemCheck() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self?.revealIfStatusItemHidden()
        }
    }

    private func revealIfStatusItemHidden() {
        guard let model else { return }
        let window = Self.statusButtonWindow()
        let screens = NSScreen.screens.map(\.frame)
        let sides = Self.menuBarSideAreas()
        let onScreen = window.map { item in
            StatusItemVisibility.isOnScreen(
                isVisible: item.isVisible,
                occlusionVisible: item.occlusionState.contains(.visible),
                frame: item.frame,
                screens: screens,
                menuBarSideAreas: sides
            )
        } ?? false
        model.menuBarIconOnScreen = window != nil && onScreen
        let open = StatusItemVisibility.shouldOpenPlayer(buttonFound: window != nil, buttonOnScreen: onScreen)
        model.logger.event("statusItem.check", metadata: [
            "found": String(window != nil),
            "onScreen": String(onScreen),
            "openPlayer": String(open),
        ])
        if !model.settings.didShowMenuBarHint {
            if !CommandLine.arguments.contains("--uitest") {
                model.noteMenuBarHintShown()
            }
            model.showMiniPlayer()
            return
        }
        if open {
            model.showMiniPlayer()
        }
    }

    private static func statusButtonWindow() -> NSWindow? {
        NSApp.windows.first { window in
            let height = window.frame.height
            guard height > 0, height <= 48 else { return false }
            if window.contentView is NSStatusBarButton { return true }
            if window.contentView?.subviews.contains(where: { $0 is NSStatusBarButton }) == true { return true }
            return String(describing: type(of: window)).contains("Status")
        }
    }

    private static func menuBarSideAreas() -> [CGRect] {
        var areas: [CGRect] = []
        for screen in NSScreen.screens {
            if let left = screen.auxiliaryTopLeftArea { areas.append(left) }
            if let right = screen.auxiliaryTopRightArea { areas.append(right) }
        }
        return areas
    }

    private func unregisterMiniPlayerHotKey() {
        guard let hotKeyRef else { return }
        UnregisterEventHotKey(hotKeyRef)
        self.hotKeyRef = nil
    }

    private func ensureHotKeyHandler() -> Bool {
        if hotKeyHandler != nil { return true }
        var spec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            lotRadioMiniPlayerHotKey,
            1,
            &spec,
            userData,
            &hotKeyHandler
        )
        if status != noErr {
            hotKeyHandler = nil
            noteHotKeyFailure("InstallEventHandler failed (\(status))")
            return false
        }
        return true
    }

    private func noteHotKeyFailure(_ message: String) {
        if let model {
            model.hotkeyNotice = "Cmd-Shift-L didn't register. Another app may be using it."
            model.logger.error("hotkey.register", message: message, stack: nil)
        } else {
            pendingHotKeyError = message
        }
    }

    private func installQuitMenu() {
        let quit = NSMenuItem(title: "Quit Lot Radio", action: #selector(quit(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]
        quit.target = self
        let appMenu = NSMenu()
        appMenu.addItem(quit)
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        let mini = NSMenuItem(title: "Mini Player", action: #selector(toggleMiniFromMenu(_:)), keyEquivalent: "")
        mini.target = self
        appMenu.addItem(mini)
        let main = NSMenu()
        main.addItem(appItem)
        NSApp.mainMenu = main
    }

    @objc func toggleMiniFromMenu(_ sender: Any?) {
        toggleMiniPlayerFromShortcut()
    }
}

private func lotRadioMiniPlayerHotKey(
    _ nextHandler: EventHandlerCallRef?,
    _ event: EventRef?,
    _ userData: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let userData else { return noErr }
    let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
    DispatchQueue.main.async {
        MainActor.assumeIsolated {
            delegate.toggleMiniPlayerFromShortcut()
        }
    }
    return noErr
}

enum MenuBarExtraDismissal {
    /// Hides the menu-bar popover window after the floating player is opened.
    static func close() {
        for window in NSApp.windows where window.isVisible {
            if window.identifier?.rawValue == "lot-radio-mini" { continue }
            if window.identifier?.rawValue == "lot-radio-fullscreen" { continue }
            if window.title == "Lot Radio" || window.title == "Mini Player" { continue }
            if window.frame.height < 48 { continue }
            window.orderOut(nil)
        }
    }
}
