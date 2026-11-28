import AppKit
import LotRadioCore
import SwiftUI

/// Pops a native menu from the ••• button. The menu floats above the window.
struct NativeMenuButton: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.releaseScreenshot) private var releaseScreenshot
    var surface: PlayerMenuModel.Surface = .main
    var onSchedule: () -> Void
    var onMiniPlayer: () -> Void
    var onFullScreen: () -> Void = {}

    var body: some View {
        Group {
            if releaseScreenshot {
                Image(systemName: "ellipsis")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
            } else {
                MenuAnchor(model: model, surface: surface, onSchedule: onSchedule, onMiniPlayer: onMiniPlayer, onFullScreen: onFullScreen)
                    .frame(width: 28, height: 28)
            }
        }
        .accessibilityLabel("More")
        .accessibilityIdentifier("player-menu")
    }
}

private struct MenuAnchor: NSViewRepresentable {
    var model: AppModel
    var surface: PlayerMenuModel.Surface
    var onSchedule: () -> Void
    var onMiniPlayer: () -> Void
    var onFullScreen: () -> Void

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton()
        button.image = NSImage(systemSymbolName: "ellipsis", accessibilityDescription: "More")
        button.imageScaling = .scaleProportionallyDown
        button.bezelStyle = .inline
        button.isBordered = false
        button.focusRingType = .none
        button.setButtonType(.momentaryPushIn)
        button.target = context.coordinator
        button.action = #selector(Coordinator.pop(_:))
        button.setAccessibilityLabel("More")
        button.setAccessibilityIdentifier("player-menu")
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.model = model
        context.coordinator.surface = surface
        context.coordinator.onSchedule = onSchedule
        context.coordinator.onMiniPlayer = onMiniPlayer
        context.coordinator.onFullScreen = onFullScreen
        button.focusRingType = .none
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(model: model, surface: surface, onSchedule: onSchedule, onMiniPlayer: onMiniPlayer, onFullScreen: onFullScreen)
    }

    @MainActor
    final class Coordinator: NSObject {
        var model: AppModel
        var surface: PlayerMenuModel.Surface
        var onSchedule: () -> Void
        var onMiniPlayer: () -> Void
        var onFullScreen: () -> Void
        private var actions: [MenuAction] = []
        private var openMenu: NSMenu?

        init(
            model: AppModel,
            surface: PlayerMenuModel.Surface,
            onSchedule: @escaping () -> Void,
            onMiniPlayer: @escaping () -> Void,
            onFullScreen: @escaping () -> Void
        ) {
            self.model = model
            self.surface = surface
            self.onSchedule = onSchedule
            self.onMiniPlayer = onMiniPlayer
            self.onFullScreen = onFullScreen
        }

        @objc nonisolated func pop(_ sender: NSButton) {
            MainActor.assumeIsolated {
                let built = NativeMenuBuilder.menu(
                    model: model,
                    surface: surface,
                    onSchedule: onSchedule,
                    onMiniPlayer: onMiniPlayer,
                    onFullScreen: onFullScreen
                )
                actions = built.actions
                openMenu = built.menu
                let button = sender
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    button.window?.makeKeyAndOrderFront(nil)
                    NSApp.activate(ignoringOtherApps: true)
                    let relay = FullScreenPlayerController.shared.escapeRelay
                    relay.menuOpen = true
                    self.openMenu?.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height + 4), in: button)
                    relay.menuOpen = false
                }
            }
        }
    }
}

@MainActor
final class MenuAction: NSObject {
    let perform: () -> Void
    init(_ perform: @escaping () -> Void) { self.perform = perform }
    @objc nonisolated func fire(_ sender: Any?) {
        MainActor.assumeIsolated { perform() }
    }
}

@MainActor
enum NativeMenuBuilder {
    struct Built {
        var menu: NSMenu
        var actions: [MenuAction]
    }

