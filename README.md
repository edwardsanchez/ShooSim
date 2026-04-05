# ShooSim

`ShooSim` is a small macOS menu bar utility that keeps the iOS Simulator from stealing foreground focus while you work.

When enabled, it watches for the Simulator becoming active unexpectedly and immediately restores focus to the app you were using before. Deliberate switches to Simulator are still allowed:

- Dock clicks on Simulator are treated as intentional.
- `Command`-`Tab` switches to Simulator are treated as intentional when Input Monitoring is granted.

## Why It Exists

Building and launching an iOS app in Simulator can interrupt whatever you are doing on macOS by pulling Simulator to the front. `ShooSim` is meant to let you keep coding, typing, or reading without that forced context switch.

## Behavior

- `Block Simulator Focus Steals`: Turns the protection on or off.
- `Allow Deliberate Dock / Command-Tab Switches`: Lets user-initiated switches to Simulator stay in front.
- `Quit ShooSim`: Exits the menu bar app.

Internally, `ShooSim` uses public macOS APIs to observe app activation changes and restore the previous app when Simulator jumps forward unexpectedly. It does not rely on private WindowServer APIs.

## Permissions

`Command`-`Tab` detection requires Input Monitoring.

Without Input Monitoring:

- Dock-based Simulator switches can still be treated as deliberate.
- `Command`-`Tab` to Simulator may be bounced back like an unwanted activation.

## Build

Open the project in Xcode:

```bash
open ShooSim.xcodeproj
```

Or build from the command line:

```bash
xcodebuild -project ShooSim.xcodeproj -scheme ShooSim -configuration Debug -destination 'platform=macOS' build
```

## Run

Launch the built app:

```bash
open ~/Library/Developer/Xcode/DerivedData/ShooSim-*/Build/Products/Debug/ShooSim.app
```

The app runs as a menu bar utility with no Dock icon.
