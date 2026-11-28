import AppKit
import LotRadioCore
import SwiftUI

/// Renders release stills with ImageRenderer. Sample shows only: no network and no playback.
@MainActor
enum ReleaseScreenshots {
    static func render(to directory: URL) {
        do {
            NSApplication.shared.setActivationPolicy(.prohibited)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let model = sampleModel(theme: .lotYellow, layout: .video)
            let shows = sampleShows()
            model.nowPlaying = shows.live
            model.schedule = [shows.live, shows.later, shows.morning]
            model.playbackState = .playing
            model.volume = 0.72
            model.settings.showsVideo = false

            try render("main-window.png", directory: directory, width: 420, view: popover(schedule: false, model: model))
            var video = model
            video.settings.showsVideo = true
            try render("main-window-video.png", directory: directory, width: 420, view: popover(schedule: false, model: video))
            try render("popover-schedule.png", directory: directory, width: 420, view: popover(schedule: true, model: video))
            let offline = sampleModel(theme: .lotYellow, layout: .video)
            offline.playbackState = .idle
            offline.nowPlaying = shows.live
            offline.settings.showsVideo = true
            try render("popover-offline.png", directory: directory, width: 420, view: popover(schedule: false, model: offline))
            let restream = sampleModel(theme: .lotYellow, layout: .video)
            restream.playbackState = .playing
            restream.settings.showsVideo = true
            restream.nowPlaying = Show(
                id: "picks",
                title: "Staff Picks Restream",
                start: shows.live.start,
                end: shows.live.end,
                artists: ["Guest"],
                genres: ["House"],
                blurb: "A restream."
            )
            try render("popover-restream.png", directory: directory, width: 420, view: popover(schedule: false, model: restream))
            try render("mini-player.png", directory: directory, size: CGSize(width: 480, height: 400), view: mini(model: video, layout: .video))
            try render(
                "fullscreen-bar.png",
                directory: directory,
                size: CGSize(width: 960, height: 540),
                view: FullScreenVideo(player: model.player, controlsVisible: true, escapeRelay: FullScreenEscapeRelay(), onTogglePlayback: {}, onExit: {}).environmentObject(model)
            )
            fputs("release screenshots written to \(directory.path)\n", stderr)
        } catch {
            fputs("screenshots: \(error)\n", stderr)
            exit(1)
        }
    }

    private static func popover(schedule: Bool, model: AppModel) -> some View {
        PopoverView(showsSchedule: schedule)
            .environmentObject(model)
    }

