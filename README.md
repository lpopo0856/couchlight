# Couchlight

[繁體中文](README.zh-TW.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Setup guide](docs/SETUP.md) · [Test checklist](docs/TESTING.md) · [MIT](LICENSE)

**Keep using your PC. Play Steam on the TV.** Couchlight works with Sunshine, Moonlight and a virtual display: games and Steam Big Picture go to the TV, your desktop stays on your monitors, and Sunshine sends the PC's audio to the TV while you stream.

**v0.6.0 preview** · Windows 11 x64 · Steam · Sunshine · PowerShell 7.4+ (free, installed for you if missing)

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
3. Download and extract this project to a folder you keep (for example `Documents\Couchlight`).
4. Double-click **`Couchlight.cmd`**. If PowerShell 7 is missing it offers to install it with winget.
5. Click **Setup…**, check the suggested virtual display and resolution, and click **Save**. The app offers to write the settings into Sunshine (backed up first, administrator approval required) and to start automatically at sign-in.
6. Click **Desktop shortcut** so you can open the control panel from your desktop next time.

Connect from Moonlight and open Steam Big Picture. The control panel shows what is happening, any problem in plain words, and a **Recover** button if something gets stuck.

## The control panel

| Section | Shows | Buttons |
|---|---|---|
| Couchlight | Watcher, start with Windows, streaming, virtual display, problems | Start / Stop, start with Windows, Setup…, Recover |
| Sunshine | Sunshine, start with Windows, settings applied, TV audio, admin account, paired devices | Start / Stop, start with Windows, Pair a device…, Password…, Open admin page |

While Couchlight runs, its icon sits in the notification area next to the clock. Double-click it for the control panel; right-click for pairing, the Sunshine admin page, language and stop.

**Pairing:** pick this PC in Moonlight. Couchlight's PIN window opens by itself; type the PIN Moonlight shows and click **Pair**. You never need Sunshine's web page. Couchlight manages Sunshine's admin password (user `couchlight`, random, stored encrypted for your Windows account); **Password…** shows and copies it so you can always sign in yourself.

**Language:** English, 繁體中文, 简体中文, 日本語 and 한국어. Couchlight follows the Windows display language; click the globe button at the top right of the control panel (or the globe item in the tray menu) to choose another one.

## What it does

- Reads Sunshine's display list and suggests the virtual display and a matching Sunshine configuration.
- Uses Sunshine's extended display mode. Your physical monitors stay on and usable.
- Detects every Steam library and moves Big Picture and game windows to the virtual display. Folders such as Wallpaper Engine and SteamVR are excluded by default, and you can add your own.
- Optionally brings the game to the front so the controller works.
- Sets Sunshine's `audio_sink` to the virtual speaker you choose, so Sunshine moves all PC audio to the TV while streaming and back afterwards.
- If Sunshine stops in the middle of a stream, restores your saved monitor layout after 15 seconds.
- Keeps its settings, recovery data and the original Sunshine settings under `%LOCALAPPDATA%\Couchlight`.

It does not install drivers, replace Sunshine or create another Windows session. It talks to Sunshine only on this PC (`https://localhost:47990`). The only download is Microsoft's WebView2 SDK from nuget.org, once and only after you agree, for the built-in admin window.

## Command line

Everything in the UI is also available from PowerShell 7:

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # list displays, audio devices and Steam
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # write settings to Sunshine (backs up first)
pwsh -NoProfile -File .\Couchlight.ps1 start        # run the watcher in the background
pwsh -NoProfile -File .\Couchlight.ps1 install      # start at sign-in
pwsh -NoProfile -File .\Couchlight.ps1 status
```

If you downloaded the ZIP and run scripts directly, Windows may refuse them as "not digitally signed". Run `Get-ChildItem -Recurse | Unblock-File` in the project folder once, or use the `.cmd` launcher, which handles this. See the [setup guide](docs/SETUP.md) for every command.

## Know the limits

- All Moonlight clients of the same Sunshine host share this configuration. Sunshine's log does not identify clients.
- The TV and the PC share Windows foreground focus. Clicking a desktop window can pause the game. Borderless window mode works best; some exclusive-fullscreen games ignore placement.
- While streaming, all PC audio goes to the TV; the PC speakers are silent until you disconnect. Per-app audio routing was removed in 0.3.0.
- Developed on a Raspberry Pi 5 + Windows 11 setup. Other hardware needs [your test reports](docs/TESTING.md).

## Project

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Third-party references](THIRD_PARTY.md) · [Changelog](CHANGELOG.md)

Independent community project. No vendor affiliation. Licensed under the [MIT License](LICENSE).
