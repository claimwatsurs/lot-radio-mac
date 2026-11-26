import AppKit
import SwiftUI

@main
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
                }
        } label: {
            MenuBarLabel(isPlaying: model.isPlaying)
                .onAppear {
                    model.start()
                    appDelegate.attach(model: model)
                }
        }
        .menuBarExtraStyle(.window)
        .onChange(of: model.isMiniPlayerVisible) { _, visible in
            appDelegate.miniPanel.attach(model: model)
            appDelegate.miniPanel.setVisible(visible)
        }

        Settings {
            SettingsView()
                .environmentObject(model)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let miniPanel = MiniPlayerPanelController()

    private weak var model: AppModel?

    func attach(model: AppModel) {
        self.model = model
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installQuitMenu()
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

    private func installQuitMenu() {
        let quit = NSMenuItem(title: "Quit Lot Radio", action: #selector(quit(_:)), keyEquivalent: "q")
        quit.keyEquivalentModifierMask = [.command]
        quit.target = self
        let appMenu = NSMenu()
        appMenu.addItem(quit)
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        let main = NSMenu()
        main.addItem(appItem)
        NSApp.mainMenu = main
    }
}
