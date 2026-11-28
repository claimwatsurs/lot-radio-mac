import AppKit
import LotRadioCore
import SwiftUI

struct VolumeBar: View {
    @Binding var value: Double
    var accent: Color
    var onEditingChanged: (Bool) -> Void = { _ in }
    @Environment(\.releaseScreenshot) private var releaseScreenshot

    var body: some View {
        Group {
            if releaseScreenshot {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.18))
                        Capsule()
                            .fill(accent)
                            .frame(width: geo.size.width * CGFloat(min(max(value, 0), 1)))
                    }
                }
                .frame(height: 6)
            } else {
                Slider(value: $value, in: 0...1, onEditingChanged: onEditingChanged)
                    .tint(accent)
            }
        }
        .accessibilityLabel("Volume")
        .accessibilityIdentifier("volume")
    }
}

struct ShareRow: View {
    var show: Show?
    @Environment(\.releaseScreenshot) private var releaseScreenshot

    var body: some View {
        HStack(spacing: 12) {
            if releaseScreenshot {
                Label("Share", systemImage: "square.and.arrow.up")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.muted)
            } else {
                ShareWell(message: message, url: LotRadioDefaults.siteURL)
            }
            Button("Copy Link") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(LotRadioDefaults.siteURL.absoluteString, forType: .string)
            }
            .buttonStyle(.plain)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Theme.muted)
        }
    }

    private var message: String {
        MediaSearch.shareMessage(showTitle: show?.title, artists: show?.artists ?? [])
    }
}

struct ShareWell: NSViewRepresentable {
    var message: String
    var url: URL

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(title: "Share", target: context.coordinator, action: #selector(Coordinator.share(_:)))
        button.bezelStyle = .inline
        button.isBordered = false
        button.font = .systemFont(ofSize: 11, weight: .medium)
        button.contentTintColor = .secondaryLabelColor
        return button
    }

    func updateNSView(_ nsView: NSButton, context: Context) {
        context.coordinator.message = message
        context.coordinator.url = url
    }

    func makeCoordinator() -> Coordinator { Coordinator(message: message, url: url) }

    final class Coordinator: NSObject {
        var message: String
        var url: URL
        init(message: String, url: URL) {
            self.message = message
            self.url = url
        }

        @objc func share(_ sender: NSButton) {
            let picker = NSSharingServicePicker(items: [message as NSString, url as NSURL])
            picker.delegate = LotSharePickerDelegate.shared
            picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
        }
    }
}

enum SharePresenter {
    static func present(message: String, log: ((String) -> Void)? = nil) {
        let picker = NSSharingServicePicker(items: [message as NSString, LotRadioDefaults.siteURL as NSURL])
        picker.delegate = LotSharePickerDelegate.shared
        if let view = NSApp.keyWindow?.contentView ?? NSApp.mainWindow?.contentView {
            let rect = NSRect(x: view.bounds.midX - 1, y: view.bounds.midY, width: 2, height: 2)
            picker.show(relativeTo: rect, of: view, preferredEdge: .minY)
            return
        }
        if let anchor = statusItemAnchor() {
            log?("No key window. Anchored the share menu to the menu bar.")
            picker.show(relativeTo: anchor.bounds, of: anchor, preferredEdge: .minY)
            return
        }
        copyStationLink()
        log?("No window to anchor the share menu. Copied the station link.")
    }

    private static func statusItemAnchor() -> NSView? {
        for window in NSApp.windows where window.frame.height > 0 && window.frame.height <= 48 {
            if let button = window.contentView as? NSStatusBarButton { return button }
            if let button = window.contentView?.subviews.first(where: { $0 is NSStatusBarButton }) {
                return button
            }
            if String(describing: type(of: window)).contains("Status"), let content = window.contentView {
                return content
            }
        }
        return nil
    }

    static func copyStationLink() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(LotRadioDefaults.siteURL.absoluteString, forType: .string)
    }
}

final class LotSharePickerDelegate: NSObject, NSSharingServicePickerDelegate {
    static let shared = LotSharePickerDelegate()

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        let image = NSImage(systemSymbolName: "link", accessibilityDescription: "Copy Link") ?? NSImage()
        let copy = NSSharingService(title: "Copy Link", image: image, alternateImage: nil) {
            SharePresenter.copyStationLink()
        }
        return [copy] + proposedServices
    }
}

enum SpotifyOpener {
    static func openArtist(_ name: String) {
        let installed = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "spotify:search:Lot")!) != nil
        NSWorkspace.shared.open(SpotifyLookup.artistURL(name: name, appInstalled: installed))
    }

    static func openGenre(_ genre: String) {
        let installed = NSWorkspace.shared.urlForApplication(toOpen: URL(string: "spotify:search:Lot")!) != nil
        NSWorkspace.shared.open(SpotifyLookup.genreURL(genre, appInstalled: installed))
    }
}

