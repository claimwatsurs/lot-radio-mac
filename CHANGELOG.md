# Changelog

All notable changes to Lot Radio Player are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3.7] - 2026-11-28

### Changed

- Three views. Compact is the menu-bar window and the default: a fixed 360-point audio bar with the live dot, the show name (it truncates), play, a volume slider at least 120 points wide, AirPlay, Mini Player, Full Screen, and •••. It does not show or decode video.
- The mini player is a floating 16:9 video window on the current Space. The picture is at least about 360×203, and the bar sits under it. Dragging below that minimum clamps. The size and position are remembered. The bar is the dot, the show name, play, volume, Full Screen, Close, and •••. Close hides the window and leaves the audio playing. There is no second restream badge.
- Full screen is the picture. Its bar is exit, Mini Player, play, volume, and •••. It fades, unless Reduce Motion is on, and it stays up while a menu or Schedule is open.
- Leaving the mini player or full screen returns to Compact. One video layer is reattached on every transition.
- The ••• menu is the same native menu in all three views. Full Screen is hidden while you are already in full screen. Theme is the label, not Themes. Layout and Show video are gone. About stays a submenu because it contains the version and Show logs.

### Fixed

- The full-screen bar stays up while the ••• menu is open and while Schedule is open.
- A white focus ring no longer flashes on play and pause.
- Closing the mini player from its own menu does not flash a black screen.

Stills: `compact.png`, `mini-player.png`, and `fullscreen.png`.

## [0.3.6] - 2026-11-28

### Changed

- The main window is a title bar and the video. Now and Schedule tabs are gone. AirPlay sits in the title bar. Volume, full screen, and the mini player are overlays that fade when the pointer leaves. Reduce Motion hides them without a fade.
- Schedule is a ••• item. It slides over the video and closes with its X or by choosing Schedule again. Audio keeps playing. The time-zone label reads "Times in CT", not "CST".
- The ••• button opens a native menu in the main window and the mini player. Theme, Layout, Show Info, and Share are submenus. A choice applies and the menu closes. Esc or a click outside dismisses it.
- The live dot is green for Live, amber for Restream, and gray for Offline.

### Fixed

- Theme checkmarks follow the selected theme. Show in Dock and the global shortcut show on or off and toggle on every click. Settings still persist in UserDefaults.
- The mini player opens on the current Space. Closing it from its own menu does not leave a black screen.

Screenshots and the UI-test recording are uploaded by CI.

## [0.3.5] - 2026-11-27

### Fixed

- The full-screen bar hides after about two seconds when the pointer is still over the picture. Hover on the bar, or moving the pointer, brings it back. Reduce Motion still hides it, without a fade.
- A show titled "Staff Picks Restream" is a restream, not LIVE. The word "restream" matches anywhere in the title, as a whole word, in any case.
- A stored "keep on top" value no longer reopens the mini player. The window is a normal, activating window.

### Added

- The mini player bar has a Close button. It hides the window and leaves the audio playing, the same as Cmd-Shift-L. VoiceOver calls it Close.

### Changed

- The menu-bar live dot's VoiceOver label follows the status: Live, Restream, or Offline.

Screenshots are in `docs/screenshots/0.3.5/`.

## [0.3.4] - 2026-11-27

### Changed

- One ••• menu, the same in the popover, mini player, and full screen. Share, copy link, theme, layout, dock, shortcut, show info, the website, about, and quit live there. Pin and Keep on top are gone.
- The popover is Now and Schedule. The live dot sits next to THE LOT RADIO. Now puts play, AirPlay, and volume on the video card. Schedule is the day's list in local time.
- The mini player is a normal window: 16:9 video, a status line, and a bottom bar with full screen, play, volume, AirPlay, and the menu.
- Full screen letterboxes the picture and fades a bottom bar after about two seconds.
- One video layer is shared, and a master playlist that starts on audio is switched to the video rendition. If there is still no picture, the player shows "No video in this stream".
- Turning the Dock icon off is refused while the menu-bar icon is hidden.

The schedule is read from the `schedule` array embedded in the public homepage at thelotradio.com (`id`, `summary`, `start`, `end`). A single RESTREAM such as 9:00 AM–11:00 PM is one object in that array.

Screenshots are in `docs/screenshots/0.3.4/`.

## [0.3.3] - 2026-11-26

### Fixed

- If the menu-bar icon is hidden behind the notch or in the overflow, launch opens the floating player so the app is visible.
- Opening Lot Radio again while it is already running shows the player window.
- The first launch opens the player and explains that the icon lives in the menu bar, with Cmd-Shift-L and reopening the app as the way back.
- Cmd-Shift-L is registered at launch, on by default, even when the menu-bar icon is not on screen.

### Added

- Show in Dock, in the ••• menu, switches the app between the menu bar and a Dock icon.

## [0.3.2] - 2026-11-26

### Changed

- The name share button stays hidden until the pointer is on that row, the button has keyboard focus, or its menu is open. The row and genre pill also have the same choices on a right-click, and VoiceOver can open them.
- The compact mini player's full-screen button shows when it has keyboard focus. A right-click on the mini player includes Full Screen.

### Fixed

- A playback test no longer warns about an unused variable.

Screenshots for the views that changed are in `docs/screenshots/0.3.2/`.

## [0.3.1] - 2026-11-26

### Changed

- Each artist and genre has one share button, `square.and.arrow.up`, shown only while the pointer is on that row or pill. The menu is Spotify, YouTube, SoundCloud, the Lot Radio show page when the schedule has one, and Copy name.
- Full screen opens on the screen that is already showing the video, covers the menu bar, and hides the mini player until you leave. Escape leaves full screen only while that window is key.
- If Share has no window to attach to, it uses the menu-bar icon or copies the station link, and writes that to the local log.
- A mini-player frame that has to move is centered on the screen that already holds the largest part of it.
- The compact mini player has a full-screen control on hover.
- The request user agent uses `CFBundleShortVersionString`.

### Removed

- The separate green Spotify buttons next to names.
- The unused stream-URL checker and the audio-only recovery hook.

Screenshots for this release are in `docs/screenshots/0.3.1/`.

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

[0.3.7]: https://github.com/claimwatsurs/lot-radio-mac/compare/60fafe5...HEAD
[0.3.6]: https://github.com/claimwatsurs/lot-radio-mac/compare/38a7b75...60fafe5
[0.3.5]: https://github.com/claimwatsurs/lot-radio-mac/compare/7bff645...38a7b75
[0.3.4]: https://github.com/claimwatsurs/lot-radio-mac/compare/ce6045a...7bff645
[0.3.3]: https://github.com/claimwatsurs/lot-radio-mac/compare/4562504...ce6045a
[0.3.2]: https://github.com/claimwatsurs/lot-radio-mac/compare/a6b3273...4562504
[0.3.1]: https://github.com/claimwatsurs/lot-radio-mac/compare/1ffd9dd...a6b3273
[0.3.0]: https://github.com/claimwatsurs/lot-radio-mac/compare/f1f5b8d...1ffd9dd
[0.2.0]: https://github.com/claimwatsurs/lot-radio-mac/compare/c580d27...f1f5b8d
[0.1.0]: https://github.com/claimwatsurs/lot-radio-mac/commit/c580d27
