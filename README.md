# Lot Radio

An unofficial macOS menu-bar player for [The Lot Radio](https://www.thelotradio.com/). It is not affiliated with, endorsed by, or published by the station.

![Compact, the menu-bar player](docs/screenshots/0.3.7/compact.png)

The menu-bar window is Compact: audio only, with the show that is on now. Video opens in the Mini Player or in full screen.

## The three views

**Compact** is the default. It is a fixed 360-point bar: a live dot, the show name (it truncates, and the full name is the tooltip), play and pause, a volume slider at least 120 points wide, AirPlay, Mini Player, Full Screen, and •••. It does not show or decode video.

![Compact](docs/screenshots/0.3.7/compact.png)

**Mini Player** is a floating window on the Space you are already using. The picture stays 16:9, at least about 360×203, with the controls on a bar underneath. Drag the corner to resize. The size and position are remembered. The bar is the live dot, the show name, play and pause, volume, Full Screen, Close, and •••. Close hides the window and leaves the audio playing.

![Mini Player](docs/screenshots/0.3.7/mini-player.png)

**Full screen** is the picture. Move the pointer and a bar appears: exit, Mini Player, play and pause, volume, and •••. The bar fades out. With Reduce Motion on, it hides without a fade, and it stays up while a menu or the schedule is open. Leaving full screen or the Mini Player returns to Compact. Audio keeps playing. Those two video views share one picture layer.

![Full screen](docs/screenshots/0.3.7/fullscreen.png)

The Mini Player and full-screen stills above are from the screenshot run. That run does not play the live stream, so they show the “No video in this stream” placeholder.

## Features

- **Status.** The dot is green for Live, amber for Restream, and gray for Offline or while reconnecting. VoiceOver reads Live, Restream, Offline, or Reconnecting. A restream is the whole word “restream” anywhere in the show title, in any case.
- **Schedule.** Choose Schedule in the ••• menu. The day’s shows open in a panel, with the times on one line. The label follows the Mac’s time zone and shortens it: CST and CDT read “Times in CT”, and the same collapse applies to ET, MT, and PT. Close the panel with its X, or choose Schedule again. Audio keeps playing.
- **Theme.** Theme in the ••• menu lists Lot Yellow, Ember, Ocean, Mint, Violet, and Mono. The checkmark follows the one you pick.
- **Global shortcut.** ⌘⇧L opens or closes the Mini Player from anywhere. Global shortcut in the ••• menu turns that hotkey on or off. It is on by default.
- **AirPlay.** The AirPlay button is on the Compact bar.

Show in Dock, in the same menu, adds a Dock icon. It is off by default, so the app stays in the menu bar.

## Download

Download the latest release from [GitHub releases](https://github.com/claimwatsurs/lot-radio-mac/releases/latest). The app is unsigned. After you unzip it, clear quarantine and open it:

```bash
xattr -cr ~/Downloads/LotRadio.app && open ~/Downloads/LotRadio.app
```

## Requirements

macOS 14.0 or later. The packaged build is a universal binary (Apple Silicon and Intel) when CI produces it.

## Build from source

The player is on `feat/initial-macos-player`. `main` is only a starter.

```bash
git clone https://github.com/claimwatsurs/lot-radio-mac.git
cd lot-radio-mac
git checkout feat/initial-macos-player
swift test
swift build
bash Scripts/package-app.sh
open dist/LotRadio.app
```

`swift test` and `swift build` use Swift Package Manager. `Scripts/package-app.sh` has to run on a Mac. It builds `dist/LotRadio.app` and `dist/LotRadio.zip`.

## Tests

`swift test` runs the `LotRadioCore` unit tests: schedule parsing, the restream matcher, settings stored in UserDefaults, reconnect timing, and the mini-player size clamp.

The macOS CI job also builds the app, renders the stills in `docs/screenshots/0.3.7/`, and runs the UI tests in `UITests/`.

## Privacy

The app collects nothing. There is no account and no analytics. The only network requests are the station’s public homepage, to find the live stream and read the schedule, and the stream itself.

Logs stay on the Mac, under `~/Library/Logs/LotRadio/`. They are not uploaded.

## Contributing

Bug reports and suggestions go in [GitHub issues](https://github.com/claimwatsurs/lot-radio-mac/issues).

## License

This repository has no license file. All rights reserved.

## Changelog

Release notes are in [CHANGELOG.md](CHANGELOG.md).