    static func menu(
        model: AppModel,
        surface: PlayerMenuModel.Surface,
        onSchedule: @escaping () -> Void,
        onMiniPlayer: @escaping () -> Void,
        onFullScreen: @escaping () -> Void
    ) -> Built {
        var actions: [MenuAction] = []
        let menu = NSMenu()
        menu.autoenablesItems = false
        for item in PlayerMenuModel.items(for: surface) {
            switch item.id {
            case .share:
                menu.addItem(submenu(item.title, shareMenu(model: model, actions: &actions)))
            case .theme:
                let themes = themeMenu(model: model, actions: &actions)
                themes.title = "Theme"
                let themeItem = submenu("Theme", themes)
                themeItem.setAccessibilityLabel("Theme")
                menu.addItem(themeItem)
            case .fullScreen:
                menu.addItem(actionItem("Full Screen", identifier: "full-screen-menu", actions: &actions) {
                    DispatchQueue.main.async(execute: onFullScreen)
                })
            case .showInfo:
                menu.addItem(submenu(item.title, infoMenu(model: model)))
            case .schedule:
                menu.addItem(actionItem(item.title, identifier: "schedule", actions: &actions, perform: onSchedule))
            case .miniPlayer:
                menu.addItem(actionItem(
                    item.title,
                    identifier: "mini-player",
                    key: "l",
                    modifiers: [.command, .shift],
                    actions: &actions
                ) {
                    DispatchQueue.main.async(execute: onMiniPlayer)
                })
            case .dock:
                let on = model.settings.showsDockIcon
                let entry = actionItem(on ? "Show in Dock, on" : "Show in Dock, off", identifier: "show-in-dock", actions: &actions) {
                    model.setShowsDockIcon(!model.settings.showsDockIcon)
                }
                entry.state = on ? .on : .off
                menu.addItem(entry)
            case .shortcut:
                let on = model.settings.globalShortcutEnabled
                let entry = actionItem(on ? "Global shortcut, on" : "Global shortcut, off", identifier: "global-shortcut", actions: &actions) {
                    model.setGlobalShortcutEnabled(!model.settings.globalShortcutEnabled)
                }
                entry.state = on ? .on : .off
                menu.addItem(entry)
            case .website:
                menu.addItem(actionItem(item.title, identifier: "website", actions: &actions) {
                    NSWorkspace.shared.open(LotRadioDefaults.siteURL)
                })
            case .about:
                menu.addItem(submenu(item.title, aboutMenu(model: model, actions: &actions)))
            case .quit:
                let entry = actionItem(item.title, identifier: "quit", actions: &actions) {
                    model.shutdown()
                    NSApp.terminate(nil)
                }
                menu.addItem(entry)
            }
        }
        if let notice = model.hotkeyNotice {
            menu.addItem(.separator())
            menu.addItem(disabled(notice))
        }
        if let refusal = model.dockRefusal {
            menu.addItem(disabled(refusal))
        }
        return Built(menu: menu, actions: actions)
    }

    private static func submenu(_ title: String, _ child: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = child
        return item
    }

