# Changelog

All notable changes to Lot Radio Player are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.0] - 2026-11-26

This build, after `f1f5b8d`. `CFBundleShortVersionString` is `0.3.0`.

### Added

- A Links menu on each artist and genre, in Info, the schedule, and the mini player. It opens a Spotify search, a YouTube search (`https://www.youtube.com/results?search_query=` plus the show title or " DJ"), a SoundCloud search, and the show page on thelotradio.com when the schedule includes one. Search URLs only, opened in the default browser.
- Share in the ••• menu, the Info tab, and the mini player hover bar. The system share picker sends the current show and artist with `https://www.thelotradio.com`, and includes Copy Link.
- Full-screen video from a button on the popover and the mini player, or a double-click on the video. Escape leaves it. The picture stays aspect-fit on black, the controls hide until the pointer is over them, and audio keeps playing.
- A Global shortcut ⌘⇧L toggle in the ••• menu, on by default. The Carbon hotkey stays global. If registration fails, the app logs it and keeps going.
- Show logs in the ••• menu. The Info description can expand with Show more and Show less.
- Release screenshots under `docs/screenshots/0.3.0/`, rendered in CI with `ImageRenderer` from sample show data.

### Changed

- A saved mini-player frame is restored only when most of it sits on a visible screen. Otherwise it is centered on the main screen. Display changes re-clamp it.
- Tab swipes change pages only on a clearly horizontal drag, so the schedule can still scroll vertically.
- The mini-player forward callback keeps a weak reference to the app and the model.

### Removed

- The custom stream URL and the audio-only preference. The resolver no longer reads them, and launch deletes `LotRadio.overrideStreamURL` and `LotRadio.preferAudioOnly`.

## [0.2.0] - 2026-11-26

`f1f5b8d`. Schedule, themes, mini-player layouts, and Spotify search.

### Added

- Now, Schedule, and Info tabs, with Command-1/2/3 and a horizontal swipe. Schedule rows are grouped by local day, with a LIVE badge and the current show scrolled into view.
- Six accent themes, chosen from the ••• menu and the mini player, and saved on this Mac.
- Mini-player layouts: Video, Video + Info, and Compact. Each layout remembers its own frame. Video layouts stay 16:9.
- Spotify search beside each artist and genre. Several artists in one credit are split. The Spotify app opens when it is installed.
- A picture-in-picture button on the video, a global Command-Shift-L shortcut, and a right-click or Option-click on the menu-bar icon to toggle the mini player without opening the popover.

### Fixed

- Accent themes and mini-player layouts are visible to the app target.

## [0.1.0] - 2026-11-26

`c580d27`. The first personal menu-bar player.

### Added

- A menu-bar app with no Dock icon that plays The Lot Radio HLS stream, discovered from the official site, with a built-in fallback.
- A dark popover with live video, play and pause, and a volume slider with mute. Arrow keys and M follow the same controls.
- A borderless floating mini player, 16:9, with hover controls, drag, and resize. Closing it does not stop the audio.
- Keep on top, including full-screen spaces. A pinned window that was still open at quit comes back on the next launch.
- Reconnect after a drop, stall recovery, and Now Playing controls. Quit shuts the player down.
- macOS CI that builds an unsigned universal app and uploads it as `LotRadio-unsigned`.

[0.3.0]: https://github.com/claimwatsurs/lot-radio-mac/compare/f1f5b8d...HEAD
[0.2.0]: https://github.com/claimwatsurs/lot-radio-mac/compare/c580d27...f1f5b8d
[0.1.0]: https://github.com/claimwatsurs/lot-radio-mac/commit/c580d27
