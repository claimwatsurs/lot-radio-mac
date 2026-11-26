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
                    appDelegate.miniPanel.attach(model: model)
                }
        } label: {
            MenuBarLabel(isPlaying: model.isPlaying)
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

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }

    func applicationWillTerminate(_ notification: Notification) {
        // AppModel.shutdown is invoked from the SwiftUI lifecycle when possible.
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}
