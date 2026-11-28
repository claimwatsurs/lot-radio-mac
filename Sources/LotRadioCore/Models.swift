import Foundation

/// Where a resolved stream URL came from.
public enum StreamSource: String, Equatable, Sendable {
    case discovered
    case fallback
}

public struct StreamResolution: Equatable, Sendable {
    public var url: URL
    public var source: StreamSource
    public var posterURL: URL?
    public var discoveryError: String?

    public init(url: URL, source: StreamSource, posterURL: URL? = nil, discoveryError: String? = nil) {
        self.url = url
        self.source = source
        self.posterURL = posterURL
        self.discoveryError = discoveryError
    }
}

public struct Show: Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var start: Date
    public var end: Date
    public var descriptionHTML: String?
    public var artists: [String]
    public var genres: [String]
    public var blurb: String?
    /// A thelotradio.com show page when the schedule actually includes one.
    public var pageURL: URL?

    public init(
        id: String,
        title: String,
        start: Date,
        end: Date,
        descriptionHTML: String? = nil,
        artists: [String] = [],
        genres: [String] = [],
        blurb: String? = nil,
        pageURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.descriptionHTML = descriptionHTML
        self.artists = artists
        self.genres = genres
        self.blurb = blurb
        self.pageURL = pageURL
    }

    public func isOn(at date: Date) -> Bool {
        date >= start && date < end
    }

    public var timeRangeLabel: String {
        let formatter = Show.timeFormatter
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }

    private static let timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = .current
        f.timeStyle = .short
        f.dateStyle = .none
        return f
    }()
}

public enum LotRadioDefaults {
    public static let siteURL = URL(string: "https://www.thelotradio.com/")!
    public static let calendarURL = URL(string: "https://www.thelotradio.com/calendar")!
    public static let fallbackStreamURL = URL(string: "https://live-test.thelotradio.com/live/vsource_video/index.m3u8")!
    public static let fallbackPosterURL = URL(string: "https://live-test.thelotradio.com/live/latest.png")!
    public static var userAgent: String {
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if version.isEmpty {
            return "LotRadioMac (personal listener)"
        }
        return "LotRadioMac/\(version) (personal listener)"
    }
    public static let logDirectoryName = "LotRadio"
}
