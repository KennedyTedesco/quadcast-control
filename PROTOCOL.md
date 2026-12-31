# HyperX QuadCast 2 protocol

This document records how the host reads and controls the hardware mute and pickup gain of the HyperX QuadCast 2.

## USB devices

The microphone exposes two USB devices:

| Device | VID:PID | Speed | Role |
|---|---|---|---|
| `HyperX QuadCast 2` | `03f0:07b4` | 480 Mb/s | USB audio and HID |
| `HyperX QuadCast 2 Controller` | `03f0:09af` | 12 Mb/s | Consumer control and vendor input |

Both the vendor HID channel and the USB Audio Class interface are on `03f0:07b4`.

## HID collections of `03f0:07b4`

From the report descriptor:

| Report ID | Usage page | Direction | Size | Note |
|---|---|---|---|---|
| `0x03` | Consumer (`0x0C`) | Input | 2 × 16 bit | Consumer keys |
| `0x9B` | Vendor `0xFF99` | Input | 1 bit | Unknown |
| `0x9A` | Vendor `0xFF99` | Feature | 31 bytes | Unknown. A read returns `03 00 …` |
| `0x05` | Telephony headset (`0x0B`) | Input and output | Bits | Hook switch, Phone Mute, LEDs |
| `0x77` | Vendor `0xFFC0` / `0xFFC1` | Input and output | 63 bytes | Vendor commands and queries |

The Telephony Phone Mute usage (`0x2F`) does not fire when you tap the mic.

## Vendor HID reports (`0x77`)

All vendor reports on `03f0:07b4` are 64 bytes: byte 0 is the report ID (`0x77`), byte 1 is the command ID, and bytes 2–63 carry data padded with `0x00`.

| Command (byte 1) | Direction | Purpose | Payload (byte 2+) |
|---|---|---|---|
| `0x06` | Output / Input | Set mute (output) or mute state report (input) | `0x00` live, `0x01` muted |
| `0x08` | Input | Unsolicited hardware gain report | `0x00`–`0x64` (`0`–`100`) |
| `0x81` | Output → Input | Query device info | VID/PID and vendor string `"HP, Inc"` |
| `0x85` | Output → Input | Query polar pattern | `0x00` observed (cardioid); `0x01`–`0x03` per OpenHyperX (not tested on this mic) |
| `0x86` | Output → Input | Query mute state | `0x00` live, `0x01` muted |
| `0x87` | Output → Input | Query high-pass filter | `0x00` observed (off); `0x01` per OpenHyperX (not tested on this mic) |
| `0x88` | Output → Input | Query hardware gain | `0x00`–`0x64` (`0`–`100`) |

### Mute behavior

- To set the mute state, send `77 06 00` (live) or `77 06 01` (muted) as an output report.
- The device applies the state and sends the same layout back as an input report.
- The device also sends `77 06` as an input report when you tap the top of the mic.
- The device ignores other values in byte 2 (`0x02` gets no reply).
- To read the current mute state without changing it, send `77 86 00` as an output report. The device replies with `77 86 00` (live) or `77 86 01` (muted).

## Hardware pickup gain (CoreAudio / USB Audio Class)

CoreAudio exposes the microphone input device with ModelUID `HyperX QuadCast 2:03F0:07B4` (input scope, 2 channels).

### Properties

- `kAudioHardwareServiceDeviceProperty_VirtualMainVolume`: normalized `Float32` scalar from `0.0` to `1.0`.
- `kAudioDevicePropertyVolumeDecibels`: current hardware gain in decibels.
- `kAudioDevicePropertyVolumeRangeDecibels`: hardware range from `-9.375` dB to `+19.125` dB (`28.5` dB span, `0.75` dB hardware step).

### CoreAudio to HID mapping

Measured correspondence between the CoreAudio scalar, decibel level, and the HID `77 08` / `77 88` byte:

| CoreAudio scalar | Decibels | HID `77 08` / `77 88` byte |
|---|---|---|
| `0.00` | `-9.375 dB` | `0x00` (`0`) |
| `0.25` | `-2.250 dB` | `0x1b` (`27`) |
| `0.50` | `+4.875 dB` | `0x3f` (`63`) |
| `0.737` | `+11.625 dB` | `0x55` (`85`) |
| `0.75` | `+12.000 dB` | `0x56` (`86`) |
| `1.00` | `+19.125 dB` | `0x64` (`100`) |

### Why writes use CoreAudio instead of HID

QuadCast Control sets pickup gain through `kAudioHardwareServiceDeviceProperty_VirtualMainVolume` rather than writing HID `77 08`:

- Writing through CoreAudio updates the USB Audio Class Feature Unit hardware gain directly.
- macOS **System Settings > Sound** stays in sync with the microphone.
- The microphone itself broadcasts the updated level as an unsolicited HID `77 08` report.
- Writing HID `77 08` directly does not update CoreAudio, which leaves macOS Sound Settings out of sync with the device.

## Evidence

- The mute input report matches the Linux driver `drivers/hid/hid-hyperx.c` ("HID: hyperx: add driver for the HyperX QuadCast 2 mute button").
- The mute output command was verified with `tools/probe.swift` on macOS 27.0.1; the read-only queries (`0x81`, `0x85`–`0x88`) and CoreAudio gain mapping were verified on macOS 27.3.1.
- The polar pattern (`0x85`) and high-pass filter (`0x87`) command IDs and enum mappings come from [OpenHyperX](https://github.com/chase-irql/OpenHyperX); only the default `0x00` replies were observed live on this unit.
- A recording of 2 seconds through the mic measured a mean of `-45.5 dB` when live and `-91.0 dB` (digital silence) after `77 06 01`. After `77 06 00`, the level returned to `-44.4 dB`.

## Probe tool

```bash
swiftc -O -o /tmp/qc2-probe tools/probe.swift
/tmp/qc2-probe listen 10
/tmp/qc2-probe send 2 77 06 01
/tmp/qc2-probe send 2 77 86 00
/tmp/qc2-probe send 2 77 88 00
/tmp/qc2-probe getfeature 9a
```
