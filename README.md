# disdrometer

A lightweight macOS menu-bar app that adds a customizable rain overlay to your desktop. Built to be non-intrusive for ambient background visuals while you work.

## Features

* **Lives in the menu bar:** No Dock icon clutter. All controls are tucked away in the menu bar dropdown, and the icon shows at a glance whether it's raining, paused or off.
* **Multi-display support:** Covers every connected monitor.
* **Click-through overlays:** The rain windows ignore mouse events, so they never interfere with your actual work.
* **Layered, natural-looking rain:** Three depth layers for parallax, tapered streaks that stretch with speed, splashes on exposed window tops and along the bottom edge, optional wind gusts and lightning.
* **Rain sounds:** Optional recorded rain, wind and thunder, mixed live to match what's on screen.
* **Visible on any background:** An outlined drop style for light windows, picked automatically in Light Mode.
* **Stays out of your screenshots:** Hidden from screenshots, recordings and screen sharing by default.
* **Hardware-accelerated:** Uses `CAEmitterLayer`, with drop lifetimes sized to the screen so no time is spent on off-screen particles. Rain fades smoothly in and out.
* **Battery and accessibility aware:** Pauses automatically when the screen is locked or asleep, and optionally in Low Power Mode or when Reduce Motion is on.
* **Tweakable on the fly:** Adjust intensity, fall speed, wind angle, opacity, drop style and colour. Settings save automatically via `UserDefaults`.
* **Launch at login:** One toggle, via `SMAppService`.

## Requirements

* macOS 27.0+
* Xcode 27+ (Swift 5 language mode)
* Zero external dependencies.

## Installation

**Download the app:**
Grab the latest pre-built binary from the **Releases** page, unzip it, and drag `Disdrometer.app` to your `/Applications` folder.

**Build from source:**

```sh
git clone https://github.com/dylnfraser/disdrometer.git
cd disdrometer
open Disdrometer.xcodeproj
```

Once open in Xcode, select the **Disdrometer** scheme and hit `⌘R` to build and run.

To build via the command line:

```sh
xcodebuild -scheme Disdrometer -configuration Release -derivedDataPath build
# The app is written to ./build/Build/Products/Release/Disdrometer.app
```

To run the unit tests:

```sh
xcodebuild test -scheme Disdrometer -destination 'platform=macOS'
```

## Architecture

The project uses a lightweight MVVM approach, mixing SwiftUI for the menu-bar interface with Core Animation for the actual rain rendering.

```text
DisdrometerApp.swift   → Entry point and app delegate
StatusMenu.swift       → Native status icon, anchored popover and content sizing
MenuBarView.swift      → The SwiftUI dropdown (sliders, pickers, toggles, Reset/About/Quit)
RainController.swift   → Owns settings, pause logic, launch-at-login and the rain windows
SystemMonitor.swift    → Watches lock, display sleep, user switching, Low Power Mode, Reduce Motion
EffectsScheduler.swift → Times wind gusts and lightning, shared across displays
RainSound.swift        → Playback and fades
RainThunder.swift      → Independent thunder timing and playback
RainSoundPreferences.swift → Persisted muffle and thunder controls
RainAudioGraph.swift   → AVAudioEngine connections and recording layers
RainSoundBuffers.swift → Recording discovery and seamless loop decoding
SoundMix.swift         → Rain, wind and thunder levels derived from the visual settings
Sounds/                → The recordings (see below)
RainWindow.swift       → The borderless, click-through NSWindow (one per display)
RainView.swift         → Coordinates rain, window collisions, splashes and lightning
RainEmitter.swift      → Falling particles and live sprite updates
WindowSurfaces.swift   → Onscreen window metadata
WindowCollisions.swift → Exposed top/side surfaces and swept rain shadows
SurfaceSplashes.swift  → Window-anchored beads and spray, retained by window ID
SplashConfiguration.swift → Independent splash appearance, rate and surface selection
RainVisualPreferences.swift → Persisted rain visibility and splash controls
RainStyle.swift        → Drop styles, colours, blending, depth layers and the RainConfiguration snapshot
RainGeometry.swift     → Wind drift, particle directions and lifetimes
DropSprite.swift       → Procedural drop sprite rendering
RainConfiguration.swift → Visual defaults and slider ranges
```

## Settings

You can tweak the rain in real time from the menu bar. Hit **Reset** at any time to revert to the default look.

| Parameter | Range | What it does |
| --- | --- | --- |
| **Intensity** | 20–1800 drops/s | How heavily it's raining, per 1000 pt of screen width so every display looks equally dense |
| **Fall Speed** | 200–1600 pt/s | How fast the drops travel |
| **Wind Angle** | -30° to 30° | How far the rain slants left or right |
| **Opacity** | 10–100% | Visual transparency of the drops |
| **Drop Style** | Fine Mist, Long Streaks, Heavy Drops, Soft Blur, Crisp Drops | Shape, size and softness of each drop |
| **Color** | Ice, White, Aqua, Lavender, Amber | Drop tint |

