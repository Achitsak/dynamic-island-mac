# Dynamic Island for Mac

The iPhone's Dynamic Island for the MacBook notch.

[![Latest release](https://img.shields.io/github/v/release/Achitsak/dynamic-island-mac?color=black)](https://github.com/Achitsak/dynamic-island-mac/releases/latest)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-black)
![Universal](https://img.shields.io/badge/Apple%20Silicon%20%7C%20Intel-universal-black)
[![License: MIT](https://img.shields.io/badge/license-MIT-black)](LICENSE)

![The island expanded, announcing a track, and compact with a timer](docs/preview.png)

## Features

- **Now Playing** – artwork, playback controls and scrubbing for any app in
  Control Center, with the title shown when the track changes
- **Timer** – runs on its own or next to the music
- **Charging** – input power, battery level and time to full
- **Alerts** – volume, brightness, low battery and Bluetooth devices
- **Any display** – scales with the notch, and draws its own island on displays
  without one
- **Light** – about 20 MB of memory at idle, and next to no CPU until something
  happens

## Install

1. Download **DynamicIsland.zip** from the
   [latest release](https://github.com/Achitsak/dynamic-island-mac/releases/latest)
   and unzip it.
2. Move **Dynamic Island.app** to **Applications**.
3. The app isn't notarized. Run this once before opening it:

   ```sh
   xattr -dr com.apple.quarantine "/Applications/Dynamic Island.app"
   ```

It launches at login from then on, which can be turned off in Settings.
Bluetooth access is only used for device alerts.

## Use

| Action                            | Result                  |
| --------------------------------- | ----------------------- |
| Hover over or click the notch     | Open the island         |
| Swipe left or right, two fingers  | Next or previous track  |
| Swipe down or up, two fingers     | Open or close           |
| Right-click the notch             | Settings, Quit          |
| Menu bar icon                     | Timers, demo, Settings  |

## Build

Requires the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/Achitsak/dynamic-island-mac.git
cd dynamic-island-mac
./build.sh run       # build and launch
./build.sh install   # install to /Applications and launch
./build.sh dist      # universal zip for a release
```

**Play Demo** in the menu bar icon's menu, or launching with `--demo`, shows
every state.

```
Sources/DynamicIsland/
  App/          entry point, menu bar item
  Island/       window, shape, layout, gestures and state
  Activities/   compact, expanded and alert views
  Services/     now playing, battery, volume, brightness, Bluetooth, timer
  Support/      settings, artwork colours
MediaBridge/    now playing helper (Objective-C)
scripts/        app icon renderer
```

## How Now Playing works

Since macOS 15.4, the private MediaRemote framework only answers Apple-signed
processes. As found by
[mediaremote-adapter](https://github.com/ungive/mediaremote-adapter), a small
library loaded into the Apple-signed `/usr/bin/perl` can still read it.
`MediaBridge/MediaBridge.m` is that library: it streams updates as JSON lines
and takes playback commands on stdin. If Apple closes this path, only Now
Playing is affected.

## Notes

- Uses private frameworks, so it can't be on the Mac App Store.
- Tested on Apple Silicon. The Intel build is untested.
- Not affiliated with Apple.

## License

[MIT](LICENSE)