    private static func mini(model: AppModel, layout: MiniPlayerLayout) -> some View {
        let chrome = MiniPlayerChrome()
        chrome.pointerInside = true
        var settings = model.settings
        settings.miniLayout = layout
        model.settings = settings
        return MiniPlayerView()
            .environmentObject(model)
            .environmentObject(chrome)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private static func linksMenu(show: Show) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(show.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.text)
            ArtistLine(artists: show.artists, showTitle: show.title, showPage: show.pageURL)
                .environment(\.revealedLinkName, show.artists.first)
            GenrePills(genres: show.genres, accent: Theme.accentColor(for: .lotYellow), showTitle: show.title, showPage: show.pageURL)
            VStack(alignment: .leading, spacing: 0) {
                menuRow("Spotify", systemImage: "music.note")
                menuRow("YouTube", systemImage: "play.rectangle")
                menuRow("SoundCloud", systemImage: "waveform")
                if show.pageURL != nil {
                    menuRow("Lot Radio show page", systemImage: "safari")
                }
                Divider().background(Color.white.opacity(0.12))
                menuRow("Copy name", systemImage: "doc.on.doc")
            }
            .padding(.vertical, 4)
            .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background)
    }

    private static func menuRow(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
                .frame(width: 16)
            Text(title)
                .font(.system(size: 13))
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
    }

    private static func shareCard(show: Show) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Share")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.text)
            Text(MediaSearch.shareMessage(showTitle: show.title, artists: show.artists))
                .font(.system(size: 12))
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            ShareRow(show: show)
            Text(LotRadioDefaults.siteURL.absoluteString)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Theme.muted)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.background)
    }

    private static func sampleModel(theme: AccentTheme, layout: MiniPlayerLayout) -> AppModel {
        let suite = "LotRadioScreenshots.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let model = AppModel(store: UserDefaultsSettingsStore(defaults: defaults))
        var settings = model.settings
        settings.accentTheme = theme
        settings.miniLayout = layout
        model.settings = settings
        return model
    }

    private static func sampleShows() -> (live: Show, later: Show, morning: Show) {
        let now = Date()
        let calendar = Calendar.current
        let live = Show(
            id: "night-shift",
            title: "Night Shift",
            start: now.addingTimeInterval(-3600),
            end: now.addingTimeInterval(3600),
            artists: ["Nicola Cruz", "Cosmic JD"],
            genres: ["Downtempo", "House"],
            blurb: "A long session of downtempo and leftfield club music. The description stays short in the info tab until you ask to see the rest of it.",
            pageURL: URL(string: "https://www.thelotradio.com/shows/night-shift")
        )
        let later = Show(
            id: "bright-patterns",
            title: "Bright Patterns",
            start: now.addingTimeInterval(3600),
            end: now.addingTimeInterval(3 * 3600),
            artists: ["Vicki Siolos"],
            genres: ["Disco", "Soul"],
            blurb: "Disco and soul."
        )
        let nextDay = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: now)) ?? now.addingTimeInterval(86400)
        let morning = Show(
            id: "morning-cycle",
            title: "Morning Cycle",
            start: nextDay.addingTimeInterval(10 * 3600),
            end: nextDay.addingTimeInterval(12 * 3600),
            artists: ["Guest"],
            genres: ["Ambient"],
            blurb: "Ambient hours."
        )
        return (live, later, morning)
    }

    private static func render<V: View>(_ name: String, directory: URL, width: CGFloat, view: V) throws {
        try render(name, directory: directory, size: nil, width: width, view: view)
    }

    private static func render<V: View>(_ name: String, directory: URL, size: CGSize, view: V) throws {
        try render(name, directory: directory, size: size, width: size.width, view: view)
    }

    private static func render<V: View>(_ name: String, directory: URL, size: CGSize?, width: CGFloat, view: V) throws {
        let content = Group {
            if let size {
                view.frame(width: size.width, height: size.height)
            } else {
                view.frame(width: width).fixedSize(horizontal: false, vertical: true)
            }
        }
        .environment(\.releaseScreenshot, true)
        let host = NSHostingView(rootView: content)
        host.frame = NSRect(x: 0, y: 0, width: width, height: size?.height ?? 1600)
        host.layoutSubtreeIfNeeded()
        let height = size?.height ?? min(max(host.fittingSize.height, 120), 1600)
        host.frame = NSRect(x: 0, y: 0, width: width, height: height)
        let window = NSWindow(
            contentRect: host.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.contentView = host
        host.layoutSubtreeIfNeeded()

        let renderer = ImageRenderer(content: content)
        renderer.scale = 2
        renderer.isOpaque = true
        if let size {
            renderer.proposedSize = ProposedViewSize(width: size.width, height: size.height)
        } else {
            renderer.proposedSize = ProposedViewSize(width: width, height: height)
        }

        let url = directory.appendingPathComponent(name)
        if let cgImage = renderer.cgImage {
            try writePNG(cgImage, to: url)
        } else if let image = renderer.nsImage {
            try writePNG(image, to: url)
        } else {
            throw ScreenshotFailure("ImageRenderer produced no image for \(name)")
        }
        let bytes = (try FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
        if bytes < 800 {
            throw ScreenshotFailure("\(name) was only \(bytes) bytes")
        }
        print("\(name) \(bytes) bytes")
        window.orderOut(nil)
    }

    private static func writePNG(_ image: CGImage, to url: URL) throws {
        let rep = NSBitmapImageRep(cgImage: image)
        guard let data = rep.representation(using: .png, properties: [:]) else {
            throw ScreenshotFailure("Could not encode \(url.lastPathComponent)")
        }
        try data.write(to: url)
    }

    private static func writePNG(_ image: NSImage, to url: URL) throws {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let data = rep.representation(using: .png, properties: [:]) else {
            throw ScreenshotFailure("Could not encode \(url.lastPathComponent)")
        }
        try data.write(to: url)
    }
}

private struct ScreenshotFailure: Error, CustomStringConvertible {
    var description: String
    init(_ description: String) { self.description = description }
}
