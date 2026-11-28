import Foundation

/// The one ••• menu. Popover, mini player, and full screen all read this list.
public enum PlayerMenuModel: Sendable {
    public struct Item: Equatable, Identifiable, Sendable {
        public enum ID: String, Equatable, Sendable {
            case share
            case schedule
            case miniPlayer
            case theme
            case fullScreen
            case dock
            case shortcut
            case showInfo
            case website
            case about
            case quit
        }

        public var id: ID
        public var title: String
        public var section: String
        public var systemImage: String
        /// Native submenu. The menu does not navigate in place.
        public var opensSubmenu: Bool
    }

    public static func items() -> [Item] {
        [
            Item(id: .share, title: "Share", section: "Share", systemImage: "square.and.arrow.up", opensSubmenu: true),
            Item(id: .miniPlayer, title: "Mini Player", section: "Player", systemImage: "pip", opensSubmenu: false),
            Item(id: .fullScreen, title: "Full Screen", section: "Player", systemImage: "arrow.up.left.and.arrow.down.right", opensSubmenu: false),
            Item(id: .schedule, title: "Schedule", section: "Player", systemImage: "calendar", opensSubmenu: false),
            Item(id: .theme, title: "Theme", section: "Player", systemImage: "paintpalette", opensSubmenu: true),
            Item(id: .dock, title: "Show in Dock", section: "Player", systemImage: "dock.rectangle", opensSubmenu: false),
            Item(id: .shortcut, title: "Global shortcut", section: "Player", systemImage: "command", opensSubmenu: false),
            Item(id: .showInfo, title: "Show Info", section: "Lot Radio", systemImage: "info.circle", opensSubmenu: true),
            Item(id: .website, title: "Open thelotradio.com", section: "Lot Radio", systemImage: "safari", opensSubmenu: false),
            Item(id: .about, title: "About", section: "Lot Radio", systemImage: "questionmark.circle", opensSubmenu: true),
            Item(id: .quit, title: "Quit", section: "Quit", systemImage: "power", opensSubmenu: false),
        ]
    }

    public static func sections() -> [(name: String, items: [Item])] {
        var grouped: [(name: String, items: [Item])] = []
        for item in items() {
            if let index = grouped.firstIndex(where: { $0.name == item.section }) {
                grouped[index].items.append(item)
            } else {
                grouped.append((item.section, [item]))
            }
        }
        return grouped
    }

    /// Each surface only lists the player commands that change that surface.
    /// Full Screen is omitted while full screen is already open. Mini Player stays,
    /// because choosing it from the mini player closes that window.
    public static func items(for surface: Surface) -> [Item] {
        items().filter { item in
            if item.id == .fullScreen { return surface != .fullScreen }
            return true
        }
    }

    public enum Surface: String, Sendable {
        case main, mini, fullScreen
    }
}

public enum MiniPlayerClose: Sendable {
    public static let accessibilityLabel = "Close"

    public struct Outcome: Equatable, Sendable {
        public var windowVisible: Bool
        public var keepsPlayback: Bool
    }

    /// Hides the window and leaves playback as it was, the same as Cmd-Shift-L.
    public static func hide(wasPlaying: Bool) -> Outcome {
        Outcome(windowVisible: false, keepsPlayback: wasPlaying)
    }
}

public struct OnAirSwatch: Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public static let live = OnAirSwatch(red: 0.22, green: 0.78, blue: 0.38)
    public static let restream = OnAirSwatch(red: 0.93, green: 0.62, blue: 0.16)
    public static let offline = OnAirSwatch(red: 0.56, green: 0.56, blue: 0.58)

    public static func forStatus(_ status: OnAirStatus) -> OnAirSwatch {
        switch status {
        case .live: return .live
        case .restream: return .restream
        case .offline, .reconnecting: return .offline
        }
    }
}

public enum DockLockout: Sendable {
    public static let refusal = "The menu bar icon isn't visible, so the Dock icon has to stay. Otherwise there would be no way to open Lot Radio."

    public static func canTurnDockOff(menuBarIconOnScreen: Bool) -> Bool {
        menuBarIconOnScreen
    }
}

public enum FullScreenChromeTimer: Sendable {
    public static let hideAfter: TimeInterval = 2

    public static func isBarVisible(
        now: Date,
        lastActivity: Date,
        hovering: Bool,
        menuOpen: Bool,
        voiceOver: Bool
    ) -> Bool {
        if voiceOver || hovering || menuOpen { return true }
        return now.timeIntervalSince(lastActivity) < hideAfter
    }

    /// The bar stays up while the settings menu or the schedule panel is open.
    public static func holdsBar(scheduleOpen: Bool, settingsMenuOpen: Bool) -> Bool {
        scheduleOpen || settingsMenuOpen
    }

    public static func animatesFade(reduceMotion: Bool) -> Bool {
        !reduceMotion
    }
}

/// Which surface, if any, should decode and draw the picture. Audio keeps playing either way.
public struct VideoPresentation: Equatable, Sendable {
    public enum Surface: String, Equatable, Sendable {
        case main, mini, fullScreen
    }

