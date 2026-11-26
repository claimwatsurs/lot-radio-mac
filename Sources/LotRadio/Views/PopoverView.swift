import LotRadioCore
import SwiftUI
import AppKit

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.releaseScreenshot) private var releaseScreenshot
    @State private var pulse = false
    @State private var showAbout = false
    @State private var tab: PopoverTab
    @Namespace private var tabPill

    init(initialTab: PopoverTab = .now) {
        _tab = State(initialValue: initialTab)
    }

    private var accent: Color { Theme.accentColor(for: model.settings.accentTheme) }
    private var liveColorToken: Color { Theme.live(for: model.settings.accentTheme) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            tabPicker
            if tab == .now {
                videoPreview
                controls
            } else {
                videoThumbnail
                if tab == .schedule {
                    schedulePage
                } else {
                    ShowInfoBlock(
                        show: model.nowPlaying,
                        upcoming: ScheduleBoard.nextShow(in: model.schedule, at: Date()),
                        accent: accent
                    )
                }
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
        .onKeyPress(phases: .down) { press in
            guard press.modifiers.contains(.command) else { return .ignored }
            switch press.characters {
            case "1": select(.now)
            case "2": select(.schedule)
            case "3": select(.info)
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
            if showAbout {
                aboutSheet
            }
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(nsImage: MenuBarIcon.image(isPlaying: model.isPlaying))
                .renderingMode(.template)
                .frame(width: 16, height: 16)
                .foregroundStyle(liveColor)
            Circle()
                .fill(liveColor)
                .frame(width: 8, height: 8)
                .shadow(color: liveColor.opacity(0.9), radius: pulse && model.isPlaying ? 6 : 0)
                .animation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true), value: pulse)
                .padding(.top, 6)
                .onAppear { pulse = true }

            VStack(alignment: .leading, spacing: 2) {
                Text("THE LOT RADIO")
                    .font(.system(size: 10, weight: .semibold, design: .default))
                    .tracking(1.4)
                    .foregroundStyle(Theme.muted)
                Text(model.nowPlaying?.title ?? "Live stream")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                Text(model.nowPlaying.map(\.timeRangeLabel) ?? model.statusLine)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.muted)
            }
            Spacer(minLength: 0)
            overflowMenu
        }
        .animation(.easeInOut(duration: 0.25), value: model.nowPlaying?.id)
        .animation(.easeInOut(duration: 0.25), value: model.statusLine)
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
        VStack(alignment: .leading, spacing: 12) {
            let days = ScheduleBoard.days(in: model.schedule)
            if days.count <= 1 {
                Text(days.isEmpty ? "No schedule published." : "Only today is on the homepage.")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.muted)
            }
            ForEach(days) { day in
                Text(day.startOfDay.formatted(.dateTime.weekday(.wide).month().day()))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.muted)
                ForEach(day.shows) { show in
                    ScheduleRow(show: show, isLive: model.nowPlaying?.id == show.id, accent: accent)
                        .id(show.id)
                }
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

    private var liveColor: Color {
        switch model.playbackState {
        case .playing: return liveColorToken
        case .connecting, .reconnecting: return accent
        case .failed: return liveColorToken.opacity(0.45)
        default: return Theme.muted
        }
    }

    private var videoPreview: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.elevated)
            VideoSurface(player: model.player, gravity: .resizeAspect)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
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

    private func presentShare() {
        let message = MediaSearch.shareMessage(showTitle: model.nowPlaying?.title, artists: model.nowPlaying?.artists ?? [])
        SharePresenter.present(message: message) { reason in
            model.logger.event("share.fallback", metadata: ["reason": reason])
        }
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
            Button(action: model.togglePlayback) {
                Image(systemName: model.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 18, weight: .semibold))
                    .frame(width: 56, height: 56)
                    .foregroundStyle(Theme.background)
                    .background(accent, in: Circle())
                    .shadow(color: accent.opacity(0.35), radius: 10, y: 2)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isPlaying ? "Pause" : "Play")
            .scaleEffect(model.isPlaying ? 1.0 : 0.96)
            .animation(.spring(response: 0.28, dampingFraction: 0.72), value: model.isPlaying)
            .frame(maxWidth: .infinity)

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
                Text("\(Int((model.volume * 100).rounded()))%")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(Theme.muted)
                    .frame(width: 36, alignment: .trailing)
            }
        }
    }

    private var overflowMenu: some View {
        Group {
            if releaseScreenshot {
                overflowLabel
            } else {
                overflowItems
            }
        }
    }

    private var overflowLabel: some View {
        Text("•••")
            .font(.system(size: 16, weight: .bold))
            .foregroundStyle(Theme.muted)
            .frame(width: 28, height: 22)
            .contentShape(Rectangle())
            .accessibilityLabel("More")
    }

    private var overflowItems: some View {
        Menu {
            Button("Open Mini Player (Cmd-Shift-L)") {
                popOutToMiniPlayer()
            }
            Toggle("Global shortcut ⌘⇧L", isOn: Binding(
                get: { model.settings.globalShortcutEnabled },
                set: { model.setGlobalShortcutEnabled($0) }
            ))
            Toggle("Show in Dock", isOn: Binding(
                get: { model.settings.showsDockIcon },
                set: { model.setShowsDockIcon($0) }
            ))
            Button {
                model.setKeepMiniPlayerOnTop(!model.settings.keepMiniPlayerOnTop)
            } label: {
                Label(
                    "Keep on top",
                    systemImage: model.settings.keepMiniPlayerOnTop ? "pin.fill" : "pin"
                )
            }
            Menu("Theme") {
                ForEach(AccentTheme.allCases, id: \.self) { theme in
                    Button {
                        model.setAccent(theme)
                    } label: {
                        Label(theme.title, systemImage: model.settings.accentTheme == theme ? "checkmark.circle.fill" : "circle")
                    }
                }
            }
            Button("Open thelotradio.com") {
                NSWorkspace.shared.open(LotRadioCoreLink.site)
            }
            Button("About Lot Radio Player") {
                showAbout = true
            }
            Button("Share") {
                presentShare()
            }
            Button("Copy Link") {
                SharePresenter.copyStationLink()
            }
            Button("Show logs") {
                revealLogs()
            }
            Divider()
            Button("Quit") {
                model.shutdown()
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: .command)
        } label: {
            overflowLabel
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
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
    case now, schedule, info
    var id: String { rawValue }
    var title: String {
        switch self {
        case .now: return "Now"
        case .schedule: return "Schedule"
        case .info: return "Info"
        }
    }
}

struct ScheduleRow: View {
    var show: Show
    var isLive: Bool
    var accent: Color
    @State private var expanded = false

    var body: some View {
        Button {
            expanded.toggle()
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .firstTextBaseline) {
                    Text(show.timeRangeLabel)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(Theme.muted)
                    Spacer(minLength: 6)
                    if isLive {
                        Text("LIVE")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Theme.background)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(accent, in: Capsule())
                    }
                }
                Text(show.title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if !show.artists.isEmpty {
                    ArtistLine(artists: show.artists, showTitle: show.title, showPage: show.pageURL)
                }
                GenrePills(genres: show.genres, accent: accent, showTitle: show.title, showPage: show.pageURL)
                if expanded, let blurb = show.blurb {
                    Text(blurb)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.muted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }
}

enum LotRadioCoreLink {
    static let site = LotRadioDefaults.siteURL
    static let terms = URL(string: "https://www.thelotradio.com/terms-of-use")!
}

