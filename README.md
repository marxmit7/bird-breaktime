# BreakBird

A tiny native macOS menu-bar app. Every so often, a small flock of birds flies
across your screen and asks you to take a break. The overlay is transparent and
click-through, so it never traps your cursor — it just flutters past for twenty
seconds and disappears.

![BreakBird running: birds flying across the desktop over a terminal and an editor, with the reminder card and countdown in the middle of the screen](docs/screenshot.png)

Above: a break in progress. The birds drift across every window, the card counts
down the remaining seconds, and the apps underneath stay fully usable — clicks
pass straight through the overlay.

## Build

You need Xcode Command Line Tools (`xcode-select --install`). No Xcode project,
no dependencies.

```bash
cd /Users/amit/hola/mac/bird
./build.sh
open ./BreakBird.app
```

`build.sh` compiles a universal (arm64 + Intel) binary, assembles `BreakBird.app`,
generates the icon from `icon.png`, and ad-hoc signs the bundle.

To install it properly:

```bash
mv ./BreakBird.app /Applications/
```

Do this **before** turning on "Launch at login" — macOS remembers the app by
location, so moving it afterwards breaks the login item.

The first launch opens the settings window. After that the app lives entirely in
the menu bar (bird icon, top right) — there's no Dock icon.

## Menu bar

| Item | What it does |
| --- | --- |
| Next break in … | Live countdown |
| Take a break now | Fires the overlay immediately |
| Pause / Resume reminders | Stops the timer without quitting |
| Snooze *n* min | Pushes the next break back |
| Settings… | Opens preferences |
| Quit BreakBird | Exits |

## Settings

**Timing**

- Remind me every — 1 to 180 minutes (default 30)
- Break lasts — 5 to 300 seconds (default 20)
- Snooze length — 1 to 60 minutes (default 10)
- Preview a break now

**Bird**

- Birds on screen — 1 to 12 (default 3)
- Flight speed — 40 to 500 pt/s
- Size — 0.5× to 3×
- Bird colour — any colour; wings and tail are shaded from it automatically
- Dim the screen behind — 0 to 85% (still click-through at any level)
- Show on all displays

**General**

- Custom reminder message, on/off
- Countdown under the message, on/off
- Sound on break start, with a picker over the built-in macOS alert sounds
- Launch at login

Every setting takes effect on the next break — no restart. Changing the interval
restarts the current countdown.

## How it works

- `Sources/main.swift` — entry point, sets the app to `.accessory` (no Dock icon)
- `Sources/Prefs.swift` — UserDefaults keys, defaults, hex ⇄ NSColor
- `Sources/AppDelegate.swift` — status item, menu, one-second scheduling tick,
  launch-at-login via `SMAppService`
- `Sources/OverlayController.swift` — one borderless, transparent,
  `ignoresMouseEvents` window per screen at `screenSaverWindow` level, fading in
  and out
- `Sources/BirdView.swift` — the birds: each has its own speed, size, sine-wave
  flight path and wing-flap phase, drawn as vector paths at 60 fps. Birds that
  leave the screen respawn from the opposite edge.
- `Sources/SettingsView.swift` — SwiftUI settings, bound straight to
  UserDefaults with `@AppStorage`

## Notes

- Requires macOS 13 or later.
- The app is ad-hoc signed, not notarised. Since you're building it yourself
  Gatekeeper won't complain, but if it ever does: right-click the app → Open.
- Settings live in `~/Library/Preferences/com.local.breakbird.plist`. To reset
  everything to defaults: `defaults delete com.local.breakbird`.
- To change the bird's shape, edit `wingPath(tipOffset:spread:)` and
  `drawBird(_:in:)` in `BirdView.swift` — the whole bird is about 40 lines of
  Core Graphics.
