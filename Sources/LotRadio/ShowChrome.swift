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
    static func present(message: String) {
        let picker = NSSharingServicePicker(items: [message as NSString, LotRadioDefaults.siteURL as NSURL])
        picker.delegate = LotSharePickerDelegate.shared
        guard let view = NSApp.keyWindow?.contentView ?? NSApp.mainWindow?.contentView else { return }
        let rect = NSRect(x: view.bounds.midX - 1, y: view.bounds.midY, width: 2, height: 2)
        picker.show(relativeTo: rect, of: view, preferredEdge: .minY)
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

struct SpotifyGlyph: View {
    var body: some View {
        ZStack {
            Circle().fill(Color(red: 0.11, green: 0.73, blue: 0.33))
            VStack(spacing: 1.2) {
                Capsule().frame(width: 7, height: 1.2)
                Capsule().frame(width: 6, height: 1.2)
                Capsule().frame(width: 5, height: 1.2)
            }
            .foregroundStyle(.black)
        }
        .accessibilityLabel("Find on Spotify")
    }
}

struct SpotifyFindButton: View {
    enum Kind { case artist, genre }
    var kind: Kind
    var query: String
    var showTitle: String?
    var showPage: URL?

    var body: some View {
        HStack(spacing: 4) {
            Button(action: openSpotify) {
                SpotifyGlyph()
                    .frame(width: 12, height: 12)
            }
            .buttonStyle(.plain)
            .help("Find on Spotify")
            DiscoveryLinksMenu(kind: kind, query: query, showTitle: showTitle, showPage: showPage)
        }
        .contextMenu {
            Button("Find on Spotify", action: openSpotify)
            Button("Search YouTube") { openWeb(MediaSearch.youtube(query: MediaSearch.contextualQuery(name: query, showTitle: showTitle))) }
            Button("Search SoundCloud") { openWeb(MediaSearch.soundcloud(query: query)) }
            if let showPage {
                Button("Open show page") { openWeb(showPage) }
            }
        }
    }

    private func openSpotify() {
        switch kind {
        case .artist: SpotifyOpener.openArtist(query)
        case .genre: SpotifyOpener.openGenre(query)
        }
    }

    private func openWeb(_ url: URL) {
        NSWorkspace.shared.open(url)
    }
}

struct DiscoveryLinksMenu: View {
    var kind: SpotifyFindButton.Kind
    var query: String
    var showTitle: String?
    var showPage: URL?
    @Environment(\.releaseScreenshot) private var releaseScreenshot

    var body: some View {
        if releaseScreenshot {
            menuLabel
        } else {
            menu
        }
    }

    private var menu: some View {
        Menu {
            Button("Spotify search") { openSpotify() }
            Button("YouTube search") {
                NSWorkspace.shared.open(MediaSearch.youtube(query: MediaSearch.contextualQuery(name: query, showTitle: showTitle)))
            }
            Button("SoundCloud search") {
                NSWorkspace.shared.open(MediaSearch.soundcloud(query: query))
            }
            if let showPage {
                Button("Show page on thelotradio.com") {
                    NSWorkspace.shared.open(showPage)
                }
            }
        } label: {
            menuLabel
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Links")
    }

    private var menuLabel: some View {
        Image(systemName: "link")
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(Theme.muted)
            .accessibilityLabel("Links")
    }

    private func openSpotify() {
        switch kind {
        case .artist: SpotifyOpener.openArtist(query)
        case .genre: SpotifyOpener.openGenre(query)
        }
    }
}

struct ArtistLine: View {
    var artists: [String]
    var showTitle: String? = nil
    var showPage: URL? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(artists, id: \.self) { artist in
                HStack(spacing: 6) {
                    Text(artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    SpotifyFindButton(kind: .artist, query: artist, showTitle: showTitle, showPage: showPage)
                }
            }
        }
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
                HStack(spacing: 4) {
                    Text(genre)
                        .font(.system(size: 10, weight: .semibold))
                    SpotifyFindButton(kind: .genre, query: genre, showTitle: showTitle, showPage: showPage)
                }
                .foregroundStyle(accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(accent.opacity(0.16), in: Capsule())
                .contextMenu {
                    Button("Find on Spotify") { SpotifyOpener.openGenre(genre) }
                }
            }
        }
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
