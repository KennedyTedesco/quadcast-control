# QuadCast Control

QuadCast Control is a menu bar app for macOS that controls the hardware mute of a HyperX QuadCast 2.

![The mic drawing of the panel when live, muted, and not connected](screenshot.png)

- It mutes the mic when the app starts and each time the mic connects.
- It starts at login.
- Click the menu bar icon to open a panel with a drawing of the mic. Click the mic to mute it or to go live.
- A global shortcut toggles the mute from any app. The default is F9. To change it, click the **Shortcut** field in the panel and press the new keys.
- The menu bar icon is red while the mic is live.
- The icon and the panel follow the real state of the mic, also when you tap the top of the mic.

On a Mac keyboard, press `fn` + F9 unless the F keys are set as standard function keys.

The mute is the mic's own hardware mute, so the mic LED also changes. [PROTOCOL.md](PROTOCOL.md) documents the USB commands.

## Build and install

You need Xcode 26 or later and macOS 14 or later.

```bash
./build.sh install
```

The script builds `build/QuadCast Control.app`, copies it to `/Applications`, and starts it. At the first start, the app adds itself as a login item. You can change this in the panel with **Open at login**.