**Effects**

| Setting | What it does |
| --- | --- |
| **Depth Layers** | Adds smaller, slower, dimmer distant rain behind the main drops |
| **Wind Gusts** | The wind angle sways gently over time |
| **Lightning** | Occasional dim double-flicker. Off by default and always disabled while Reduce Motion is on |
| **Blending** | Glow (best on dark backgrounds), Outlined (visible on light ones), or Auto (follows Light/Dark Mode) |

**Splashes**

Falling Rain can be switched off while splashes continue. Splash settings are independent of rain intensity, speed and opacity. Existing droplets follow their window when it moves; display borders don't emit spray, and the overlay fades softly at the screen edge.

| Setting | What it does |
| --- | --- |
| **Splashes** | Enables or hides all impact spray |
| **Splash Density** | 0–1800 impacts/s per 1000 points of rain-fed edge |
| **Droplet Size** | 0.25–2.5 times the normal bead and mist size |
| **Splash Opacity** | 0–100%, independent of falling rain |
| **Bounce** | 20–220 pt/s launch speed for splash droplets |
| **Window Tops** | Enables spray on exposed upper edges |
| **Vertical Sides** | Enables wind-driven spray on exposed window sides |
| **Desktop Bottom** | Optional bottom-edge impacts, off by default |

**Sound**

| Setting | What it does |
| --- | --- |
| **Rain & Wind Sounds** | Off by default. Intensity crossfades light, medium and heavy rain; faster rain sounds crisper; wind follows the angle and gusts; Splashes add close-up drops, Depth Layers a distant wash, and independent thunder rolls at intervals when Thunder is enabled |
| **Volume** | 0–100% |
| **Muffle** | 0–100%; progressively softens high frequencies across rain, wind and thunder |
| **Thunder** | Independent rolls every 12–30 seconds; also follows lightning when enabled |

**Options**

* **Launch at Login**
* **Hide from Screenshots & Sharing** (on by default)
* **Pause in Low Power Mode** (on by default)
* **Pause when Reduce Motion is on** (on by default)

## Sound recordings

Recordings go in `Disdrometer/Sounds/` (m4a, caf, wav, aiff or mp3). Clips don't need to be prepared as loops: the app blends each one's last two seconds into its start. 20–40 second clips are plenty, and keep memory use down.

| File | Used for |
| --- | --- |
| `rain-light`, `rain-medium`, `rain-heavy` | The rain bed, crossfaded by intensity. At least one is required; missing ones borrow the nearest |
| `rain-patter` | Close-up drops on a surface, for Splashes |
| `wind` | Wind, for the wind angle and gusts |
| `thunder…` | Any number of thunder clips, e.g. `thunder-1`, `thunder-2` |

Only use recordings you have the rights to ship.

### Credits

The bundled recordings are all [CC0](https://creativecommons.org/publicdomain/zero/1.0/) field recordings from Freesound, trimmed, levelled and encoded to AAC. Attribution isn't required, but thank you to:

| File | Source |
| --- | --- |
| `rain-light` | [Rain light 1 (rural)](https://freesound.org/people/jmbphilmes/sounds/200271/) by jmbphilmes |
| `rain-medium`, `rain-heavy` | [Rain heavy 1 (rural)](https://freesound.org/people/jmbphilmes/sounds/200270/) by jmbphilmes (its quieter opening and its peak) |
| `rain-patter` | [rain drops splatty on ground with leaves close](https://freesound.org/people/kyles/sounds/451150/) by kyles |
| `wind` | [Wind blowing in the bush on the top of Kitt Peak mountain](https://freesound.org/people/felix.blume/sounds/135193/) by felix.blume |
| `thunder-1` | [Heavy Thunder Strike - no Rain](https://freesound.org/people/BlueDelta/sounds/446753/) by BlueDelta |
| `thunder-2` | [Thunder Clap OWB KY](https://freesound.org/people/Dave%20Welsh/sounds/194364/) by Dave Welsh |
| `thunder-3` | [Thunderclap](https://freesound.org/people/Fission9/sounds/534023/) by Fission9 |
| `thunder-4` | [Distant rumbles](https://freesound.org/people/richwise/sounds/584946/) by richwise |
| `thunder-5` | [thunder 2](https://freesound.org/people/elmoustachio/sounds/476736/) by elmoustachio |

The rain recordings are mono; the bundled loops are stereo, built from two different stretches of each.

---
