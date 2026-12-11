<p align="center"><img src="docs/images/icon.png" width="128" alt="Starling icon"></p>

<h1 align="center">Starling</h1>

<p align="center">What's playing, in your Mac's notch.</p>

<p align="center"><img src="docs/images/player.png" width="640" alt="Starling's player open under the notch"></p>

Starling sits in the notch and shows what Spotify or Apple Music is playing. Hover to open the player: cover, title, a timeline you can drag, and playback controls. On a Mac without a notch, it draws a small pill at the top of the main display instead.

- **Collapsed**, the notch grows just enough to show the cover and a small cell equalizer.
- **Hovered**, it opens into the player. The timeline is a little cellular automaton: played time churns, the rest stays quiet, and pressing play sends a wave through it.
- **Nothing playing**, hovering shows the time, CPU and memory, and one-click buttons to start Spotify or Music where you left off.
- **Coding agents** (optional): with [Raphael](https://github.com/Prigoistic/Raphael) running, a second page lists your live Claude Code and Codex sessions, and the collapsed notch tells you when one needs you.
- **Search your agent history** (optional): press ⇧⌘Space or the search button on the open notch to search past Claude Code, Codex and Cursor sessions and notes through Raphael's `raphael` command. Return opens the result in Raphael.

<p align="center"><img src="docs/images/idle.png" width="640" alt="Starling's idle panel with the clock and system load"></p>

## Install

With Homebrew:

```sh
brew tap prigoistic/tap
brew trust --cask prigoistic/tap/starling
brew install --cask prigoistic/tap/starling
```

Homebrew 7 asks you to trust a cask from someone else's tap once before it installs it.

Or download `Starling.dmg` from the [latest release](https://github.com/Prigoistic/starling/releases/latest) and drag Starling to Applications. Starling isn't notarized yet, so macOS blocks the first launch: open System Settings → Privacy & Security and click **Open Anyway** next to Starling. (Homebrew installs skip this step.)

The first time it reads Spotify or Music, macOS asks whether Starling may control them. Allow it: Starling uses that permission to read the current track and send play, pause and skip. You can change it later in System Settings → Privacy & Security → Automation.

Starling runs from the menu bar (no Dock icon). The menu has Launch at Login, Ambient Effects and Quit Starling.

## Requirements

macOS 14 or later, Apple Silicon or Intel. Spotify or Apple Music.

## Build from source

Needs the Xcode command line tools.

```sh
./scripts/test.sh                  # unit tests and the design lint
./scripts/build.sh                 # dist/Starling.app and dist/Starling.dmg
open dist/Starling.app
```

Releases are built by GitHub Actions when a `v*` tag is pushed.

## Licence

MIT
