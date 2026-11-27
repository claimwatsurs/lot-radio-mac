import LotRadioCore
import SwiftUI
import AppKit

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.releaseScreenshot) private var releaseScreenshot
    @State private var showAbout = false
    @State private var tab: PopoverTab
    @State private var menuOpen: Bool
    @State private var menuPage: PlayerMenuPage
    @Namespace private var tabPill

    init(initialTab: PopoverTab = .now, forcedMenu: PlayerMenuPage? = nil) {
        _tab = State(initialValue: initialTab)
        _menuOpen = State(initialValue: forcedMenu != nil)
        _menuPage = State(initialValue: forcedMenu ?? .root)
    }

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            tabPicker
            quitKey
            if tab == .now {
                videoPreview
                controls
            } else {
                schedulePage
            }
        }
        .padding(16)
        .frame(width: 320)
        .background(Theme.background)
        .preferredColorScheme(.dark)
        .focusable()
        .onKeyPress(.upArrow) {
            model.adjustVolume(by: 0.1)
            return .handled
        }
        .onKeyPress(.downArrow) {
            model.adjustVolume(by: -0.1)
            return .handled
        }
        .onKeyPress(.space) {
            model.togglePlayback()
            return .handled
        }
        .onKeyPress(phases: .down) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            switch press.characters {
            case "1": select(.now)
            case "2": select(.schedule)
            default: return .ignored
            }
            return .handled
        }
        .simultaneousGesture(
            DragGesture(minimumDistance: 24).onEnded { value in
                guard let delta = TabSwipe.tabDelta(
                    width: value.translation.width,
                    height: value.translation.height
                ) else { return }
                stepTab(delta)
            }
        )
        .overlay {
            if menuOpen {
                menuLayer
            } else if showAbout {
                aboutSheet
            }
        }
    }

    private var menuLayer: some View {
        ZStack(alignment: .topTrailing) {
            Color.black.opacity(0.01)
                .onTapGesture { menuOpen = false }
            PlayerMenuPanel(page: $menuPage, onMiniPlayer: popOutToMiniPlayer, onClose: { menuOpen = false })
                .padding(.top, 36)
                .padding(.trailing, 8)
        }
    }

    private var headerStatus: OnAirStatus {
        let reconnecting: Bool
        if case .reconnecting = model.playbackState {
            reconnecting = true
        } else {
            reconnecting = false
        }
        return OnAirStatus.make(
            isPlaying: model.isPlaying,
            isReconnecting: reconnecting,
            showTitle: model.nowPlaying?.title
        )
    }

    private var header: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Theme.onAir)
                .frame(width: 8, height: 8)
                .accessibilityLabel(headerStatus.subtitle)
            Text("THE LOT RADIO")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.4)
                .foregroundStyle(Theme.muted)
            Spacer(minLength: 0)
            PlayerMenuButton(isOpen: $menuOpen)
        }
    }

    private var tabPicker: some View {
        HStack(spacing: 0) {
            ForEach(PopoverTab.allCases) { item in
                Button {
                    select(item)
                } label: {
                    Text(item.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(tab == item ? Theme.background : Theme.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background {
                            if tab == item {
                                Capsule()
                                    .fill(accent)
                                    .matchedGeometryEffect(id: "tab-pill", in: tabPill)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Theme.elevated, in: Capsule())
    }

    private var videoThumbnail: some View {
        videoPreview
            .frame(width: 148)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var schedulePage: some View {
        Group {
            if releaseScreenshot {
                scheduleList
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        scheduleList
                    }
                    .frame(maxHeight: 280)
                    .onAppear {
                        if let id = model.nowPlaying?.id {
                            proxy.scrollTo(id, anchor: .center)
                        }
                    }
                }
            }
        }
    }

    private var scheduleList: some View {
        let rows = ScheduleBoardListing.today(in: model.schedule, at: Date())
        return VStack(alignment: .leading, spacing: 8) {
            Text(ScheduleBoardListing.timeZoneNote())
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted)
            if let error = model.scheduleError, model.schedule.isEmpty {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.onAir)
            } else if rows.isEmpty {
                Text("No shows on the schedule right now.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            ForEach(rows) { row in
                ScheduleRow(show: row.show, role: row.role, accent: accent)
                    .id(row.id)
            }
        }
    }

    private func select(_ item: PopoverTab) {
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            tab = item
        }
    }

    private func stepTab(_ delta: Int) {
        let all = PopoverTab.allCases
        guard let index = all.firstIndex(of: tab) else { return }
        let next = min(max(index + delta, 0), all.count - 1)
        select(all[next])
    }

    private var videoPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.elevated)
            VideoSurface(player: model.player, gravity: .resizeAspect, showsPlaceholder: model.videoMissing)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            Button(action: model.togglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
        }
        .aspectRatio(16.0 / 9.0, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .overlay(alignment: .topTrailing) {
            Button(action: popOutToMiniPlayer) {
                Image(systemName: "pip.enter")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel("Open mini player")
            .help("Open the floating video player")
        }
        .onTapGesture(count: 2) {
            toggleFullScreen()
        }
        .overlay(alignment: .topLeading) {
            Button {
                toggleFullScreen()
            } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 26, height: 26)
                    .background(.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(8)
            .accessibilityLabel("Full screen")
        }
    }

    private func toggleFullScreen() {
        FullScreenPlayerController.shared.toggle(
            player: model.player,
            onTogglePlayback: { model.togglePlayback() },
            screen: NSApp.keyWindow?.screen
        )
    }

    private func revealLogs() {
        let url = FileEventLogger.defaultDirectory()
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        NSWorkspace.shared.open(url)
    }

    private func popOutToMiniPlayer() {
        model.showMiniPlayer()
        model.logger.event("miniPlayer.popOut")
        DispatchQueue.main.async {
            MenuBarExtraDismissal.close()
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                Button(action: model.toggleMuted) {
                    Image(systemName: model.settings.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(model.settings.isMuted ? "Unmute" : "Mute")
                .keyboardShortcut("m", modifiers: [])
                VolumeBar(
                    value: Binding(
                        get: { model.volume },
                        set: { model.setVolume($0) }
                    ),
                    accent: accent
                )
                AirPlayControl()
            }
        }
    }

    private var quitKey: some View {
        Button("Quit") {
            model.shutdown()
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q", modifiers: .command)
        .hidden()
    }

    private var aboutSheet: some View {
        ZStack {
            Color.black.opacity(0.55)
                .onTapGesture { showAbout = false }
            VStack(alignment: .leading, spacing: 12) {
                Text("About Lot Radio Player")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.text)
                Text("Version \(LotRadioVersion.marketing). A personal player for The Lot Radio. Nothing you do is collected or sent anywhere.")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(alignment: .leading, spacing: 6) {
                    Link("thelotradio.com", destination: LotRadioCoreLink.site)
                    Link("Terms of use", destination: LotRadioCoreLink.terms)
                }
                .font(.system(size: 12, weight: .medium))
                Button("Show logs") {
                    revealLogs()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundStyle(Theme.muted.opacity(0.8))
                .accessibilityLabel("Show logs")
                HStack {
                    Spacer()
                    Button("Done") { showAbout = false }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                }
            }
            .padding(16)
            .frame(maxWidth: 280)
            .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }
}

enum PopoverTab: String, CaseIterable, Identifiable {
    case now, schedule
    var id: String { rawValue }
    var title: String {
        switch self {
        case .now: return "Now"
        case .schedule: return "Schedule"
        }
    }
}

struct ScheduleRow: View {
    var show: Show
    var role: ScheduleListing.Role
    var accent: Color

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(show.timeRangeLabel)
            Text(show.title)
                .lineLimit(1)
            Spacer(minLength: 4)
            if role == .live {
                Text(OnAirStatus.isRestreamTitle(show.title) ? "RESTREAM" : "LIVE")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(Theme.background)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(accent, in: Capsule())
            } else if role == .upNext {
                Text("Up next")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Theme.muted)
            }
        }
        .font(.system(size: 13, weight: .medium).monospacedDigit())
        .foregroundStyle(role == .past ? Theme.muted.opacity(0.7) : Theme.text)
        .opacity(role == .past ? 0.45 : 1)
        .accessibilityLabel(scheduleRowLabel)
    }

    private var scheduleRowLabel: String {
        let badge: String
        if role == .live {
            badge = OnAirStatus.isRestreamTitle(show.title) ? ", RESTREAM" : ", LIVE"
        } else if role == .upNext {
            badge = ", Up next"
        } else {
            badge = ""
        }
        return "\(show.timeRangeLabel) \(show.title)\(badge)"
    }
}

enum LotRadioCoreLink {
    static let site = LotRadioDefaults.siteURL
    static let terms = URL(string: "https://www.thelotradio.com/terms-of-use")!
}

