import Foundation

/// Pure parsers for The Lot Radio website HTML and HLS master playlists.
/// Written from scratch against the public homepage HTML shape (live `src` entries
/// and a `schedule` array of `{id, summary, start, end}` objects).
public enum SiteParsing: Sendable {
    /// Live HLS URLs advertised by the official site, excluding archive episode recordings.
    /// Prefers the official master playlist (`/live/index.m3u8`) when present so AVPlayer can pick quality.
    public static func liveStreamURLs(in html: String) -> [URL] {
        let text = unescape(html)
        var seen = Set<String>()
        var live: [URL] = []
        for raw in httpURLs(in: text) {
            guard raw.lowercased().contains(".m3u8") else { continue }
            guard let url = URL(string: raw), url.host != nil else { continue }
            let path = url.path.lowercased()
            if path.contains("/episodes/") { continue }
            let host = url.host?.lowercased() ?? ""
            let isKnownHost = host.contains("thelotradio.com")
                || host.contains("lp-playback.studio")
                || host.contains("livepeer")
            let looksLive = path.contains("/live/") || isKnownHost
            guard looksLive else { continue }
            if seen.insert(url.absoluteString).inserted {
                live.append(url)
            }
        }
        return live.sorted { score($0) > score($1) }
    }

    public static func preferredLiveStreamURL(in html: String) -> URL? {
        liveStreamURLs(in: html).first
    }

    public static func posterURL(in html: String) -> URL? {
        let text = unescape(html)
        for raw in httpURLs(in: text) {
            let lower = raw.lowercased()
            guard lower.contains("latest.png") else { continue }
            guard let url = URL(string: raw) else { continue }
            if url.path.lowercased().contains("/episodes/") { continue }
            return url
        }
        return nil
    }

    /// Parse an HLS master playlist for a dedicated audio media URI.
    /// Highest-resolution video rendition in a master playlist. The master often defaults to audio.
    public static func videoVariantURL(in masterPlaylist: String, relativeTo base: URL) -> URL? {
        let lines = masterPlaylist.split(whereSeparator: \.isNewline).map(String.init)
        var bestHeight = -1
        var best: URL?
        var index = 0
        while index < lines.count {
            let line = lines[index]
            if line.hasPrefix("#EXT-X-STREAM-INF:"),
               let height = resolutionHeight(in: line) {
                var cursor = index + 1
                while cursor < lines.count {
                    let candidate = lines[cursor].trimmingCharacters(in: .whitespaces)
                    if candidate.isEmpty || candidate.hasPrefix("#") {
                        cursor += 1
                        continue
                    }
                    if let url = URL(string: candidate, relativeTo: base)?.absoluteURL, height > bestHeight {
                        bestHeight = height
                        best = url
                    }
                    break
                }
            }
            index += 1
        }
        return best
    }

    public static func audioVariantURL(in masterPlaylist: String, relativeTo base: URL) -> URL? {
        for line in masterPlaylist.split(whereSeparator: \.isNewline) {
            let s = String(line)
            guard s.hasPrefix("#EXT-X-MEDIA:"), s.contains("TYPE=AUDIO") else { continue }
            guard let uri = attribute(named: "URI", in: s) else { continue }
            return URL(string: uri, relativeTo: base)?.absoluteURL
        }
        return nil
    }

    public static func shows(in html: String) -> [Show] {
        let text = unescape(html)
        var result: [Show] = []
        var seen = Set<String>()
        for arrayData in jsonArrays(named: "schedule", in: text) {
            guard let items = try? JSONSerialization.jsonObject(with: arrayData) as? [[String: Any]] else {
                continue
            }
            for item in items {
                guard let show = show(from: item), seen.insert(show.id).inserted else { continue }
                result.append(show)
            }
        }
        return result.sorted { $0.start < $1.start }
    }

    public static func currentShow(in shows: [Show], at date: Date) -> Show? {
        shows.first { $0.isOn(at: date) }
    }

    // MARK: - Internals

    /// Walk the text and collect absolute http(s) URLs, stopping at common HTML/JSON delimiters.
    static func httpURLs(in text: String) -> [String] {
        var results: [String] = []
        let haystack = text.utf8
        let https = Array("https://".utf8)
        let http = Array("http://".utf8)
        let bytes = Array(haystack)
        var i = 0
        while i < bytes.count {
            if matches(bytes, at: i, token: https) || matches(bytes, at: i, token: http) {
                var j = i
                while j < bytes.count, isURLByte(bytes[j]) {
                    j += 1
                }
                if let s = String(bytes: bytes[i..<j], encoding: .utf8) {
                    results.append(s)
                }
                i = j
            } else {
                i += 1
            }
        }
        return results
    }

    private static func matches(_ bytes: [UInt8], at index: Int, token: [UInt8]) -> Bool {
        guard index + token.count <= bytes.count else { return false }
        for k in 0..<token.count where bytes[index + k] != token[k] {
            return false
        }
        return true
    }

    private static func isURLByte(_ b: UInt8) -> Bool {
        // Stop at quotes, backslash, whitespace, angle brackets, and common JSON wrappers.
        switch b {
        case UInt8(ascii: "\""), UInt8(ascii: "'"), UInt8(ascii: "\\"),
             UInt8(ascii: "<"), UInt8(ascii: ">"), UInt8(ascii: " "),
             UInt8(ascii: "\n"), UInt8(ascii: "\r"), UInt8(ascii: "\t"),
             UInt8(ascii: ")"), UInt8(ascii: "]"), UInt8(ascii: "}"):
            return false
        default:
            return b >= 0x21 && b <= 0x7E
        }
    }

