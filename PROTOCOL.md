# HyperX QuadCast 2 mute protocol

This page records how the host reads and sets the hardware mute of the HyperX QuadCast 2.

## USB devices

The microphone shows two USB devices:

| Device | VID:PID | Speed | Role |
|---|---|---|---|
| `HyperX QuadCast 2` | `03f0:07b4` | 480 Mb/s | USB audio and HID |
| `HyperX QuadCast 2 Controller` | `03f0:09af` | 12 Mb/s | Consumer control and vendor input |

The mute channel is on the audio device `03f0:07b4`.

## HID collections of `03f0:07b4`

From the report descriptor:

| Report ID | Usage page | Direction | Size | Note |
|---|---|---|---|---|
| `0x03` | Consumer (`0x0C`) | Input | 2 × 16 bit | Consumer keys |
| `0x9B` | Vendor `0xFF99` | Input | 1 bit | Unknown |
| `0x9A` | Vendor `0xFF99` | Feature | 31 bytes | Unknown. A read returns `03 00 …` |
| `0x05` | Telephony headset (`0x0B`) | Input and output | Bits | Hook switch, Phone Mute, LEDs |
| `0x77` | Vendor `0xFFC0` / `0xFFC1` | Input and output | 63 bytes | Vendor commands, including mute |

The Telephony Phone Mute usage (`0x2F`) does not fire when you tap the mic.

## Mute command

All reports are 64 bytes: the report ID and 63 data bytes. Fill the unused bytes with `00`.

| Byte | Value |
|---|---|
| 0 | `0x77` report ID |
| 1 | `0x06` mute command |
| 2 | `0x00` live, `0x01` muted |

- To set the state, send this report as an output report.
- The device applies the state and sends the same layout back as an input report.
- The device also sends this input report when you tap the top of the mic.
- The device ignores other values in byte 2 (`0x02` gets no reply).

There is no known command to read the state without a change. Send a known state to learn it.

## Evidence

- The mute input report matches the Linux driver `drivers/hid/hid-hyperx.c` ("HID: hyperx: add driver for the HyperX QuadCast 2 mute button").
- The output command was found with `tools/probe.swift` on macOS 27.0.1.
- A recording of 2 seconds through the mic measured a mean of -45.5 dB when live and -91.0 dB (digital silence) after `77 06 01`. After `77 06 00`, the level went back to -44.4 dB.

## Probe tool

```bash
swiftc -O -o /tmp/qc2-probe tools/probe.swift
/tmp/qc2-probe listen 10
/tmp/qc2-probe send 2 77 06 01
/tmp/qc2-probe getfeature 9a
```
