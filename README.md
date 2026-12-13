# LivingRoom Bridge

[繁體中文](README.zh-TW.md) · [Setup guide](docs/SETUP.md) · [Test checklist](docs/TESTING.md) · [MIT](LICENSE)

**Keep using your PC. Play Steam on the TV.** LivingRoom Bridge works with Sunshine, Moonlight and a virtual display: games and Steam Big Picture go to the TV, your desktop stays on your monitors, and (optionally) game audio goes to the TV while everything else keeps playing on your PC speakers.

**v0.2.0 preview** · Windows 11 x64 · Steam · Sunshine · PowerShell 7.4+ (free, installed for you if missing)

```text
Windows gaming PC
├─ Physical displays ───── Desktop apps ─── Local speakers
└─ Virtual display ─────── Steam games ──── Virtual speakers
           │                                     │
           └───────────── Sunshine ──────────────┘
                            │
                     Moonlight → TV
```

## Get started

1. Install [Sunshine](https://github.com/SunshineStream/Sunshine), pair a [Moonlight client](https://moonlight-stream.org/) and confirm ordinary streaming works.
2. Install **one** EDID-capable virtual monitor, such as the signed [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver), then restart Sunshine.
3. Download and extract this project to a folder you keep (for example `Documents\LivingRoom Bridge`).
4. Double-click **`LivingRoom Bridge.cmd`**. If PowerShell 7 is missing it offers to install it with winget.
5. Click **Setup…**, check the suggested virtual display and resolution, and click **Save**. The app offers to write the settings into Sunshine (backed up first, administrator approval required) and to start automatically at sign-in.
6. Click **Desktop shortcut** so you can open the control panel from your desktop next time.

Connect from Moonlight and open Steam Big Picture. The control panel shows what is happening, any problem in plain words, and a **Recover** button if something gets stuck.

## The control panel

| Shows | Buttons |
|---|---|
| Watcher, Sunshine and whether its settings are applied | Start / stop the watcher |
| Streaming state and virtual display | Setup… and Apply to Sunshine |
| Game audio routed to the TV or still waiting to be restored | Start at sign-in on / off |
| Problems the watcher ran into | Recover (stop, restore audio and display layout) |
| Recent events | Desktop shortcut, log, help |

The UI follows the Windows display language (Traditional Chinese or English).

## What it does

- Reads Sunshine's display list and suggests the virtual display and a matching Sunshine configuration.
- Uses Sunshine's extended display mode. Your physical monitors stay on and usable.
- Detects every Steam library and moves Big Picture and game windows to the virtual display. Folders such as Wallpaper Engine and SteamVR are excluded by default, and you can add your own.
- Optionally brings the game to the front so the controller works, and routes game audio to the stream.
- If Sunshine stops in the middle of a stream, restores your saved monitor layout after 15 seconds.
- Keeps its settings, recovery data and the original Sunshine settings under `%LOCALAPPDATA%\LivingRoomBridge`.

It does not install drivers, replace Sunshine, create another Windows session or send anything over the network.

## Command line

Everything in the UI is also available from PowerShell 7:

```powershell
pwsh -NoProfile -File .\Bridge.ps1 inspect      # list displays, audio devices and Steam
pwsh -NoProfile -File .\Bridge.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus [-Audio]
pwsh -NoProfile -File .\Bridge.ps1 apply        # write settings to Sunshine (backs up first)
pwsh -NoProfile -File .\Bridge.ps1 start        # run the watcher in the background
pwsh -NoProfile -File .\Bridge.ps1 install      # start at sign-in
pwsh -NoProfile -File .\Bridge.ps1 status
```

If you downloaded the ZIP and run scripts directly, Windows may refuse them as "not digitally signed". Run `Get-ChildItem -Recurse | Unblock-File` in the project folder once, or use the `.cmd` launcher, which handles this. See the [setup guide](docs/SETUP.md) for every command.

## Know the limits

- All Moonlight clients of the same Sunshine host share this configuration. Sunshine's log does not identify clients.
- The TV and the PC share Windows foreground focus. Clicking a desktop window can pause the game. Borderless window mode works best; some exclusive-fullscreen games ignore placement.
- Audio routing uses undocumented Windows interfaces and is off by default. Games closed during a stream finish restoring their audio the next time they are opened while not streaming.
- Developed on a Raspberry Pi 5 + Windows 11 setup. Other hardware needs [your test reports](docs/TESTING.md).

## Project

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Third-party references](THIRD_PARTY.md) · [Changelog](CHANGELOG.md)

Independent community project. No vendor affiliation. Licensed under the [MIT License](LICENSE).
