# MOLLYrics

<img src="molly.png" alt="Molly" width="200" align="right" />

A floating lyrics overlay for macOS, named after Molly the cat. 🐱

Displays real-time synced lyrics for whatever is playing in Apple Music or Spotify — karaoke-style, always on top, on every desktop.

![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue) ![Swift](https://img.shields.io/badge/Swift-5.9-orange)

---

## Features

- **Floating overlay** — stays above all windows including fullscreen apps
- **All Spaces** — follows you across every virtual desktop automatically
- **Synced lyrics** — timestamps from [LRCLib](https://lrclib.net), highlighted line by line as the song plays
- **Apple Music + Spotify** — detects whichever is playing; last-active-wins if both are open
- **Responsive sync** — position extrapolated at 100ms intervals, corrected by AppleScript every 1.5s
- **Disk cache** — lyrics stored in `~/Library/Caches/com.mollyrics/` so repeated songs skip the network
- **Menu bar** — scrolling marquee of the current track; click to open settings
- **Adapts to dark/light mode** — uses system appearance automatically
- **Resizable** — drag the corner handle to resize the overlay

---

## Requirements

- macOS 13 Ventura or later
- Apple Music and/or Spotify installed
- Xcode 15+ (to build)

---

## Building

```bash
# Install xcodegen if you don't have it
brew install xcodegen

# Generate the Xcode project
xcodegen generate

# Build
xcodebuild -project MOLLYrics.xcodeproj -scheme MOLLYrics -configuration Release build
```

Or open `MOLLYrics.xcodeproj` in Xcode and hit Run.

On first launch macOS will ask for permission to control Apple Music and/or Spotify via AppleScript — click **Allow**.

---

## Usage

- The app lives in the **menu bar** — no Dock icon
- The floating lyrics panel appears at the bottom-center of your screen on first launch
- **Drag** the panel anywhere to reposition it across your screen (position is saved)
- **Drag the corner handle** (↗ bottom-right) to resize the panel
- **Click the menu bar** to open settings

### Settings

| Setting | Description |
|---|---|
| Show Overlay | Toggle the lyrics panel on/off |
| Background Opacity | How opaque the frosted glass background is (20–100%) |
| Font Size | Lyrics text size (12–28pt) |
| Clear Lyrics Cache | Remove cached lyrics; shows current cache size |
| Quit | Exit MOLLYrics |

---

## How It Works

```
Apple Music / Spotify
       │
       ├─ Distributed notification (track change / play / pause)
       │        └─► Monitor detects new song
       │                  └─► LRCLib API: exact match, then duration-verified fallback
       │                            └─► Parse LRC timestamps → [LyricLine]
       │
       └─ AppleScript (every 1.5s) → playback position
                └─► Local extrapolation at 100ms intervals
                          └─► Active line index → OverlayView re-renders
```

**Lyric source priority:**
1. Exact match via `GET /api/get?track_name=…&artist_name=…&album_name=…&duration=…`
2. Search fallback via `GET /api/search?q=…` — only accepted if duration matches within ±2 seconds
3. "No lyrics found" if neither returns a result with synced lyrics

---

## Project Structure

```
MOLLYrics/
├── MOLLYricsApp.swift           # @main entry point
├── AppDelegate.swift            # NSApplicationDelegate, wires everything together
├── Models.swift                 # LyricLine, NowPlayingInfo, CacheInfo
├── AppleMusicMonitor.swift      # Apple Music notifications + AppleScript polling
├── SpotifyMonitor.swift         # Spotify notifications + AppleScript polling
├── LyricsViewModel.swift        # Combines both monitors, drives the UI
├── LRCLibService.swift          # LRCLib API + disk cache
├── LyricsParser.swift           # LRC timestamp parser
├── LyricsSyncEngine.swift       # Maps playback position → active line index
├── OverlayWindowController.swift # Floating NSPanel setup + resize logic
├── OverlayView.swift            # SwiftUI lyrics overlay + resize handle
├── MenuBarController.swift      # NSStatusItem + scrolling marquee
└── SettingsView.swift           # Settings popover
```

---

## Caveats

- Lyrics availability depends on [LRCLib](https://lrclib.net) — community-sourced, coverage varies
- Unsynced (plain) lyrics are not displayed — only timestamped LRC format is supported
- Spotify support uses the AppleScript bridge; behavior may change with Spotify app updates
- The overlay shows on one physical screen at a time; drag it to move between monitors
