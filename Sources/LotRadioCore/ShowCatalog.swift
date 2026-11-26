import Foundation

public enum AccentTheme: String, CaseIterable, Codable, Sendable {
    case lotYellow
    case ember
    case ocean
    case mint
    case violet
    case mono

    public var title: String {
        switch self {
        case .lotYellow: return "Lot Yellow"
        case .ember: return "Ember"
        case .ocean: return "Ocean"
        case .mint: return "Mint"
        case .violet: return "Violet"
        case .mono: return "Mono"
        }
    }
}

public enum MiniPlayerLayout: String, CaseIterable, Codable, Sendable {
    case video
    case videoInfo
    case compact

    public var title: String {
        switch self {
        case .video: return "Video"
        case .videoInfo: return "Video + Info"
        case .compact: return "Compact"
        }
    }

    public var locksSixteenByNine: Bool {
        self != .compact
    }
}

public enum SpotifyLookup: Sendable {
    public static func splitArtists(_ raw: String) -> [String] {
        var text = raw
        let words = [" b2b ", " B2B ", " x ", " X "]
        for word in words {
            text = text.replacingOccurrences(of: word, with: "\u{1F}")
        }
        text = text.replacingOccurrences(of: "&", with: "\u{1F}")
        text = text.replacingOccurrences(of: ",", with: "\u{1F}")
        var seen = Set<String>()
        var artists: [String] = []
        for part in text.split(separator: "\u{1F}") {
            let name = part.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let key = name.lowercased()
            if seen.insert(key).inserted {
                artists.append(name)
            }
        }
        return artists
    }

    public static func artistURL(name: String, appInstalled: Bool) -> URL {
        let encoded = percentEncode(name)
        if appInstalled {
            return URL(string: "spotify:search:\(encoded)")!
        }
        return URL(string: "https://open.spotify.com/search/\(encoded)/artists")!
    }

    public static func genreURL(_ genre: String, appInstalled: Bool) -> URL {
        let encoded = percentEncode("'\(genre)'")
        if appInstalled {
            return URL(string: "spotify:search:\(encoded)")!
        }
        return URL(string: "https://open.spotify.com/search/\(encoded)/playlists")!
    }

    private static func percentEncode(_ value: String) -> String {
        var allowed = CharacterSet.urlPathAllowed
        allowed.remove(charactersIn: "/?&=+#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }
}

public enum MediaSearch: Sendable {
    /// Artist or genre plus show title when we have one, otherwise " DJ".
    public static func contextualQuery(name: String, showTitle: String?) -> String {
        let title = showTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !title.isEmpty, title.caseInsensitiveCompare(name) != .orderedSame, !name.localizedCaseInsensitiveContains(title) {
            return "\(name) \(title)"
        }
        return "\(name) DJ"
    }

    public static func youtube(query: String) -> URL {
        URL(string: "https://www.youtube.com/results?search_query=\(queryEncode(query))")!
    }

    public static func soundcloud(query: String) -> URL {
        URL(string: "https://soundcloud.com/search?q=\(queryEncode(query))")!
    }

    public static func showPage(in description: String?, fields: [String]) -> URL? {
        let candidates = fields + urls(in: description ?? "")
        for raw in candidates {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: trimmed), url.scheme?.lowercased() == "https",
                  let host = url.host?.lowercased(), host.contains("thelotradio.com") else { continue }
            let path = url.path
            if path.isEmpty || path == "/" { continue }
            return url
        }
        return nil
    }

    public static func shareMessage(showTitle: String?, artists: [String]) -> String {
        let who = artists.joined(separator: ", ")
        switch (showTitle?.trimmingCharacters(in: .whitespacesAndNewlines), who.isEmpty) {
        case let (title?, false) where !title.isEmpty:
            return "\(who) — \(title) on The Lot Radio"
        case let (title?, true) where !title.isEmpty:
            return "\(title) on The Lot Radio"
        case (_, false):
            return "\(who) on The Lot Radio"
        default:
            return "The Lot Radio"
        }
    }

    public static func queryEncode(_ value: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#")
        return value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
    }

    private static func urls(in text: String) -> [String] {
        var found: [String] = []
        var start = text.startIndex
        while let range = text.range(of: "https://", range: start..<text.endIndex) {
            var end = range.lowerBound
            while end < text.endIndex, !text[end].isWhitespace, text[end] != "\"", text[end] != "<", text[end] != ")" {
                end = text.index(after: end)
            }
            found.append(String(text[range.lowerBound..<end]))
            start = end
        }
        return found
    }
}

public enum ShowDetails: Sendable {
    public static func artists(title: String, explicit: [String]) -> [String] {
        let source: String
        if !explicit.isEmpty {
            source = explicit.joined(separator: ", ")
        } else if let range = title.range(of: " with ", options: [.caseInsensitive, .backwards]) {
            source = String(title[range.upperBound...])
        } else if let range = title.range(of: " w/ ", options: [.caseInsensitive, .backwards]) {
            source = String(title[range.upperBound...])
        } else if title.contains("&") || title.lowercased().contains(" b2b ") || title.contains(" x ") {
            source = title
        } else if title == title.uppercased(), !title.contains(" ") {
            return []
        } else {
            source = title
        }
        return SpotifyLookup.splitArtists(source)
    }

