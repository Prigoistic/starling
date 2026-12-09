# Starling — design

Always-on now-playing display in the MacBook notch for Spotify and Apple Music.

## Scope (v1)
- Sources: Spotify and Apple Music via AppleScript, driven by their distributed notifications (`com.spotify.client.PlaybackStateChanged`, `com.apple.Music.playerInfo`). Position polled at 1 Hz only while expanded.
- Out: arbitrary audio sources (YouTube etc.), app-store site, settings window.

## Behaviour
- Nothing playing: notch looks stock; no visible UI.
- Compact (playing, not hovered): notch widens; album art left, 4 equalizer bars right, tinted with the art's dominant colour. Bars settle when paused.
- Expanded (hover): spring open to ~380×130 panel; art morphs (matched geometry) to large; title/artist (marquee when long); draggable scrubber with times; prev / play-pause / next with SF Symbol effects; gradient backdrop from art colours.
- Track change: art slides, glow colour crossfades.
- Screens without a notch: same UI as a pill at top-centre of the main screen.
- Automation permission denied: expanded panel explains how to enable it.

## Architecture
- `Player/` — `PlayerSource` protocol; `SpotifySource`, `MusicSource`; `NowPlaying` selects the active source (playing beats paused; most recent change wins) and publishes one state.
- `Notch/` — `NotchGeometry` (notch rect from `NSScreen.auxiliaryTopLeftArea/RightArea`, fallback pill), `NotchPanel` (borderless non-activating panel above the menu bar, all Spaces, full-screen auxiliary), `NotchView` (SwiftUI).
- `App/` — accessory app (`LSUIElement`), menu-bar item with Launch at login (`SMAppService`) and Quit.
- SwiftPM package, macOS 14+, universal binary.

## Distribution
- `scripts/build.sh`: release build → `Starling.app` → ad-hoc codesign → `Starling.dmg`.
- GitHub Actions: tag `v*` → build → GitHub Release with the dmg.
- Homebrew cask in a user tap; strips quarantine on install. Manual install: right-click → Open.

## Testing
- Unit: AppleScript output parsing, active-source selection, notch geometry math.
- Manual on real machine: compact, hover expand, controls, seek, track change, no-notch pill.

## Ambient effects (v0.2)
All effects draw on the timeline's 4pt cell lattice (3pt cell, 1pt gap), move by hopping between cells, and tick only while visible.
- Spill: collapsed + playing; ~every 2s a cell spawns at a wing's outer edge and hops outward 4–6 cells, fading. 8 Hz while any spore lives.
- Dissolve: on track change the old cover breaks into a coloured cell mosaic that falls away while the new cover's cells drop in; ~0.8s at 15 Hz.
- Ripple: on resume, a band of lit cells travels outward from the playhead through the timeline. Pausing freezes and dims the grid to ~50%.
- Idle life: nothing playing; notch grows ~20pt wings each running a dim 3×4 Game of Life at 2 Hz, reseeded when it dies or stalls.
- Control: menu toggle "Ambient effects" (default on, persisted). Policy: toggle off or Low Power Mode → all off; on battery → idle life off.
- Budget: collapsed+playing < 1.5% CPU, idle life < 1%, toggle off ≈ 0%.