struct NameLinkCommands {
    var kind: NameShareButton.Kind
    var name: String
    var showTitle: String?
    var showPage: URL?

    func spotify() {
        switch kind {
        case .artist: SpotifyOpener.openArtist(name)
        case .genre: SpotifyOpener.openGenre(name)
        }
    }

    func youtube() {
        let query = MediaSearch.contextualQuery(name: name, showTitle: showTitle)
        NSWorkspace.shared.open(MediaSearch.youtube(query: query))
    }

    func soundcloud() {
        NSWorkspace.shared.open(MediaSearch.soundcloud(query: name))
    }

    func openShowPage() {
        guard let showPage else { return }
        NSWorkspace.shared.open(showPage)
    }

    func copyName() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(name, forType: .string)
    }
}

/// Holds the AppKit view the name menu is anchored to, so the button can stay visible while the menu is open.
final class NameMenuAnchor: ObservableObject {
    fileprivate weak var view: NSView?

    func pop(_ commands: NameLinkCommands) {
        guard let view else { return }
        let menu = NSMenu()
        menu.autoenablesItems = false
        add(menu, title: "Spotify", action: commands.spotify)
        add(menu, title: "YouTube", action: commands.youtube)
        add(menu, title: "SoundCloud", action: commands.soundcloud)
        if commands.showPage != nil {
            add(menu, title: "Lot Radio show page", action: commands.openShowPage)
        }
        menu.addItem(.separator())
        add(menu, title: "Copy name", action: commands.copyName)
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height), in: view)
    }

    private func add(_ menu: NSMenu, title: String, action: @escaping () -> Void) {
        let item = NSMenuItem(title: title, action: #selector(NameMenuActionBox.run), keyEquivalent: "")
        let box = NameMenuActionBox(action)
        item.target = box
        item.representedObject = box
        menu.addItem(item)
    }
}

private final class NameMenuActionBox: NSObject {
    let action: () -> Void
    init(_ action: @escaping () -> Void) { self.action = action }
    @objc func run() { action() }
}

private struct NameMenuAnchorView: NSViewRepresentable {
    var anchor: NameMenuAnchor

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.setAccessibilityElement(false)
        anchor.view = view
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        anchor.view = nsView
    }
}

/// One share button per name. The slot stays put so showing it does not move the text.
struct NameShareButton: View {
    enum Kind { case artist, genre }
    var kind: Kind
    var name: String
    var showTitle: String?
    var showPage: URL?
    var tint: Color = Theme.muted
    var rowHovering: Bool
    @Binding var openToken: Int

    @StateObject private var anchor = NameMenuAnchor()
    @State private var menuOpen = false
    @FocusState private var focused: Bool
    @Environment(\.releaseScreenshot) private var releaseScreenshot
    @Environment(\.revealedLinkName) private var revealedName

    private var shown: Bool {
        rowHovering || focused || menuOpen || revealedName == name
    }

    private var commands: NameLinkCommands {
        NameLinkCommands(kind: kind, name: name, showTitle: showTitle, showPage: showPage)
    }

    var body: some View {
        Group {
            if releaseScreenshot {
                icon
                    .opacity(shown ? 1 : 0)
                    .accessibilityLabel("Links for \(name)")
            } else {
                Button(action: openMenu) {
                    icon.opacity(shown ? 1 : 0)
                }
                .buttonStyle(.plain)
                .focusable()
                .focused($focused)
                .accessibilityLabel("Links for \(name)")
                .background(NameMenuAnchorView(anchor: anchor))
            }
        }
        .frame(width: 14, height: 14)
        .onChange(of: openToken) { _, token in
            guard token > 0 else { return }
            openMenu()
        }
    }

    private var icon: some View {
        Image(systemName: "square.and.arrow.up")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(tint)
    }

    private func openMenu() {
        let commands = commands
        menuOpen = true
        DispatchQueue.main.async {
            anchor.pop(commands)
            menuOpen = false
        }
    }
}

private struct NameLinkAccess: ViewModifier {
    var commands: NameLinkCommands
    var openMenu: () -> Void

