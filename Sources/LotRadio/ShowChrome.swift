import AppKit
import LotRadioCore
import SwiftUI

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

    var body: some View {
        Button(action: open) {
            SpotifyGlyph()
                .frame(width: 12, height: 12)
        }
        .buttonStyle(.plain)
        .help("Find on Spotify")
        .contextMenu {
            Button("Find on Spotify", action: open)
        }
    }

    private func open() {
        switch kind {
        case .artist: SpotifyOpener.openArtist(query)
        case .genre: SpotifyOpener.openGenre(query)
        }
    }
}

struct ArtistLine: View {
    var artists: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(artists, id: \.self) { artist in
                HStack(spacing: 6) {
                    Text(artist)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.text)
                        .lineLimit(1)
                    SpotifyFindButton(kind: .artist, query: artist)
                }
                .contextMenu {
                    Button("Find on Spotify") { SpotifyOpener.openArtist(artist) }
                }
            }
        }
    }
}

struct GenrePills: View {
    var genres: [String]
    var accent: Color

    var body: some View {
        if genres.isEmpty {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(genres, id: \.self) { genre in
                        HStack(spacing: 4) {
                            Text(genre)
                                .font(.system(size: 10, weight: .semibold))
                            SpotifyFindButton(kind: .genre, query: genre)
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
                    ArtistLine(artists: show.artists)
                }
                GenrePills(genres: show.genres, accent: accent)
                if let blurb = show.blurb {
                    Text(blurb)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(2)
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