    private static func score(_ url: URL) -> Int {
        let path = url.path.lowercased()
        var value = 0
        if path.hasSuffix("/live/index.m3u8") { value += 100 }
        if path.contains("/live/") { value += 20 }
        if url.host?.contains("thelotradio.com") == true { value += 10 }
        if path.contains("vsource_video") { value += 5 }
        return value
    }

    /// Peel one JavaScript string-escape layer.
    ///
    /// The official homepage embeds JSON inside a script payload, so quotes are
    /// written as `\"`. HTML attributes inside show descriptions are escaped one
    /// level further (`\\\"`). A global replacement of `\"` turns those attribute
    /// quotes into raw quotes and the schedule array no longer parses.
    /// Walking escapes left to right turns `\"` into `"` and `\\\"` into `\"`,
    /// which is what `JSONSerialization` expects. JSON escapes such as `\n` are
    /// left in place.
    static func unescape(_ html: String) -> String {
        var output = String()
        output.reserveCapacity(html.count)
        var index = html.startIndex
        while index < html.endIndex {
            let character = html[index]
            guard character == "\\" else {
                output.append(character)
                index = html.index(after: index)
                continue
            }
            let next = html.index(after: index)
            guard next < html.endIndex else {
                output.append(character)
                break
            }
            switch html[next] {
            case "\\":
                output.append("\\")
                index = html.index(after: next)
            case "\"":
                output.append("\"")
                index = html.index(after: next)
            case "/":
                output.append("/")
                index = html.index(after: next)
            case "u":
                let hexStart = html.index(after: next)
                if let hexEnd = html.index(hexStart, offsetBy: 4, limitedBy: html.endIndex),
                   let value = UInt32(html[hexStart..<hexEnd], radix: 16),
                   let scalar = Unicode.Scalar(value) {
                    output.append(Character(scalar))
                    index = hexEnd
                } else {
                    output.append(character)
                    index = next
                }
            default:
                output.append(character)
                index = next
            }
        }
        return output
    }

    private static func resolutionHeight(in line: String) -> Int? {
        guard let range = line.range(of: "RESOLUTION=") else { return nil }
        let token = line[range.upperBound...].prefix { $0 != "," && $0 != "\"" }
        return token.split(separator: "x").last.flatMap { Int($0) }
    }

    private static func attribute(named name: String, in line: String) -> String? {
        let pattern = "\(name)=\""
        guard let start = line.range(of: pattern) else { return nil }
        let rest = line[start.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        return String(rest[..<end])
    }

    private static func jsonArrays(named key: String, in text: String) -> [Data] {
        let needle = "\"\(key)\":["
        var arrays: [Data] = []
        var searchStart = text.startIndex
        while let found = text.range(of: needle, range: searchStart..<text.endIndex) {
            let arrayStart = text.index(found.upperBound, offsetBy: -1)
            if let json = extractJSONArray(from: text, startingAt: arrayStart) {
                arrays.append(json)
            }
            searchStart = found.upperBound
        }
        return arrays
    }

    private static func extractJSONArray(from text: String, startingAt start: String.Index) -> Data? {
        var depth = 0
        var inString = false
        var escape = false
        var i = start
        while i < text.endIndex {
            let ch = text[i]
            if inString {
                if escape {
                    escape = false
                } else if ch == "\\" {
                    escape = true
                } else if ch == "\"" {
                    inString = false
                }
            } else {
                if ch == "\"" {
                    inString = true
                } else if ch == "[" {
                    depth += 1
                } else if ch == "]" {
                    depth -= 1
                    if depth == 0 {
                        let slice = String(text[start...i])
                        return slice.data(using: .utf8)
                    }
                }
            }
            i = text.index(after: i)
        }
        return nil
    }

    private static func show(from item: [String: Any]) -> Show? {
        let id = (item["id"] as? String) ?? UUID().uuidString
        let title = (item["summary"] as? String) ?? (item["title"] as? String)
        guard let title, !title.isEmpty else { return nil }
        guard let startRaw = item["start"] as? String, let endRaw = item["end"] as? String else {
            return nil
        }
        guard let start = parseDate(startRaw), let end = parseDate(endRaw) else { return nil }
        let description = item["description"] as? String
        let explicitArtists = stringList(item["artists"]) + stringList(item["artist"])
        let explicitGenres = stringList(item["genres"]) + stringList(item["genre"]) + stringList(item["tags"])
        return Show(
            id: id,
            title: title,
            start: start,
            end: end,
            descriptionHTML: description,
            artists: ShowDetails.artists(title: title, explicit: explicitArtists),
            genres: ShowDetails.genres(description: description, explicit: explicitGenres),
            blurb: ShowDetails.blurb(from: description),
            pageURL: MediaSearch.showPage(in: description, fields: stringList(item["url"]) + stringList(item["href"]) + stringList(item["link"]) + stringList(item["page"]))
        )
    }

    private static func stringList(_ value: Any?) -> [String] {
        if let text = value as? String {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? [] : [trimmed]
        }
        if let list = value as? [String] {
            return list.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        if let list = value as? [Any] {
            return list.compactMap { $0 as? String }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        }
        return []
    }

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    private static let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f
    }()

    private static func parseDate(_ raw: String) -> Date? {
        if let d = isoFractional.date(from: raw) { return d }
        if let d = iso.date(from: raw) { return d }
        return nil
    }
}