    public var showsVideo: Bool
    public var miniVisible: Bool
    public var fullScreen: Bool

    public init(showsVideo: Bool = false, miniVisible: Bool = false, fullScreen: Bool = false) {
        self.showsVideo = showsVideo
        self.miniVisible = miniVisible
        self.fullScreen = fullScreen
    }

    /// The picture is only drawn in the mini player or full screen. The menu-bar window stays audio-only.
    public var owner: Surface? {
        if fullScreen { return .fullScreen }
        if miniVisible { return .mini }
        return nil
    }

    public var decodesVideo: Bool { owner != nil }
}

public enum MainWindowMetrics: Sendable {
    public static let width: Double = 360
    public static let titleBarHeight: Double = 36
    public static let videoHeight: Double = 236
    public static let videoWindowHeight: Double = 272
    public static let compactHeight: Double = 48

    public static func isSixteenByNine(width: Double, height: Double) -> Bool {
        guard height > 1 else { return false }
        let ratio = width / height
        return abs(ratio - (16.0 / 9.0)) < 0.08
    }
}

public enum MiniPlayerMetrics: Sendable {
    /// The picture is 16:9. 360×202.5 is the smallest picture. The bar sits under it.
    public static let minWidth: Double = 360
    public static let videoMinHeight: Double = 202.5
    public static let barHeight: Double = 44
    public static let minHeight: Double = 246.5
    public static let maxWidth: Double = 960
    public static let maxHeight: Double = 584

    public static func size(forWidth width: Double) -> (width: Double, height: Double) {
        let clamped = min(max(width, minWidth), maxWidth)
        return (clamped, clamped * 9.0 / 16.0 + barHeight)
    }

    public static func isSixteenByNine(width: Double, height: Double) -> Bool {
        guard height > 1 else { return false }
        let ratio = width / height
        return abs(ratio - (16.0 / 9.0)) < 0.08
    }
}

public enum OnAirStatus: Equatable, Sendable {
    case live
    case restream
    case offline
    case reconnecting

    public var title: String {
        switch self {
        case .live: return "LIVE"
        case .restream: return "RESTREAM"
        case .offline: return "Offline"
        case .reconnecting: return "Reconnecting…"
        }
    }

    public var subtitle: String {
        switch self {
        case .restream: return "Restream"
        case .offline: return "Offline"
        case .reconnecting: return "Reconnecting…"
        case .live: return "Live"
        }
    }

    /// "restream" as a whole word, anywhere in the title, in any case.
    public static func isRestreamTitle(_ title: String?) -> Bool {
        guard let title else { return false }
        return title.range(of: #"\brestream\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    public static func make(isPlaying: Bool, isReconnecting: Bool, showTitle: String?) -> OnAirStatus {
        if isReconnecting { return .reconnecting }
        guard isPlaying else { return .offline }
        return isRestreamTitle(showTitle) ? .restream : .live
    }
}

public struct ScheduleListing: Equatable, Identifiable, Sendable {
    public enum Role: String, Equatable, Sendable {
        case past
        case live
        case upNext
        case later
    }

    public var id: String { show.id }
    public var show: Show
    public var role: Role
}

public enum ScheduleBoardListing: Sendable {
    /// Today's shows in local time: a show that started yesterday and is still on is the live row.
    /// A single published slot, including a long RESTREAM, stays one row.
    public static func today(in shows: [Show], at now: Date, calendar: Calendar = .current) -> [ScheduleListing] {
        let start = calendar.startOfDay(for: now)
        guard let next = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let live = shows.first { $0.isOn(at: now) }
        let startedToday = shows.filter { show in
            show.start >= start && show.start < next && show.id != live?.id
        }.sorted { $0.start < $1.start }
        var ordered: [Show] = []
        if let live { ordered.append(live) }
        ordered.append(contentsOf: startedToday)
        var markedUpNext = false
        return ordered.map { show in
            if show.id == live?.id {
                return ScheduleListing(show: show, role: .live)
            }
            if show.end <= now {
                return ScheduleListing(show: show, role: .past)
            }
            if !markedUpNext {
                markedUpNext = true
                return ScheduleListing(show: show, role: .upNext)
            }
            return ScheduleListing(show: show, role: .later)
        }
    }

    /// "CST" and "CDT" both read as "CT". The same collapse applies to ET, MT, and PT.
    public static func shortZoneName(_ timeZone: TimeZone, at date: Date = Date()) -> String {
        let name = timeZone.abbreviation(for: date) ?? timeZone.identifier
        switch name {
        case "CST", "CDT": return "CT"
        case "EST", "EDT": return "ET"
        case "MST", "MDT": return "MT"
        case "PST", "PDT": return "PT"
        default: return name
        }
    }

    public static func timeZoneNote(_ timeZone: TimeZone = .current, at date: Date = Date()) -> String {
        "Times in \(shortZoneName(timeZone, at: date))"
    }
}
