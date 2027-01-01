<p align="center">
  <img src="assets/app-icon.png" alt="QuadCast Control app icon" width="96">
</p>

<h1 align="center">QuadCast Control</h1>

<p align="center">
  A lightweight native macOS menu bar app for hardware mute and pickup gain on the HyperX QuadCast 2 — no Windows or HyperX NGENUITY required.
</p>

![QuadCast Control in Dark Mode showing Live and Muted states](assets/hero.png)

## Features

- **Hardware mute over USB HID.** Click the mic in the panel or press your shortcut to toggle the mic's own hardware mute. The red LED on the mic updates immediately, and tapping the top of the mic keeps the panel and menu bar icon in sync.
- **Hardware pickup gain.** Drag the **Pickup Gain** slider (or nudge it with the arrow keys) to control the mic's hardware gain from `-9.4 dB` to `+19.1 dB`, with live percentage and decibel readouts. Turning the physical knob on the QuadCast 2 or adjusting the input level in macOS Sound Settings updates the slider in real time.
- **Muted by default.** The app mutes the mic when it starts and every time the mic connects, so you never join a call with an unexpectedly live mic.
- **Global keyboard shortcut.** Toggle mute from any app. The default shortcut is `F9`. Click the **Shortcut** field in the panel to record a different key combination. On a Mac keyboard, press `fn` + `F9` unless you use the F keys as standard function keys.
- **Menu bar status icon.** The menu bar icon turns red when the mic is live and returns to standard monochrome when the mic is muted or disconnected.
- **Native macOS design.** Built with SwiftUI using Liquid Glass on macOS 26 and later, with a translucent material fallback on macOS 14 and 15. Supports Dark Mode, Light Mode, keyboard navigation, and VoiceOver.
- **Open at login.** On first launch from `/Applications`, the app registers itself to start at login. You can change this anytime with **Open at login** in the panel, or click **Approve in Login Items…** if macOS asks for approval.

![QuadCast Control in Light Mode and Not connected state](assets/light-and-states.png)

## Supported hardware

QuadCast Control is built and tested for the **HyperX QuadCast 2** (USB ID `03f0:07b4`).

The HyperX QuadCast S and HyperX QuadCast 2 S are not tested or supported.

## Download

Download the latest prebuilt release from [GitHub Releases](https://github.com/KennedyTedesco/quadcast-control/releases/latest).

Each release provides a Universal macOS disk image (`QuadCast-Control-<version>.dmg`) that runs natively on Apple Silicon and Intel Macs. It requires macOS 14 (Sonoma) or later, with Liquid Glass on macOS 26 or later. Each release also includes a `.sha256` checksum file and a GitHub SLSA build provenance attestation.

1. Download the latest `QuadCast-Control-*.dmg` from Releases.
2. Open the `.dmg` and drag **QuadCast Control** into **Applications**.
3. Launch **QuadCast Control** from **Applications**.

### First launch

Prebuilt releases are ad-hoc signed and not notarized with an Apple Developer ID. If macOS says the app cannot be verified, open **System Settings > Privacy & Security** and click **Open Anyway**, or run:

```bash
xattr -dr com.apple.quarantine "/Applications/QuadCast Control.app"
```

### Verify the download (optional)

Verify the `.sha256` checksum or the GitHub build provenance attestation:

```bash
shasum -a 256 -c QuadCast-Control-<version>.dmg.sha256
gh attestation verify QuadCast-Control-<version>.dmg --repo KennedyTedesco/quadcast-control
```

## Build from source

### Requirements

- macOS 14 (Sonoma) or later (macOS 26 or later for Liquid Glass)
- Xcode 26 or later (Swift 6.2+ toolchain)
- A HyperX QuadCast 2 microphone

### Install to `/Applications`

1. Clone the repository:

```bash
git clone https://github.com/KennedyTedesco/quadcast-control.git
cd quadcast-control
```

2. Build, install, and open the app:

```bash
./build.sh install
```

`./build.sh install` compiles the release binary with Swift Package Manager, assembles `build/QuadCast Control.app` with its app icon and dependency resources, applies a local ad-hoc signature, stops any running copy, copies the app to `/Applications`, and opens it.

### Other commands

Build `build/QuadCast Control.app` without installing it:

```bash
./build.sh
```

Build a universal `.app`, `.dmg`, and `.sha256` inside `build/`:

```bash
./build.sh dmg
```

Run the unit tests:

```bash
swift test
```

Update an existing installation after pulling new changes:

```bash
git pull
./build.sh install
```

To uninstall, turn off **Open at login** in the panel, click **Quit**, and delete `/Applications/QuadCast Control.app`.

## Tips and troubleshooting

- **`F9` does not toggle mute on a Mac keyboard.** By default, macOS uses `F9` for media playback. Press `fn` + `F9`, enable **Use F1, F2, etc. keys as standard function keys** in **System Settings > Keyboard > Keyboard Shortcuts > Function Keys**, or record a different shortcut in the panel.
- **macOS asks to approve the login item.** When macOS holds a login item for approval, **Approve in Login Items…** appears in the panel. Click it to open **System Settings > General > Login Items & Extensions** and enable QuadCast Control.
- **Local ad-hoc signature.** `./build.sh` signs the app locally with `codesign --force --sign -`, so you can build and run it on your Mac without an Apple Developer account.

## Protocol and license

- [PROTOCOL.md](PROTOCOL.md) documents the QuadCast 2 USB HID commands and CoreAudio pickup gain mapping.
- Released under the [MIT License](LICENSE).
