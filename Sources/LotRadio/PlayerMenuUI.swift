import AppKit
import LotRadioCore
import SwiftUI

enum PlayerMenuPage: String {
    case root, share, theme, layout, about, info
}

/// The same ••• panel in the popover, mini player, and full screen.
struct PlayerMenuPanel: View {
    @EnvironmentObject private var model: AppModel
    @Binding var page: PlayerMenuPage
    var onMiniPlayer: () -> Void
    var onClose: () -> Void
    @State private var selection = 0
    @State private var typed = ""
    @State private var copied = false

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }
    private var items: [PlayerMenuModel.Item] { PlayerMenuModel.items() }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch page {
            case .root: root
            case .share: sharePanel
            case .theme: themePanel
            case .layout: layoutPanel
            case .about: aboutPanel
            case .info: infoPanel
            }
            if copied {
                Label("Copied", systemImage: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .accessibilityLabel("Copied")
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .frame(width: 248)
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(page == .root ? "Menu" : pageTitle)
        .onKeyPress(phases: .down) { press in
            handle(press)
        }
        .focusable()
    }

    private var pageTitle: String {
        switch page {
        case .root: return "Menu"
        case .share: return "Share"
        case .theme: return "Theme"
        case .layout: return "Layout"
        case .about: return "About"
        case .info: return "Show Info"
        }
    }

    private var root: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(PlayerMenuModel.sections().enumerated()), id: \.offset) { _, section in
                Text(section.name)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityLabel("\(section.name), section")
                ForEach(section.items) { item in
                    menuRow(item)
                }
            }
            if let notice = model.hotkeyNotice {
                Text(notice)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.onAir)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
            }
            if let refusal = model.dockRefusal {
                Text(refusal)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.onAir)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 8)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.bottom, 8)
    }

    private func menuRow(_ item: PlayerMenuModel.Item) -> some View {
        let index = items.firstIndex(of: item) ?? 0
        return Button {
            activate(item.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: item.systemImage)
                    .frame(width: 16)
                Text(rowTitle(item))
                    .font(.system(size: 13, weight: .medium))
                Spacer(minLength: 0)
                if item.id == .miniPlayer {
                    Text("⌘⇧L")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .accessibilityLabel("Command Shift L")
                }
                if item.id == .quit {
                    Text("⌘Q")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .accessibilityLabel("Command Q")
                }
            }
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(selection == index ? accent.opacity(0.28) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(rowTitle(item))
        .accessibilityAddTraits(.isButton)
    }

    private func rowTitle(_ item: PlayerMenuModel.Item) -> String {
        switch item.id {
        case .dock: return model.settings.showsDockIcon ? "Show in Dock, on" : "Show in Dock"
        case .shortcut: return model.settings.globalShortcutEnabled ? "Global shortcut, on" : "Global shortcut, off"
        default: return item.title
        }
    }

    private func activate(_ id: PlayerMenuModel.Item.ID) {
        switch id {
        case .share: page = .share
        case .schedule: onClose()
        case .miniPlayer: onMiniPlayer()
        case .theme: page = .theme
        case .layout: page = .layout
        case .dock:
            model.setShowsDockIcon(!model.settings.showsDockIcon)
        case .shortcut:
            model.setGlobalShortcutEnabled(!model.settings.globalShortcutEnabled)
        case .showInfo: page = .info
        case .website:
            NSWorkspace.shared.open(LotRadioDefaults.siteURL)
            onClose()
        case .about: page = .about
        case .quit:
            model.shutdown()
            NSApp.terminate(nil)
        }
    }

    private var sharePanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            panelHeader("Share")
            if let show = model.nowPlaying, !show.artists.isEmpty {
                sectionLabel("Artists")
                ArtistLine(artists: show.artists, showTitle: show.title, showPage: show.pageURL)
                    .padding(.horizontal, 12)
            }
            if let show = model.nowPlaying, !show.genres.isEmpty {
                sectionLabel("Genres")
                GenrePills(genres: show.genres, accent: accent, showTitle: show.title, showPage: show.pageURL)
                    .padding(.horizontal, 12)
            }
            Button(action: copyLink) {
                Label("Copy Link", systemImage: copied ? "checkmark" : "link")
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.text)
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
            .accessibilityLabel(copied ? "Copied" : "Copy Link")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Share")
    }

    private var themePanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            panelHeader("Theme")
            ForEach(AccentTheme.allCases, id: \.self) { theme in
                Button {
                    model.setAccent(theme)
                } label: {
                    HStack {
                        Circle().fill(Theme.accentColor(for: theme)).frame(width: 10, height: 10)
                        Text(theme.title)
                        Spacer()
                        if model.settings.accentTheme == theme {
                            Image(systemName: "checkmark")
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Theme")
    }

    private var layoutPanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            panelHeader("Layout")
            ForEach(MiniPlayerLayout.allCases, id: \.self) { layout in
                Button {
                    model.setMiniLayout(layout)
                } label: {
                    HStack {
                        Text(layout.title)
                        Spacer()
                        if model.settings.miniLayout == layout {
                            Image(systemName: "checkmark")
                        }
                    }
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.bottom, 8)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Layout")
    }

    private var aboutPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            panelHeader("About")
            Text("Version \(LotRadioVersion.marketing). A personal player for The Lot Radio. Nothing you do is collected or sent anywhere.")
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .padding(.horizontal, 12)
            Button("Show logs") { revealLogs() }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.text)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
                .accessibilityLabel("Show logs")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("About")
    }

    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            panelHeader("Show Info")
            if let show = model.nowPlaying {
                Text(show.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .padding(.horizontal, 12)
                if !show.artists.isEmpty {
                    Text(show.artists.joined(separator: ", "))
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 12)
                        .accessibilityLabel("Hosts \(show.artists.joined(separator: ", "))")
                }
                if !show.genres.isEmpty {
                    Text(show.genres.joined(separator: ", "))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 12)
                }
                if let blurb = show.blurb {
                    Text(blurb)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 10)
                }
            } else {
                Text("No show details on the schedule right now.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Show Info")
    }

    private func panelHeader(_ title: String) -> some View {
        HStack {
            Button { page = .root } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .bold))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back")
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            Spacer()
        }
        .foregroundStyle(Theme.text)
        .padding(10)
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .padding(.horizontal, 12)
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel("\(title), section")
    }

    private func copyLink() {
        let url = model.nowPlaying?.pageURL ?? LotRadioDefaults.siteURL
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.absoluteString, forType: .string)
        copied = true
        AccessibilityNotification.Announcement("Copied").post()
    }

    private func revealLogs() {
        let url = FileEventLogger.defaultDirectory()
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    private func handle(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .escape {
            if page != .root {
                page = .root
            } else {
                onClose()
            }
            return .handled
        }
        if press.key == .upArrow {
            selection = max(0, selection - 1)
            return .handled
        }
        if press.key == .downArrow {
            selection = min(items.count - 1, selection + 1)
            return .handled
        }
        if press.key == .return {
            if page == .root, items.indices.contains(selection) {
                activate(items[selection].id)
            }
            return .handled
        }
        if page == .root, let scalar = press.characters.first, scalar.isLetter {
            typed.append(scalar)
            if let match = items.firstIndex(where: { $0.title.lowercased().hasPrefix(typed.lowercased()) }) {
                selection = match
            } else {
                typed = String(scalar)
            }
        }
        return .ignored
    }
}

struct PlayerMenuButton: View {
    @Binding var isOpen: Bool
    var body: some View {
        Button { isOpen.toggle() } label: {
            Text("•••")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(Theme.muted)
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("More")
    }
}
