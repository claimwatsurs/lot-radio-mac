import LotRadioCore
import SwiftUI

enum Theme {
    static let background = Color(red: 0.06, green: 0.06, blue: 0.07)
    static let elevated = Color(red: 0.11, green: 0.11, blue: 0.125)
    static let accent = Color(red: 0.93, green: 0.68, blue: 0.28)
    static let onAir = Color(red: 0.91, green: 0.27, blue: 0.27)
    static let good = Color(red: 0.38, green: 0.82, blue: 0.52)
    static let text = Color.white
    static let muted = Color(red: 0.68, green: 0.67, blue: 0.64)

    static func accentColor(for theme: AccentTheme) -> Color {
        switch theme {
        case .lotYellow: return Color(red: 0.93, green: 0.68, blue: 0.28)
        case .ember: return Color(red: 0.90, green: 0.32, blue: 0.24)
        case .ocean: return Color(red: 0.29, green: 0.56, blue: 0.89)
        case .mint: return Color(red: 0.30, green: 0.78, blue: 0.62)
        case .violet: return Color(red: 0.62, green: 0.45, blue: 0.90)
        case .mono: return Color(red: 0.86, green: 0.86, blue: 0.88)
        }
    }

    static func live(for theme: AccentTheme) -> Color {
        switch theme {
        case .mono: return Color(red: 0.95, green: 0.95, blue: 0.96)
        default: return onAir
        }
    }
}

private struct ReleaseScreenshotKey: EnvironmentKey {
    static let defaultValue = false
}

private struct RevealedLinkNameKey: EnvironmentKey {
    static let defaultValue: String? = nil
}

extension EnvironmentValues {
    /// ImageRenderer cannot draw AppKit menus, sliders, or player layers. Screenshots use SwiftUI stand-ins.
    var releaseScreenshot: Bool {
        get { self[ReleaseScreenshotKey.self] }
        set { self[ReleaseScreenshotKey.self] = newValue }
    }

    /// When set, that name's share button is drawn as if the row were hovered.
    var revealedLinkName: String? {
        get { self[RevealedLinkNameKey.self] }
        set { self[RevealedLinkNameKey.self] = newValue }
    }
}
