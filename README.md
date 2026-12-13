# LivingRoom Bridge

[繁體中文](README.zh-TW.md) · [Setup](docs/SETUP.md) · [Test checklist](docs/TESTING.md) · [MIT](LICENSE)

**Play Steam games on the TV with the Windows monitors switched off.** LivingRoom Bridge moves Steam Big Picture and supported game windows to a Sunshine virtual display. Optional audio routing keeps PC applications on local speakers while game audio goes to Moonlight.

**v0.1.0 preview** · Windows 11 x64 · PowerShell 7.4+ · Steam · Sunshine

```text
Windows gaming PC
├─ Physical displays ───── Desktop apps ─── Local speakers
└─ Virtual display ─────── Steam games ──── Virtual speakers
           │                                     │
           └───────────── Sunshine ──────────────┘
                            │
                     Moonlight → TV
```

## What it does

- Reads Sunshine's display inventory and generates a machine-specific configuration snippet.
- Uses Sunshine's extended display mode. The physical desktop can remain available.
- Detects Steam libraries and places Big Picture and supported game windows on the selected display.
- Optionally requests foreground focus at launch and routes application audio during streaming.
- Keeps settings, device IDs and recovery state under `%LOCALAPPDATA%\LivingRoomBridge`.

Sunshine owns display activation and rollback. The bridge observes the Sunshine log and the virtual monitor. It does not install drivers, replace Sunshine or create a second Windows session.

## Quick start

Install [Sunshine](https://github.com/SunshineStream/Sunshine), pair a [Moonlight client](https://moonlight-stream.org/), and provision **one** EDID-capable virtual monitor such as [VDD](https://github.com/VirtualDrivers/Virtual-Display-Driver). Confirm ordinary streaming first. Use a trusted local folder and a normal user account.

```powershell
pwsh -NoProfile -File .\Bridge.ps1 inspect
pwsh -NoProfile -File .\Bridge.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
```

Select the virtual display. Review the generated snippet and [merge it into Sunshine](docs/SETUP.md). Leave the VDD disconnected in Windows between streams. Start the watcher **before** connecting.

```powershell
pwsh -NoProfile -File .\Bridge.ps1 run
```

Connect to Steam Big Picture from Moonlight. After a successful manual test, run `pwsh -File .\Bridge.ps1 install` to start the watcher at future sign-ins.

**Audio is opt-in.** Review the [audio setup](docs/SETUP.md#audio) before adding `-Audio`. Windows audio policy interfaces are undocumented and may change. Some games require a restart to switch outputs.

## Know the limits

- All clients on the same Sunshine instance share this configuration. Log events do not identify or authenticate individual clients.
- Both displays share Windows foreground focus. A game can pause if someone clicks another window. Exclusive fullscreen games may ignore placement.
- All visible games under configured library folders may be affected. Use borderless mode and test one game first.
- Closed games may need to run once offline to finish restoring their audio preferences. Keep the recovery journal until restoration succeeds.
- This preview was adapted from a live Raspberry Pi 5 and Windows setup. The generic build has offline and isolated lifecycle tests. Other devices and Windows builds still need validation.

## Project

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Third-party references](THIRD_PARTY.md) · [Changelog](CHANGELOG.md)

Independent community project. No vendor affiliation. Licensed under the [MIT License](LICENSE).