    /// Genres only when the schedule names them. A trailing comma-separated line in the description counts; prose does not.
    public static func genres(description: String?, explicit: [String]) -> [String] {
        if !explicit.isEmpty {
            return unique(explicit.flatMap { SpotifyLookup.splitArtists($0) })
        }
        guard let description else { return [] }
        let plain = normalizedLines(stripHTML(description))
        var tags: [String] = []
        for rawLine in plain.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()
            if lower.contains("http") || lower.contains("www.") { continue }
            if line.count > 80 || line.contains(". ") || line.hasSuffix(".") { continue }
            let pieces = line.split(separator: ",").map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }.filter { !$0.isEmpty }
            guard pieces.count >= 2 else { continue }
            let short = pieces.allSatisfy { $0.count <= 32 && $0.split(separator: " ").count <= 4 }
            guard short else { continue }
            tags.append(contentsOf: pieces)
        }
        return unique(tags)
    }

    public static func blurb(from description: String?) -> String? {
        guard let description else { return nil }
        let plain = normalizedLines(stripHTML(description))
        var prose: [String] = []
        for rawLine in plain.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()
            if lower.contains("http") || lower.contains("www.") { continue }
            let pieces = line.split(separator: ",")
            if pieces.count >= 2, line.count <= 80, !line.contains(". ") { continue }
            prose.append(line)
        }
        let text = prose.joined(separator: " ")
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        if text.count <= 180 { return text }
        let end = text.index(text.startIndex, offsetBy: 177)
        return String(text[..<end]).trimmingCharacters(in: .whitespaces) + "…"
    }

    private static func normalizedLines(_ text: String) -> String {
        text.replacingOccurrences(of: "\\n", with: "\n")
    }

    private static func stripHTML(_ html: String) -> String {
        var text = html
            .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: .regularExpression)
            .replacingOccurrences(of: "</a>", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "&amp;", with: "&")
        text = text.replacingOccurrences(of: "&nbsp;", with: " ")
        return text
    }

    private static func unique(_ values: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for value in values {
            let key = value.lowercased()
            if seen.insert(key).inserted {
                result.append(value)
            }
        }
        return result
    }
}

public struct ShowDay: Equatable, Identifiable, Sendable {
    public var id: String
    public var startOfDay: Date
    public var shows: [Show]
}

public enum ScheduleBoard: Sendable {
    public static func days(in shows: [Show], calendar: Calendar = .current) -> [ShowDay] {
        var buckets: [Date: [Show]] = [:]
        for show in shows {
            let day = calendar.startOfDay(for: show.start)
            buckets[day, default: []].append(show)
        }
        return buckets.keys.sorted().map { day in
            let formatter = DateFormatter()
            formatter.calendar = calendar
            formatter.timeZone = calendar.timeZone
            formatter.dateFormat = "yyyy-MM-dd"
            let list = (buckets[day] ?? []).sorted { $0.start < $1.start }
            return ShowDay(id: formatter.string(from: day), startOfDay: day, shows: list)
        }
    }

    public static func nextShow(in shows: [Show], at date: Date) -> Show? {
        shows.filter { $0.start > date }.min { $0.start < $1.start }
    }

    public static func refreshDelay(shows: [Show], now: Date, maximum: TimeInterval = 600) -> TimeInterval {
        let boundaries = shows.flatMap { [$0.start, $0.end] }.filter { $0 > now }
        guard let next = boundaries.min() else { return maximum }
        return min(maximum, max(15, next.timeIntervalSince(now) + 1))
    }
}
