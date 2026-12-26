# Operator guide

Most people only need the control panel (installed with the MSI, opened from the Start menu or the tray icon). This page explains what it does underneath, for troubleshooting and for command-line use.

## Before connecting

Use a normal Windows 11 x64 desktop session with Steam installed. The MSI includes PowerShell 7 and installs into `%LOCALAPPDATA%\Programs\Couchlight`, which only your account can modify. The ZIP needs PowerShell 7.4 or later (`Couchlight.cmd` offers `winget install Microsoft.PowerShell` when it is missing); keep it in a fixed folder that other users cannot modify. Do not run two copies of the watcher.

1. Have Sunshine, one EDID-capable virtual display driver and (for controllers) ViGEmBus installed — **Required programs…** installs whichever is missing (see below), or install them yourself. Enable a single virtual display whose EDID differs from every other display, and confirm the desired resolution and refresh rate are supported.
2. In Windows Display settings disconnect just the virtual display, leaving the driver installed. Restart Sunshine and confirm its log lists the virtual display even while inactive. If it is absent, stop here. Never select a physical monitor as a substitute.
3. Run **Setup…** in the UI, or `inspect` then `setup` on the command line. Both read the display inventory from Sunshine's English log and reject duplicate EDID codes. Command-line options `-SunshineLog 'D:\Tools\Sunshine\config\sunshine.log'` and `-SteamPath 'D:\Steam'` cover nonstandard locations.
4. Setup writes `settings.json` and `sunshine-snippet.txt` to `%LOCALAPPDATA%\Couchlight`. **Apply to Sunshine** (or `apply`) then, with administrator approval:
   - saves the current `sunshine.conf` once as `sunshine-original.conf` in that folder,
   - replaces only the keys it manages (`output_name`, `dd_*`, `audio_sink`, `origin_web_ui_allowed`, `hevc_mode`, `av1_mode`) and keeps every other line,
   - restarts the Sunshine service, which ends any stream.
   It does nothing when Sunshine already has the same values. `unapply` (or **Restore original Sunshine settings** in Setup) puts the original values of those keys back.
