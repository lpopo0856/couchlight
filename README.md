# Couchlight

[繁體中文](README.zh-TW.md) · [简体中文](README.zh-CN.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Setup guide](docs/SETUP.md) · [Test checklist](docs/TESTING.md) · [GPL-3.0](LICENSE)

**Keep using your PC. Play Steam on the TV.** Couchlight works with Sunshine, Moonlight and a virtual display: games and Steam Big Picture go to the TV, your desktop stays on your monitors, and Sunshine sends the PC's audio to the TV while you stream.

**v0.8.0 preview** · Windows 11 x64 · Steam · Sunshine · PowerShell 7 included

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

1. Download the **`.msi`** from the [latest release](https://github.com/lpopo0856/couchlight/releases) and open it. It installs for your Windows account only (no administrator rights) and includes PowerShell 7. The installer is not code-signed yet, so Windows may say "Windows protected your PC": click **More info** → **Run anyway**.
2. Leave **Launch Couchlight** ticked and click **Finish**. Next time, open Couchlight from the Start menu, the desktop shortcut or the icon next to the clock.
3. Couchlight checks for the three free programs it works with: [Sunshine](https://github.com/SunshineStream/Sunshine) (the streaming server), the [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver) (a virtual monitor for the games) and [ViGEmBus](https://github.com/nefarius/ViGEmBus) (a virtual controller). If any is missing, the **Required programs** window lists exactly what it will download: official GitHub releases with a fixed version, checked against a SHA-256 hash and the publisher's signature. Click **Download and install** and approve once. Programs you already have are left alone. A Sunshine that Couchlight installs gets an admin password managed by Couchlight, so you never need Sunshine's web page. Restart Windows if asked.
4. Click **Setup…**, check the suggested virtual display and resolution, and click **Save**. The app offers to write the settings into Sunshine (backed up first, administrator approval required) and to start automatically at sign-in.
5. If you used Sunshine before Couchlight: click **Password…** and choose **Use current password** (type your Sunshine user name and password) or **Reset to a new random password**.
6. Pair: in Moonlight on the TV, pick this PC. Couchlight's PIN window opens by itself; type the PIN and click **Pair**.
7. To update, install the newer MSI over it. To remove, use **Settings → Apps**. If Couchlight installed any of the three programs, the uninstall asks whether to remove those too; programs you installed yourself are never removed or asked about. Your settings stay in `%LOCALAPPDATA%\Couchlight`.

Connect from Moonlight and open Steam Big Picture. The control panel shows what is happening, any problem in plain words, and a **Recover** button if something gets stuck.

## The control panel

| Section | Shows | Buttons |
|---|---|---|
| Couchlight | Watcher, start with Windows, streaming, virtual display, problems | Start / Stop, start with Windows, Setup…, Recover |
| Sunshine | Sunshine, start with Windows, settings applied, TV audio, admin account, paired devices | Start / Stop, start with Windows, Pair a device…, Password…, Open admin page |

While Couchlight runs, its icon sits in the notification area next to the clock. Double-click it for the control panel; right-click for pairing, the Sunshine admin page, language and stop.

**Pairing:** pick this PC in Moonlight. Couchlight's PIN window opens by itself; type the PIN Moonlight shows and click **Pair**. The window shows where the request comes from (your network, a VPN or the internet) and how long it stays valid; click **Deny** for a device you don't recognise. In the paired list, **Pause** stops a device from connecting without unpairing it. You never need Sunshine's web page. Couchlight manages Sunshine's admin password (user `couchlight`, random, stored encrypted for your Windows account); **Password…** shows and copies it so you can always sign in yourself.

**Language:** English, 繁體中文, 简体中文, 日本語 and 한국어. Couchlight follows the Windows display language; click the globe button at the top right of the control panel (or the globe item in the tray menu) to choose another one.

## What it does

- Reads Sunshine's display list and suggests the virtual display and a matching Sunshine configuration.
- Uses Sunshine's extended display mode. Your physical monitors stay on and usable.
- Detects every Steam library and moves Big Picture and game windows to the virtual display. Folders such as Wallpaper Engine and SteamVR are excluded by default, and you can add your own.
- Optionally brings the game to the front so the controller works.
- Sets Sunshine's `audio_sink` to the virtual speaker you choose, so Sunshine moves all PC audio to the TV while streaming and back afterwards.
- If Sunshine stops in the middle of a stream, restores your saved monitor layout after 15 seconds.
- Keeps its settings, recovery data and the original Sunshine settings under `%LOCALAPPDATA%\Couchlight`.

It does not replace Sunshine or create another Windows session, and it installs Sunshine, the virtual display driver or ViGEmBus only when you click **Download and install**. It talks to Sunshine only on this PC (`https://localhost:47990`). Its only downloads, each only after you agree, are those programs from their official GitHub releases and Microsoft's WebView2 SDK from nuget.org for the built-in admin window.

## Command line

Everything in the UI is also available from PowerShell 7:

```powershell
pwsh -NoProfile -File .\Couchlight.ps1 inspect      # list displays, audio devices and Steam
pwsh -NoProfile -File .\Couchlight.ps1 setup -Width 2560 -Height 1440 -Hz 60 -Focus
pwsh -NoProfile -File .\Couchlight.ps1 apply        # write settings to Sunshine (backs up first)
pwsh -NoProfile -File .\Couchlight.ps1 start        # run the watcher in the background
pwsh -NoProfile -File .\Couchlight.ps1 install      # start at sign-in
pwsh -NoProfile -File .\Couchlight.ps1 status
pwsh -NoProfile -File .\Couchlight.ps1 components          # Sunshine / VDD / ViGEmBus: installed or not
pwsh -NoProfile -File .\Couchlight.ps1 components-install  # download, verify and install what is missing
```

Installed copies live in `%LOCALAPPDATA%\Programs\Couchlight` with their own PowerShell: in that folder run `.\pwsh\pwsh.exe -NoProfile -File .\Couchlight.ps1 <command>`. The ZIP on the release page is for running from a folder instead: extract it and double-click `Couchlight.cmd` (needs PowerShell 7.4+). If Windows refuses the scripts as "not digitally signed", run `Get-ChildItem -Recurse | Unblock-File` in that folder once. See the [setup guide](docs/SETUP.md) for every command.

## Know the limits

- All Moonlight clients of the same Sunshine host share this configuration. Sunshine's log does not identify clients.
- The TV and the PC share Windows foreground focus. Clicking a desktop window can pause the game. Borderless window mode works best; some exclusive-fullscreen games ignore placement.
- While streaming, all PC audio goes to the TV; the PC speakers are silent until you disconnect. Per-app audio routing was removed in 0.3.0.
- Developed on a Raspberry Pi 5 + Windows 11 setup. Other hardware needs [your test reports](docs/TESTING.md).

## Project

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [Third-party references](THIRD_PARTY.md) · [Changelog](CHANGELOG.md)

Independent community project. No vendor affiliation.

Copyright © 2026 Couchlight contributors. Couchlight is free software: you can redistribute it and/or modify it under the terms of the [GNU General Public License](LICENSE) as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It is distributed WITHOUT ANY WARRANTY. Versions up to 0.6.1 were released under the MIT License.
