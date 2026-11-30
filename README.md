# Lot Radio for Mac

An unofficial macOS menu-bar player for [The Lot Radio](https://www.thelotradio.com), the independent live-streaming station in Brooklyn. Not affiliated with The Lot Radio.

> 🚧 The app is in active development on the `feat/initial-macos-player` branch (see Pull Request #1). It lands on `main` once it passes testing.

## What we built
- **Three views:** a compact audio-only bar in your menu bar (the default), a floating, resizable Mini Player for video, and Full screen with controls that fade away.
- **Live status at a glance:** green for Live, amber for Restream, gray for Offline.
- **Schedule:** what's on next, with times shown in Central Time.
- **Native Mac menu (•••):** Share, Schedule, Theme, Show in Dock, a global shortcut (⌘⇧L), Show Info, Open site, About, Quit.
- **AirPlay**, volume control, and settings that stick between launches.
- Built with Swift and SwiftUI. Automated unit and UI tests run on every change.

## Download
Grab the latest build from [Releases](../../releases). The app is unsigned, so after downloading run:

    xattr -cr ~/Downloads/LotRadio.app && open ~/Downloads/LotRadio.app

## Privacy
Lot Radio for Mac collects nothing: no accounts, no analytics, no tracking. It only fetches the stream and the public schedule.

## Repo rules
- `main` is protected. Every change goes through a pull request.
- PRs are **squash-merged**, one clean commit per change, and need the **Test and package (macOS)** check to pass.
- No force pushes or branch deletion on `main`. Merged branches are cleaned up automatically.
- Every release has notes in [Releases](../../releases) and in `CHANGELOG.md`.
- Found a bug or have an idea? [Open an issue](../../issues/new). Pull requests are welcome too.

## Build from source
Requires macOS and Xcode (Swift Package Manager):

    swift build
    swift test