    func body(content: Content) -> some View {
        content
            .contextMenu {
                Button("Spotify", action: commands.spotify)
                Button("YouTube", action: commands.youtube)
                Button("SoundCloud", action: commands.soundcloud)
                if commands.showPage != nil {
                    Button("Lot Radio show page", action: commands.openShowPage)
                }
                Divider()
                Button("Copy name", action: commands.copyName)
            }
            .accessibilityAction(named: Text("Links for \(commands.name)"), openMenu)
            .accessibilityAction(named: Text("Spotify"), commands.spotify)
            .accessibilityAction(named: Text("YouTube"), commands.youtube)
            .accessibilityAction(named: Text("SoundCloud"), commands.soundcloud)
            .accessibilityAction(named: Text("Copy name"), commands.copyName)
            .modifier(ShowPageAccess(enabled: commands.showPage != nil, action: commands.openShowPage))
    }
}

private struct ShowPageAccess: ViewModifier {
    var enabled: Bool
    var action: () -> Void

    @ViewBuilder
    func body(content: Content) -> some View {
        if enabled {
            content.accessibilityAction(named: Text("Lot Radio show page"), action)
        } else {
            content
        }
    }
}

struct ArtistLine: View {
    var artists: [String]
    var showTitle: String? = nil
    var showPage: URL? = nil
    var font: Font = .system(size: 12, weight: .medium)
    var color: Color = Theme.text

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(artists, id: \.self) { artist in
                NameRow(
                    name: artist,
                    kind: .artist,
                    showTitle: showTitle,
                    showPage: showPage,
                    font: font,
                    color: color
                )
            }
        }
    }
}

private struct NameRow: View {
    var name: String
    var kind: NameShareButton.Kind
    var showTitle: String?
    var showPage: URL?
    var font: Font
    var color: Color
    @State private var hovering = false
    @State private var openToken = 0

    private var commands: NameLinkCommands {
        NameLinkCommands(kind: kind, name: name, showTitle: showTitle, showPage: showPage)
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(name)
                .font(font)
                .foregroundStyle(color)
                .lineLimit(1)
            NameShareButton(
                kind: kind,
                name: name,
                showTitle: showTitle,
                showPage: showPage,
                tint: color.opacity(0.7),
                rowHovering: hovering,
                openToken: $openToken
            )
        }
        .onHover { hovering = $0 }
        .modifier(NameLinkAccess(commands: commands) { openToken += 1 })
    }
}

struct GenrePills: View {
    var genres: [String]
    var accent: Color
    var showTitle: String? = nil
    var showPage: URL? = nil
    @Environment(\.releaseScreenshot) private var releaseScreenshot

    var body: some View {
        if genres.isEmpty {
            EmptyView()
        } else if releaseScreenshot {
            pills
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                pills
            }
        }
    }

    private var pills: some View {
        HStack(spacing: 6) {
            ForEach(genres, id: \.self) { genre in
                GenrePill(genre: genre, accent: accent, showTitle: showTitle, showPage: showPage)
            }
        }
    }
}

private struct GenrePill: View {
    var genre: String
    var accent: Color
    var showTitle: String?
    var showPage: URL?
    @State private var hovering = false
    @State private var openToken = 0

    private var commands: NameLinkCommands {
        NameLinkCommands(kind: .genre, name: genre, showTitle: showTitle, showPage: showPage)
    }

    var body: some View {
        HStack(spacing: 4) {
            Text(genre)
                .font(.system(size: 10, weight: .semibold))
            NameShareButton(
                kind: .genre,
                name: genre,
                showTitle: showTitle,
                showPage: showPage,
                tint: accent,
                rowHovering: hovering,
                openToken: $openToken
            )
        }
        .foregroundStyle(accent)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(accent.opacity(0.16), in: Capsule())
        .onHover { hovering = $0 }
        .modifier(NameLinkAccess(commands: commands) { openToken += 1 })
    }
}

private struct ExpandableBlurb: View {
    var text: String
    @State private var expanded = false

    private var canExpand: Bool { text.count > 70 }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .lineLimit(expanded || !canExpand ? nil : 2)
                .frame(maxWidth: .infinity, alignment: .leading)
            if canExpand {
                Button(expanded ? "Show less" : "Show more") {
                    expanded.toggle()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.accent)
            }
        }
    }
}

struct ShowInfoBlock: View {
    var show: Show?
    var upcoming: Show?
    var accent: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let show {
                if !show.artists.isEmpty {
                    ArtistLine(artists: show.artists, showTitle: show.title, showPage: show.pageURL)
                }
                GenrePills(genres: show.genres, accent: accent, showTitle: show.title, showPage: show.pageURL)
                ShareRow(show: show)
                if let blurb = show.blurb {
                    ExpandableBlurb(text: blurb)
                }
            } else {
                Text("No show details on the schedule right now.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            if let upcoming {
                Text("Up next")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.8)
                    .foregroundStyle(Theme.muted)
                Text("\(upcoming.title) · \(upcoming.timeRangeLabel)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
            }
        }
    }
}