    private static func actionItem(
        _ title: String,
        identifier: String,
        key: String = "",
        modifiers: NSEvent.ModifierFlags = [.command],
        actions: inout [MenuAction],
        perform: @escaping () -> Void
    ) -> NSMenuItem {
        let action = MenuAction(perform)
        actions.append(action)
        let item = NSMenuItem(title: title, action: #selector(MenuAction.fire(_:)), keyEquivalent: key)
        item.keyEquivalentModifierMask = key.isEmpty ? [] : modifiers
        item.target = action
        item.isEnabled = true
        item.identifier = NSUserInterfaceItemIdentifier(identifier)
        item.setAccessibilityIdentifier(identifier)
        return item
    }

    private static func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    private static func themeMenu(model: AppModel, actions: inout [MenuAction]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        for theme in AccentTheme.allCases {
            let item = actionItem(theme.title, identifier: "theme-\(theme.rawValue)", actions: &actions) {
                model.setAccent(theme)
            }
            let selected = model.settings.accentTheme == theme
            item.state = selected ? .on : .off
            item.setAccessibilityValue(selected ? "1" : "0")
            menu.addItem(item)
        }
        return menu
    }

    private static func shareMenu(model: AppModel, actions: inout [MenuAction]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(actionItem("Copy Link", identifier: "copy-link", actions: &actions) {
            copyLink(for: model)
        })
        guard let show = model.nowPlaying else { return menu }
        if !show.artists.isEmpty {
            menu.addItem(.separator())
            for name in show.artists where !name.isEmpty {
                menu.addItem(submenu(name, linkMenu(name: name, show: show, genre: false, actions: &actions)))
            }
        }
        if !show.genres.isEmpty {
            menu.addItem(.separator())
            for genre in show.genres where !genre.isEmpty {
                menu.addItem(submenu(genre, linkMenu(name: genre, show: show, genre: true, actions: &actions)))
            }
        }
        return menu
    }

    private static func linkMenu(name: String, show: Show, genre: Bool, actions: inout [MenuAction]) -> NSMenu {
        let query = MediaSearch.contextualQuery(name: name, showTitle: show.title)
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(actionItem("Spotify", identifier: "spotify", actions: &actions) {
            let url = genre
                ? SpotifyLookup.genreURL(name, appInstalled: false)
                : SpotifyLookup.artistURL(name: name, appInstalled: false)
            NSWorkspace.shared.open(url)
        })
        menu.addItem(actionItem("YouTube", identifier: "youtube", actions: &actions) {
            NSWorkspace.shared.open(MediaSearch.youtube(query: query))
        })
        menu.addItem(actionItem("SoundCloud", identifier: "soundcloud", actions: &actions) {
            NSWorkspace.shared.open(MediaSearch.soundcloud(query: query))
        })
        if let page = show.pageURL {
            menu.addItem(actionItem("Lot Radio show page", identifier: "show-page", actions: &actions) {
                NSWorkspace.shared.open(page)
            })
        }
        menu.addItem(actionItem("Copy name", identifier: "copy-name", actions: &actions) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(name, forType: .string)
        })
        return menu
    }

    private static func infoMenu(model: AppModel) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        let show = model.nowPlaying
        menu.addItem(infoBlock(show?.title ?? "The Lot Radio", emphasis: true))
        if let hosts = show?.artists, !hosts.isEmpty {
            menu.addItem(infoBlock(hosts.joined(separator: ", "), emphasis: false))
        }
        if let genres = show?.genres, !genres.isEmpty {
            menu.addItem(infoBlock(genres.joined(separator: ", "), emphasis: false))
        }
        if let blurb = show?.blurb, !blurb.isEmpty {
            menu.addItem(infoBlock(blurb, emphasis: false))
        }
        return menu
    }

    private static func aboutMenu(model: AppModel, actions: inout [MenuAction]) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(disabled("Lot Radio Player \(LotRadioVersion.marketing)"))
        menu.addItem(actionItem("Show logs", identifier: "show-logs", actions: &actions) {
            let url = FileEventLogger.defaultDirectory()
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            NSWorkspace.shared.open(url)
            _ = model
        })
        return menu
    }

    /// Opaque menu material so the video never shows through the text.
    private static func infoBlock(_ text: String, emphasis: Bool) -> NSMenuItem {
        let width: CGFloat = 260
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = emphasis ? .systemFont(ofSize: 13, weight: .semibold) : .systemFont(ofSize: 12)
        label.textColor = .labelColor
        label.backgroundColor = .clear
        label.isBezeled = false
        label.isEditable = false
        label.isSelectable = true
        label.maximumNumberOfLines = 8
        let textHeight = label.cell?.cellSize(forBounds: NSRect(x: 0, y: 0, width: width - 24, height: 800)).height ?? 18
        let height = max(textHeight, 16) + 12
        let plate = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        plate.wantsLayer = true
        plate.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
        label.frame = NSRect(x: 12, y: 6, width: width - 24, height: max(textHeight, 16))
        plate.addSubview(label)
        let item = NSMenuItem()
        item.view = plate
        item.isEnabled = false
        return item
    }

    private static func copyLink(for model: AppModel) {
        let url = model.nowPlaying?.pageURL ?? LotRadioDefaults.siteURL
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        AccessibilityNotification.Announcement("Copied").post()
    }
}