5. Match Moonlight's resolution and refresh rate and enable game optimization. If the client's screen does not run at exactly 60 Hz (a TV's 1440p mode is often 59.95 Hz), use its real rate with up to three decimals, and add the same mode to the virtual display driver; otherwise a frame is dropped every few seconds to minutes. Start the watcher while not streaming, then connect. The watcher finds the virtual display by EDID rather than Windows display number. Sunshine must support `ensure_active` and `dd_config_revert_on_disconnect`. If games keep listing only the PC monitor's resolutions, turn on *Make the TV the main screen while streaming* (`ensure_primary`); the taskbar and new windows then follow the TV until you disconnect.
6. **Not games** (`excludes` in settings.json) lists folder names directly under a Steam library's `steamapps\common`, or full paths of folders or executables. Defaults: `wallpaper_engine`, `SteamVR`, `Steamworks Shared`, `Steam Controller Configs`. To include non-Steam games, add absolute folders containing only games to `extraRoots`. Restart the watcher after editing settings.json by hand; the UI does this for you.

## Required programs

Couchlight works with [Sunshine](https://github.com/SunshineStream/Sunshine), the [Virtual Display Driver](https://github.com/VirtualDrivers/Virtual-Display-Driver) (VDD) and [ViGEmBus](https://github.com/nefarius/ViGEmBus). It bundles none of them. **Required programs…** in the control panel (opened by itself the first time something is missing) or `components-install` downloads the missing ones:

| Program | Pinned release | Installed how | Licence |
|---|---|---|---|
| Sunshine | 2026.914.233613, `Sunshine-Windows-AMD64-installer.msi` | `msiexec /i … /qn /norestart` | GPL-3.0 |
| VDD | 26.12.3, `VirtualDisplayDriver-x64.Driver.Only.zip` | creates the root device `Root\MttVDD` and installs `MttVDD.inf` (like `devcon install`); copies `vdd_settings.xml` to `C:\VirtualDisplayDriver` unless one is there | MIT |
| ViGEmBus | 1.22.0, `ViGEmBus_1.22.0_x64_x86_arm64.exe` | `/exenoui /qn /norestart` | BSD-3-Clause |

- Each file comes from the project's GitHub release URL written into `src/Components.ps1`, is cached in `%LOCALAPPDATA%\Couchlight\downloads`, and must match its SHA-256 and the publisher's Authenticode signature (Sunshine: David Lane / LizardByte, VDD: SignPath Foundation on `MttVDD.cat` and `MttVDD.dll`, ViGEmBus: Nefarius Software Solutions). The elevated step copies it to a folder under `%WINDIR%\Temp` and checks it again before running it.
- Programs already present are detected and never reinstalled or changed. This is checked again in the elevated step, so a program installed some other way in the meantime is skipped and not recorded as Couchlight's.
- One administrator approval installs everything. When Couchlight installs Sunshine, the same step sets Sunshine's admin login (`couchlight`, random password) and restarts it; it also restarts Sunshine after adding VDD. If Windows wants a restart, the panel says so.
- What Couchlight installed is recorded in `%LOCALAPPDATA%\Couchlight\components-owned.json` (Sunshine and ViGEmBus: Windows Installer product code and install day; VDD: device instance, bound driver package and the time Windows first installed that device). Only those are ever offered for removal: from **Remove what Couchlight installed…**, `components-remove`, or when the Couchlight MSI is uninstalled with a user interface. A program the user installed is not listed, nor one the user removed and reinstalled (for Sunshine and ViGEmBus: on a later day). Each program is checked again right before removal; one that no longer matches is left alone and forgotten. The VDD driver package is deleted only if no other device uses it. If a removal fails, Couchlight keeps its record, says so and can offer it again (`components.log` has the exit codes).
- On uninstall the removal waits until Couchlight's own uninstall has finished (by its product code), then asks for administrator approval; if the uninstall is cancelled, nothing is removed. A silent uninstall (`/qn`) does not ask and removes nothing. Basic-UI uninstalls (`/qb`, `/passive`) do show the question and wait for an answer.
- The Required programs window opens by itself only on first launch, before Couchlight is set up. After setup, Couchlight works with any EDID-capable virtual display and does not insist on these programs; open **Required programs…** whenever you want.
- A new Couchlight version may pin newer releases; installed copies are not upgraded automatically.

## Audio

Pick a virtual speaker in Setup (Steam Streaming Speakers is suggested; Steam's virtual microphone is hidden). Couchlight writes it to Sunshine as `audio_sink`. While a client is connected, Sunshine makes that speaker the Windows default and streams it, so all PC audio goes to the TV and the PC speakers are silent; after the client disconnects, Sunshine switches back. Leave Moonlight's **Play audio on host PC** off. Choose *Don't set* to leave audio entirely to Sunshine's own defaults.

0.2.x could route single games to the TV with per-app playback settings. Some games pick an output device at launch and ignore later changes, so this was removed in 0.3.0. If 0.2.x left an app on the virtual speaker, set it back to *Default* in Windows Settings → Sound → Volume mixer.

## Display safety net

While the virtual display is inactive the watcher keeps a copy of the active Windows display layout (`layout-*.bin`). If Sunshine stops while a stream was active and the virtual display stays on for more than 15 seconds, the watcher validates and restores that layout. If the saved layout no longer matches (for example after a restart), it turns off only the virtual display. **Recover** (`restore`) does the same immediately when the virtual display is still active. Set `"displaySafety": false` in settings.json to turn this off; Recover then leaves the displays alone and reports an error if the virtual display is still on.

## Problems

The watcher writes the current problem, if any, to `health.txt`; the UI shows it in red and clears it once the watcher recovers. Every action is logged to `events.log`.

## Commands

In the Couchlight folder run `pwsh -NoProfile -File .\Couchlight.ps1 COMMAND`. In an MSI install (`%LOCALAPPDATA%\Programs\Couchlight`) use the bundled PowerShell: `.\pwsh\pwsh.exe -NoProfile -File .\Couchlight.ps1 COMMAND`. `Couchlight.exe COMMAND` runs a command without a console window, so it shows no output; shortcuts and the installer use it. If Windows blocks scripts from the ZIP, run `Get-ChildItem -Recurse | Unblock-File` once in that folder.

### Installer

The MSI (`installer/Build-Msi.ps1`, WiX Toolset) installs per user into `%LOCALAPPDATA%\Programs\Couchlight` with PowerShell 7 (official ZIP, hash-pinned and signature-checked at build time), `Couchlight.exe`, a Start-menu shortcut and a desktop shortcut (`msiexec /i Couchlight-….msi DESKTOPSHORTCUT=0` skips it). Before replacing or removing files it closes Couchlight (`Couchlight.exe shutdown`); after an install or upgrade it restarts the watcher if Couchlight starts with Windows (`resume`). Uninstalling also removes Couchlight's own start-with-Windows shortcut, offers to remove the programs Couchlight installed (see Required programs) and keeps `%LOCALAPPDATA%\Couchlight`. When an installed copy opens, it repoints start-with-Windows and desktop shortcuts made by a ZIP copy to `Couchlight.exe`.

| Command | Effect |
|---|---|
| ui | Open the control panel |
| inspect | List displays, audio devices and Steam without writing anything |
| setup | Generate a local profile and suggested Sunshine settings |
| preview | Print the generated Sunshine settings |
| apply | Back up and write the settings to Sunshine, restart it (administrator) |
| unapply | Restore the original values of the managed Sunshine keys (administrator) |
| autostart-on / autostart-off | Turn Couchlight's start with Windows on or off (`install` still works) |
| sunshine-start / sunshine-stop | Start or stop the Sunshine service (administrator) |
| sunshine-autostart-on / sunshine-autostart-off | Turn Sunshine's start with Windows on or off (administrator) |
| run | Watch in the current terminal, one instance per user session |
| start | Start the watcher in the background |
| stop | Request a clean stop |
| status | Report watcher, Sunshine settings, problems and recent events |
| install | Start the watcher at sign-in |
| restore | Stop and restore the display layout if needed |
| uninstall | Restore and remove the sign-in shortcut |
| sunshine-password-reset | Set Sunshine's admin login to `couchlight` with a new random password, save it encrypted, restart Sunshine (administrator) |
| sunshine-trust | Copy Sunshine's certificate so Couchlight can trust its admin page (administrator) |
| clients | List paired Moonlight devices |
| pair | Open the PIN window (`-PairingId` selects a pending request) |
| admin | Open Sunshine's admin page in Couchlight's window |
| shutdown | Close every Couchlight window and the watcher of this copy (used by the installer) |
| resume | Start the watcher if Couchlight starts with Windows (used by the installer) |
| components | Show whether Sunshine, VDD and ViGEmBus are installed, and which ones Couchlight installed |
| components-install | Download, verify and install the missing ones (`-Only sunshine,vdd,vigembus` picks; administrator) |
| components-remove | Remove the programs Couchlight installed (administrator) |
| components-uninstall-prompt | Ask whether to remove them (used by the installer on uninstall) |

Session detection depends on Sunshine's English `CLIENT CONNECTED` / `CLIENT DISCONNECTED` log lines and assumes one stream at a time. Keep Sunshine logging enabled. The watcher polls about every 1.5 seconds.

## Rollback

Disconnect Moonlight and wait for Sunshine's display rollback. Click **Recover** (or run `restore`). With the ZIP, run `uninstall` (or turn off start at sign-in) before moving the folder; an MSI install is removed from *Settings → Apps*. Use **Restore original Sunshine settings** (`unapply`). Disable the extra display in Windows if needed. This tool never removes drivers.

If the watcher cannot run, remove the Couchlight shortcut from `shell:startup`. Never upload your settings or logs.

## Sunshine admin account and pairing

In the Sunshine section, click **Password…**:

- **Reset to a new random password** sets Sunshine's admin login to user `couchlight` with a random password (administrator approval; Sunshine restarts). Paired devices are kept.
- Or type the username and password you already use and click **Use current password**.

Couchlight keeps the password encrypted for your Windows account. The same dialog shows and copies it, so you can always sign in to `https://localhost:47990` yourself. Couchlight sets `origin_web_ui_allowed = pc`, so that page opens only on this PC.

To pair Moonlight, pick this PC in Moonlight. While Couchlight runs, its PIN window opens by itself with that device selected; type the 4-digit PIN Moonlight shows and click **Pair**. You can also open it with **Pair a device…** in the panel or from the tray icon. Above the PIN box the window shows the name the device reported (its own claim, so not proof), the address Sunshine saw with whether it is your local network, a VPN range (100.64.0.0/10 or fd7a:115c:a1e0::/48, e.g. Tailscale) or the internet, and a countdown to Sunshine's 5-minute limit. If the selected request expires or is cancelled, Couchlight clears the PIN box and you choose the next device yourself. **Deny** cancels a request you do not recognise; Moonlight is told the request was refused. A wrong PIN voids the request: pick the PC in Moonlight again. The same window lists paired devices: **Pause** keeps a device paired but stops it connecting (and ends its stream) until **Resume**; **Unpair selected** removes it. While a device waits, the control panel's paired-devices row says so and **Pair a device…** turns bold.

**Open admin page** shows Sunshine's web page in Couchlight's own window and signs in for you. The first time, Couchlight asks to download Microsoft's WebView2 SDK (about 10 MB) from nuget.org and checks its hash and signature. If you decline, the page opens in your browser with the password on the clipboard.

## Language

The interface is in English, 繁體中文, 简体中文, 日本語 or 한국어. By default it follows the Windows display language: Traditional Chinese for Taiwan, Hong Kong and Macao, Simplified Chinese for other Chinese locales, English for languages it does not have. The globe button at the top right of the control panel, or the globe item in the tray menu, picks another language or *Automatic*; the choice is saved in `language.txt` in the profile folder and every open Couchlight window switches. Strings are in `lang/<code>.json`, with English filling any gap. Windows message-box buttons (OK, Cancel, Yes, No), the command line and `events.log` stay in the Windows language or English.

## Video codec

Moonlight picks the codec among those Sunshine offers; you can also choose one in Moonlight's own settings. Setup's **Video codec** limits what Sunshine offers: keep *Automatic* unless a client picks a codec it cannot decode in hardware (stutter, long decode times in Moonlight's statistics). H.264 is always offered. A Raspberry Pi 5 decodes only HEVC in hardware.
