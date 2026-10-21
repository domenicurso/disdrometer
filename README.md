# disdrometer

A lightweight macOS menu-bar app that adds a customizable rain overlay to your desktop. Built to be non-intrusive for ambient background visuals while you work.

## Features

* **Lives in the menu bar:** No Dock icon clutter. All controls are tucked away in the menu bar dropdown, and the icon shows at a glance whether it's raining, paused or off.
* **Multi-display support:** Covers every connected monitor, with a per-display switch when more than one is attached.
* **Click-through overlays:** The rain windows ignore mouse events, so they never interfere with your actual work.
* **Above windows or desktop only:** Rain over everything, or just over the wallpaper, behind your apps.
* **Layered, natural-looking rain:** Three depth layers for parallax, tapered streaks that stretch with speed, splashes along the bottom edge, optional wind gusts and lightning.
* **Visible on any background:** An outlined drop style for light windows, picked automatically in Light Mode.
* **Stays out of your screenshots:** Hidden from screenshots, recordings and screen sharing by default.
* **Hardware-accelerated:** Uses `CAEmitterLayer`, with drop lifetimes sized to the screen so no time is spent on off-screen particles. Rain fades smoothly in and out.
* **Battery and accessibility aware:** Pauses automatically when the screen is locked or asleep, and optionally in Low Power Mode or when Reduce Motion is on.
* **Tweakable on the fly:** Adjust intensity, fall speed, wind angle, opacity, drop style, colour and background dimming. Settings save automatically via `UserDefaults`.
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
DisdrometerApp.swift   → Entry point, app delegate and menu bar icon
MenuBarView.swift      → The SwiftUI dropdown (sliders, pickers, toggles, Reset/About/Quit)
RainController.swift   → Owns settings, pause logic, launch-at-login and the rain windows
SystemMonitor.swift    → Watches lock, display sleep, user switching, Low Power Mode, Reduce Motion
EffectsScheduler.swift → Times wind gusts and lightning, shared across displays
RainWindow.swift       → The borderless, click-through NSWindow (one per enabled display)
RainView.swift         → The NSView hosting the rain/splash emitters, dimming and lightning layers
RainStyle.swift        → Drop styles, colours, blending, dimming, depth layers and the RainConfiguration snapshot
DropSprite.swift       → Pure emitter geometry and procedural drop sprite rendering
```

## Settings

You can tweak the rain in real time from the menu bar. Hit **Reset** at any time to revert to the default look.

| Parameter | Range | What it does |
| --- | --- | --- |
| **Intensity** | 20–400 drops/s | How heavily it's raining, per 1000 pt of screen width so every display looks equally dense |
| **Fall Speed** | 200–1600 pt/s | How fast the drops travel |
| **Wind Angle** | -30° to 30° | How far the rain slants left or right |
| **Opacity** | 10–100% | Visual transparency of the drops |
| **Drop Style** | Fine Mist, Long Streaks, Heavy Drops, Soft Blur, Crisp Drops | Shape, size and softness of each drop |
| **Color** | Ice, White, Aqua, Lavender, Amber | Drop tint |

**Effects**

| Setting | What it does |
| --- | --- |
| **Depth Layers** | Adds smaller, slower, dimmer distant rain behind the main drops |
| **Splashes** | Droplets bounce up where rain hits the bottom of the screen |
| **Wind Gusts** | The wind angle sways gently over time |
| **Lightning** | Occasional dim double-flicker. Off by default and always disabled while Reduce Motion is on |
| **Blending** | Glow (best on dark backgrounds), Outlined (visible on light ones), or Auto (follows Light/Dark Mode) |
| **Background Dimming** | Flat, Vignette or Storm Sky, at 0–80% |

**Screen**

| Setting | What it does |
| --- | --- |
| **Placement** | Above Windows, or Desktop Only (over the wallpaper, behind your apps) |
| **Keep Menu Bar Clear** | Stops the rain below the menu bar |
| **Hide from Screenshots & Sharing** | On by default |
| **Displays** | Per-display on/off, shown when more than one display is connected |

**Options**

* **Launch at Login**
* **Pause in Low Power Mode** (on by default)
* **Pause when Reduce Motion is on** (on by default)

---
