import Foundation

public struct StreamResolver: Sendable {
    public var client: any HTTPClient
    public var siteURL: URL
    public var fallbackURL: URL

    public init(
        client: any HTTPClient = URLSessionHTTPClient(),
        siteURL: URL = LotRadioDefaults.siteURL,
        fallbackURL: URL = LotRadioDefaults.fallbackStreamURL
    ) {
        self.client = client
        self.siteURL = siteURL
        self.fallbackURL = fallbackURL
    }

    /// Resolve the stream to play.
    /// Precedence: URL discovered on the official site, then the hardcoded fallback.
    public func resolve() async -> StreamResolution {
        do {
            let html = try await fetchString(siteURL, accept: "text/html,application/xhtml+xml")
            let liveURLs = SiteParsing.liveStreamURLs(in: html)
            let poster = SiteParsing.posterURL(in: html)
            guard let url = liveURLs.first else {
                return StreamResolution(
                    url: fallbackURL,
                    source: .fallback,
                    posterURL: poster,
                    discoveryError: "No live stream URL found on the official site"
                )
            }
            return StreamResolution(url: url, source: .discovered, posterURL: poster ?? LotRadioDefaults.fallbackPosterURL)
        } catch {
            return StreamResolution(
                url: fallbackURL,
                source: .fallback,
                posterURL: LotRadioDefaults.fallbackPosterURL,
                discoveryError: error.localizedDescription
            )
        }
    }

    public func videoRendition(for masterURL: URL) async -> URL? {
        guard let playlist = try? await fetchString(masterURL, accept: "application/vnd.apple.mpegurl,application/x-mpegURL,text/plain") else {
            return nil
        }
        return SiteParsing.videoVariantURL(in: playlist, relativeTo: masterURL)
    }

    public func fetchSchedule() async throws -> [Show] {
        let html = try await fetchString(siteURL, accept: "text/html,application/xhtml+xml")
        return SiteParsing.shows(in: html)
    }

    private func fetchString(_ url: URL, accept: String) async throws -> String {
        let (data, response) = try await client.data(from: url, headers: [
            "Accept": accept,
            "User-Agent": LotRadioDefaults.userAgent,
        ])
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw HTTPClientError.badStatus(http.statusCode)
        }
        guard let text = String(data: data, encoding: .utf8), !text.isEmpty else {
            throw HTTPClientError.emptyBody
        }
        return text
    }
}
