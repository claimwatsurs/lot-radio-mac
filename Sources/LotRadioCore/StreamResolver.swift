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
    /// Precedence: valid user override > URL discovered on the official site > hardcoded fallback.
    public func resolve(override: String?, preferAudioOnly: Bool = false) async -> StreamResolution {
        if let url = StreamURLValidation.validated(override) {
            return StreamResolution(url: url, source: .userOverride, posterURL: nil)
        }

        do {
            let html = try await fetchString(siteURL, accept: "text/html,application/xhtml+xml")
            let liveURLs = SiteParsing.liveStreamURLs(in: html)
            let poster = SiteParsing.posterURL(in: html)
            guard var url = liveURLs.first else {
                return StreamResolution(
                    url: fallbackURL,
                    source: .fallback,
                    posterURL: poster,
                    discoveryError: "No live stream URL found on the official site"
                )
            }
            if preferAudioOnly, let audio = await audioVariant(for: url) {
                url = audio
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

    public func fetchSchedule() async throws -> [Show] {
        let html = try await fetchString(siteURL, accept: "text/html,application/xhtml+xml")
        return SiteParsing.shows(in: html)
    }

    private func audioVariant(for masterURL: URL) async -> URL? {
        guard let playlist = try? await fetchString(masterURL, accept: "application/vnd.apple.mpegurl,application/x-mpegURL,text/plain") else {
            return nil
        }
        return SiteParsing.audioVariantURL(in: playlist, relativeTo: masterURL)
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
