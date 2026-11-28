# Lot Radio Mac Player

A personal macOS menu-bar app for listening to [The Lot Radio](https://www.thelotradio.com/), the independent 24/7 station broadcasting from a shipping container in Greenpoint, Brooklyn.

Click the menu-bar icon to play or pause, adjust volume, and open a mini player window with live video. The window is a title bar and the picture. Schedule and the other settings live in the ••• menu. The app discovers the current stream address from the official website when it can, and it keeps all logs on your Mac.

This is a personal listener. It is not affiliated with, endorsed by, or published by The Lot Radio Inc. Use it only for your own listening, follow their [terms of use](https://www.thelotradio.com/terms-of-use), and consider supporting the station if you enjoy it.

## How to install and run

The app is **unsigned**. macOS Gatekeeper will warn you the first time. That is expected until a Developer ID certificate is added (not part of this first version, and it would cost money).

1. Download `LotRadio.zip` from the GitHub Actions artifact on the latest green workflow run (or from the pull request checks).
2. Unzip it, then move `LotRadio.app` to `/Applications` if you want.
3. **Right-click** the app, choose **Open**, and confirm. A regular double-click may be blocked on the first launch.
4. Look in the menu bar for the small broadcast icon (no title text). The Dock icon stays off unless you turn on Show in Dock. Click the menu-bar icon, then press play.

Requires **macOS 14** or later.

### Building from source (on a Mac)

```bash
git clone git@github.com:claimwatsurs/lot-radio-mac.git
cd lot-radio-mac
swift test
bash Scripts/package-app.sh
open dist/LotRadio.app
```

`Scripts/package-app.sh` must run on macOS. It tries to produce a universal (Apple Silicon + Intel) binary and falls back to the machine's native architecture if that fails.

### A one-line stopgap today

If you just want sound right now, and you already have Homebrew:

```bash
brew install mpv
mpv https://live-test.thelotradio.com/live/vsource_video/index.m3u8
```

Optional shell alias:

```bash
alias lot='mpv https://live-test.thelotradio.com/live/vsource_video/index.m3u8'
```

That URL sometimes changes, which is why the app tries to read the current one from the official site.

## What it does

- Lives in the menu bar (icon, no title). Show in Dock, in the ••• menu, can add a Dock icon.
- The menu-bar window is Compact, and it is the default. It is a fixed audio bar, 360 points wide: live dot, the show name (it truncates, with a tooltip), play, a volume slider at least 120 points wide, AirPlay, Mini Player, Full Screen, and •••. There is no video in that window. CI names the still `compact.png`.
- The mini player is a floating video window on the current Space. The picture stays 16:9, at least about 360×203, with the bar under it. Drag the corner to resize. The size and position are remembered. The bar is the live dot, the show name, play, volume, Full Screen, Close, and •••. Close hides the window and leaves the audio playing. The still is `mini-player.png`.
- Full screen is the picture. The bar (exit, Mini Player, play, volume, •••) fades unless Reduce Motion is on, and it stays up while a menu or Schedule is open. The still is `fullscreen.png`.
- Leaving the mini player or full screen returns to Compact. Audio keeps playing. One video layer moves to whichever of those two views is open.
- The live dot is green for Live, amber for Restream, and gray for Offline. VoiceOver reads that status. Restream matches the whole word, in any case.
- Schedule is a ••• item. It opens as a panel, times stay on one line, and the zone label reads "Times in CT" (or ET, MT, PT). Close it with the X or by choosing Schedule again.
- The ••• button is the same native menu in all three views: Share, Mini Player (⌘⇧L), Full Screen when it applies, Schedule, Theme, Show in Dock, Global shortcut, Show Info, the website, About, and Quit. There is no Layout item.
- Auto-discovers the livestream URL from https://www.thelotradio.com/. If that fails, it uses a built-in fallback.
- Shows the current program when the homepage includes a schedule.
- Reconnects automatically with backoff if the stream drops.
- Volume and mute stay in sync between the popover and the floating player, and are remembered on this Mac.
- Media keys / Now Playing on the Mac.
- Local event, error, and crash logs only. Nothing is sent to a server we control.

## Privacy and logging

**No data leaves your Mac** except the traffic needed to fetch the official homepage (to discover the stream and schedule) and to play the livestream itself. There is no analytics SDK, no account, no crash-reporting service, and no telemetry.

Logs are written to:

```
~/Library/Logs/LotRadio/events-YYYY-MM-DD.log
~/Library/Logs/LotRadio/errors-YYYY-MM-DD.log
~/Library/Logs/LotRadio/crash-YYYY-MM-DD.log
```

Errors and crashes include a stack trace so we can debug later. Logs stay in `~/Library/Logs/LotRadio`.

## Stack (and why)

**Swift + SwiftUI + AVKit/AVPlayer**, with a small testable core library (`LotRadioCore`) and zero third-party dependencies.

In plain English: macOS already knows how to play HLS livestreams (the `.m3u8` playlists the station uses). AVPlayer is that built-in player. Using it means we do not have to install `mpv` or ship a large web engine like Electron. SwiftUI is the modern way to draw the menu-bar popover and settings. The playback, discovery, and retry rules live in a separate library so they can be unit-tested without launching the app.

Other options we considered:

| Approach | Why we did not lead with it |
| --- | --- |
| Electron or a TypeScript desktop shell | Heavy, harder to make a true menu-bar agent, and we would re-implement HLS in a browser view. |
| Tauri + TypeScript | Lighter than Electron, but still not native HLS the way AVPlayer is, and more moving parts. |
| Python + mpv | Fine as a personal alias, but a weaker Mac citizen (no native menu bar, extra installs, weaker video window). |

The Linux box used to develop this cannot compile a Mac app, so CI on a GitHub-hosted `macos-latest` runner builds, tests, and uploads the unsigned `.app` zip. That uses standard included Actions minutes (macOS minutes are billed at a higher multiplier on the free plan). No paid runners or paid GitHub features are enabled.

## Key decisions

- **Original implementation.** This project was written from scratch for Carlos. We looked at a colleague's shared Mac build only as a static, non-executed reference for the *experience* (menu-bar icon with no title, a mini video player, discover-or-fallback stream URL). We did **not** copy any of that project's code, assets, icons, strings, resource files, bundle identifier, or user-defaults keys. Icons in this repo were drawn here. Settings keys, copy, and architecture are our own.
- **LSUIElement / accessory app.** The app is a background agent, so it stays out of the Dock unless Show in Dock is on, and it leaves more room in the menu bar.
- **Discover, then fall back.** The official site currently publishes the live playlist (including as `og:video` and in the page's live-player configuration), often `https://live-test.thelotradio.com/live/index.m3u8`. That master playlist can include 1080p, 480p, and a dedicated audio track; AVPlayer can choose. The hardcoded fallback is `https://live-test.thelotradio.com/live/vsource_video/index.m3u8` because the live path has changed before.
- **Personal use only.** The station's terms allow lawful personal use of the livestream and ask you not to copy, distribute, or publicly display their content without permission, and not to overload their servers. This app is a private listener, not a redistributed stream or a public product listing.
- **Unsigned on purpose for v0.1.** Signing and notarizing requires a paid Apple Developer account. First launch is right-click → Open.
- **Local logs, no third-party SDKs.** Observability is required, but privacy is the default.

## How it works under the hood

1. On play, `StreamResolver` downloads the official homepage and scans it for live `.m3u8` addresses, ignoring archived episode recordings. If nothing usable is found, or the site cannot be reached, it uses the fallback URL. There is no custom stream URL and no audio-only switch. Any old `LotRadio.overrideStreamURL` or `LotRadio.preferAudioOnly` values are deleted on launch.
2. It also reads the `schedule` objects on that page (show name plus start and end times) and picks the show that contains "now."
3. `AVPlayer` plays the HLS URL. Compact does not decode or show video. The mini player and full screen share one video layer, and it is reattached on every move between them.
4. If playback fails or stalls, `ReconnectPolicy` waits 1s, 2s, 4s, … up to 30s, and tries again, re-resolving the URL in case it changed. After eight attempts it surfaces an error and stops.
5. Every important step is appended to a local log file.

## Tests and CI

Unit tests cover site parsing (including escaped homepage JSON), https show-page links, discovery vs fallback, reconnect backoff, settings storage, mini-player frame clamping, and local file logging.

CI is [`.github/workflows/ci.yml`](https://github.com/claimwatsurs/lot-radio-mac/blob/feat/initial-macos-player/.github/workflows/ci.yml). It runs `swift test` on the included `macos-latest` runner, renders stills including `compact.png`, `mini-player.png`, and `fullscreen.png`, packages the unsigned app, and uploads a `LotRadio-unsigned` artifact. The repository stays private. No paid GitHub runners or billing features are used.

## Security review (v0.1)

- Zero third-party Swift packages.
- No secrets, API keys, or tokens in the repo or the app.
- Playback uses the stream discovered on the official site, or the built-in https fallback. Saved custom-URL and audio-only preferences are removed on launch.
- The app is not sandboxed in this version so it can write logs under `~/Library/Logs/LotRadio` and open the official site; it does not request camera, microphone, location, or keychain access.
- No persistence as a login item is installed automatically.
- Stream discovery only talks to the official site and then to the published playlist host.

## Project layout

```
Package.swift                 Swift package (library + app + tests)
Sources/LotRadioCore/         Testable discovery, settings, logging, reconnect
Sources/LotRadio/             macOS menu-bar app (SwiftUI + AVPlayer)
Tests/LotRadioCoreTests/      Unit tests and fixtures
Scripts/package-app.sh        Builds the .app and zip on macOS
.github/workflows/ci.yml      Test, package, upload artifact
```

## What's still manual

- Run it on a Mac and complete the first-launch Gatekeeper step.
- A signed, notarized build if we ever want double-click install without the right-click workaround.
- Independent QA has not run yet.
