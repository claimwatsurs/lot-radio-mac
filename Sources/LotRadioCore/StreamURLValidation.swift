import Foundation

public enum StreamURLValidation: Sendable {
    /// Returns a validated http(s) URL, or nil if the string is empty/invalid.
    public static func validated(_ raw: String?) -> URL? {
        guard let raw else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        guard let url = URL(string: trimmed), let scheme = url.scheme?.lowercased() else {
            return nil
        }
        guard scheme == "https" || scheme == "http" else { return nil }
        guard url.host != nil else { return nil }
        return url
    }

    public static func isValid(_ raw: String?) -> Bool {
        validated(raw) != nil || (raw?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
    }
}
