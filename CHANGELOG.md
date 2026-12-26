# Changelog

## 0.8.0 — preview (not released yet)

- **Couchlight installs what it needs.** On first launch, if Sunshine, the Virtual Display Driver or ViGEmBus is missing, the new **Required programs** window lists the exact official releases it will download from GitHub (fixed versions, SHA-256 and publisher signature checked) and installs them with one administrator approval. Programs already installed are left alone. A Sunshine installed this way gets Couchlight's managed admin login straight away.
- **Uninstall asks about them.** Couchlight remembers what it installed. Uninstalling Couchlight asks whether to remove those programs too; programs you installed yourself are never listed. Also available any time from **Required programs… → Remove what Couchlight installed…**.
- **Pairing window: know who is asking.** It shows where the request comes from (your network, a VPN or the internet, in green, amber or red) and a countdown to Sunshine's 5-minute limit, warns that the device name proves nothing, and suggests the device's own name instead of a fixed one. New **Deny** button refuses a request you don't recognise. The list refreshes by itself, so a second request shows up without closing the window. If the selected request expires or is cancelled, the PIN box is cleared and Couchlight never moves on to another device by itself.
- **Pause a paired device** without unpairing it (Sunshine 2025 or later), and resume it later. Paused devices are marked in the control panel.
- The control panel says when a device is waiting to pair and makes **Pair a device…** bold, in case the PIN window is hidden behind other windows.
- New commands: `components`, `components-install`, `components-remove`.
- README: install steps rewritten for the MSI and required programs.
- **Recover works after a restart.** When the saved monitor layout no longer matches (Windows can renumber the graphics card after a restart), Couchlight now turns off just the virtual display and gives the main screen back to the monitor that had it. *Recover* reports an error if the virtual display is still on, instead of always saying "Restored".
- Fixed: control-panel buttons such as Sunshine's *Start / Stop* and *Turn on / off start with Windows* showed an error although they had worked.
- Error messages in the control panel show just the message, without PowerShell's source lines or garbled characters.
- Installing required programs: if several steps fail, every error is shown, and the control panel mentions a needed Windows restart even when a later program failed.
- Fixed: installing a rebuilt MSI with the same version number registered Couchlight twice; it now replaces the installed copy.

## 0.7.0 — preview

- **License changed to GPL-3.0-or-later** (from MIT), the same family as Sunshine and Moonlight. You may use, modify and redistribute Couchlight; redistributed modified versions must stay open source under the same license. Releases up to 0.6.1 remain available under the MIT License.
- **Windows installer (MSI).** Download one file, open it, done: installs for your Windows account only (no administrator rights) into `%LOCALAPPDATA%\Programs\Couchlight`, with PowerShell 7 included, a Start-menu entry, a desktop shortcut and an entry in *Settings → Apps*. Install a newer MSI to update; uninstall from *Settings → Apps*. Settings stay in `%LOCALAPPDATA%\Couchlight`.
- The installer closes Couchlight before it changes files, starts the watcher again afterwards if Couchlight starts with Windows, and removes the start-with-Windows shortcut on uninstall.
- New `Couchlight.exe` launcher: no console window flashes when Couchlight, the watcher, the PIN window or the admin page starts.
- Installer artwork drawn from the Couchlight icon: the mint TV on its couch.
- An installed copy takes over start-with-Windows and desktop shortcuts made by a ZIP copy.
- New `shutdown` and `resume` commands (used by the installer).
- The ZIP and `Couchlight.cmd` remain for running from a folder.

## 0.6.1 — preview

- Fixed: the 0.6.0 package left out the translation files (`lang/*.json`), so the interface showed internal names instead of text. Use 0.6.1 instead of 0.6.0.

## 0.6.0 — preview

- **Five languages:** English, 繁體中文 (Traditional Chinese), 简体中文 (Simplified Chinese), 日本語 (Japanese) and 한국어 (Korean) for the control panel, dialogs, PIN window, tray menu, admin window and error messages. Couchlight follows the Windows display language (Traditional Chinese for Taiwan, Hong Kong and Macao; Simplified Chinese for other Chinese locales; English for anything else).
- **Globe button** at the top right of the control panel, and a globe item in the tray menu, to choose a language or go back to *Automatic*. The tooltip says "Language" in all five languages. The choice is saved per user (`language.txt` in the profile folder) and every open Couchlight window switches.
- Strings live in `lang/<code>.json`; English fills in anything missing. Tests check that every language has the same keys and placeholders.
- README in all five languages; *Help* opens the one for the current language.
- Windows message-box buttons (OK, Cancel, Yes, No) still follow the Windows display language.

## 0.5.0 — preview

- **Notification-area icon.** While Couchlight runs, its icon sits next to the clock like Sunshine's. Double-click opens the control panel; right-click for *Pair a device…*, *Open Sunshine admin page* and *Stop Couchlight*.
- **PIN window pops up by itself.** When Moonlight starts pairing, Couchlight notices the waiting request (it checks Sunshine every 3 seconds) and opens the PIN window with that device selected. Type the PIN Moonlight shows and click *Pair*. Needs the password Couchlight manages (0.4.0).
- **Built-in Sunshine admin window that signs in by itself.** *Open admin page* shows Sunshine in Couchlight's own window: it answers Sunshine's login automatically, trusts only Sunshine's own certificate (so there is no certificate warning), and opens any other address in your browser. It uses Microsoft's WebView2 SDK, downloaded once from nuget.org after you agree; the package hash and Microsoft's signature are checked before anything is used. Without it, the page opens in your browser with the password on the clipboard.
- **Video codec choice** in Setup (`codec`, setup `-Codec`): *Automatic* (default) offers every codec the GPU can encode and Moonlight picks; *H.264 only*, *HEVC* (no AV1) or *AV1* (no HEVC) hide the others, for clients that would pick a codec they cannot decode in hardware. Written to Sunshine as `hevc_mode` / `av1_mode`.
- Fixed: submitting a PIN could time out at the same moment Sunshine answered.

## 0.4.0 — preview

- **Sunshine admin account managed by Couchlight.** *Password…* in the Sunshine section resets Sunshine's admin login to user `couchlight` with a random 32-character password (`sunshine-password-reset`, administrator approval, restarts Sunshine), or saves the username and password you already use. The password is stored encrypted for your Windows account only (DPAPI, `sunshine-cred.bin`). The dialog can show and copy it, so you can always sign in to `https://localhost:47990` yourself.
- **Pair Moonlight from the panel.** *Pair a device…* lists devices waiting to pair, takes the 4-digit PIN Moonlight shows, and lists and unpairs paired devices, through Sunshine's local API. You no longer need Sunshine's web page for pairing.
- Couchlight talks to Sunshine's API only over `https://localhost:47990` and trusts only Sunshine's own certificate (a copy is saved as `sunshine-cert.pem`).
- Couchlight now also writes `origin_web_ui_allowed = pc`: Sunshine's admin page opens only on this PC, not from other computers on your network. Streaming and pairing from Moonlight are not affected.
- *Open admin page* opens Sunshine in your browser and puts the password on the clipboard. A built-in window that signs in by itself comes in a later preview.

## 0.3.4 — preview

- Consistent names for the same actions. Both control-panel sections now show *Status* and *Start with Windows* and use the same buttons: *Start* / *Stop* and *Turn on / Turn off start with Windows*.
- Command line: `sunshine-auto` / `sunshine-manual` from 0.3.3 are now `sunshine-autostart-on` / `sunshine-autostart-off`, matching the new `autostart-on` / `autostart-off` for Couchlight itself (`install` still works).

## 0.3.3 — preview

- The control panel can start and stop Sunshine, and choose whether Sunshine starts with Windows (`sunshine-start`, `sunshine-stop`, `sunshine-auto`, `sunshine-manual`; administrator approval each time). With Sunshine set to start manually, Moonlight cannot connect until you start it.
- The control panel is split into a **Couchlight** section (watcher, start at sign-in, setup, recover) and a **Sunshine** section (start/stop, start with Windows, apply settings), so the two kinds of start-up switches can no longer be mixed up.

## 0.3.2 — preview

- New option *Make the TV the main screen while streaming* (`primary`, setup `-Primary`). Many games read only the Windows main screen: they list its resolutions and open on it, so with the TV as an extra screen a 4K stream still showed a 1440p game. With the option on, Couchlight writes `dd_configuration_option = ensure_primary`; Sunshine restores the original main screen after you disconnect. Off by default.

## 0.3.1 — preview

- The refresh rate accepts decimals such as `59.95`. Many TVs run a 1440p mode at 59.95 Hz, not 60; streaming exactly 60 fps to them drops a frame about every 20 seconds, which shows as a small periodic stutter. Set Couchlight and the virtual display to the TV's real rate (the display driver must offer that mode, for example `<refresh_rate>59.95</refresh_rate>` in Virtual Display Driver's `vdd_settings.xml`).

## 0.3.0 — preview

- **Removed per-app audio routing.** Some games pick an output device at launch and ignore later changes, so game audio could stay on the PC. Setup now has a single *TV audio* choice: Couchlight writes it to Sunshine as `audio_sink`, and Sunshine moves all PC audio to the TV while streaming and switches back after you disconnect.
- Fixed: turning audio routing off also removed `audio_sink`, so Sunshine streamed a copy of the PC speakers and both played.
- Fixed: when applying to Sunshine reported an error, the control panel did not restart the watcher it had stopped.
- Profiles are now schema 3. 0.2 profiles keep working; an old `audio` flag is ignored and a saved virtual speaker is kept. If 0.2.x left an app on the virtual speaker, set it back to *Default* in Windows Volume mixer.

## 0.2.2 — preview

- Launch focus is more reliable: after connecting, Couchlight keeps trying to bring Steam Big Picture or the game to the front for up to 60 seconds (Sunshine is still switching displays at first), then stops so the PC stays usable.
- Uses input-queue attachment when Windows refuses a plain focus change, and logs which program kept the foreground if focus still fails.

## 0.2.1 — preview

- Renamed from LivingRoom Bridge to **Couchlight**: `Couchlight.cmd`, `Couchlight.ps1`, `Couchlight.lnk` shortcuts and the `%LOCALAPPDATA%\Couchlight` profile folder.
- Upgrading from 0.2.0: settings in `%LOCALAPPDATA%\LivingRoomBridge` keep working until you rename that folder to `Couchlight` (stop the watcher first). Opening the control panel replaces old `LivingRoom Bridge` shortcuts that point to the same install folder.
- The watcher lock is scoped to the profile folder, so tests can run beside a live install.

## 0.2.0 — preview

- Added a bilingual control panel (Traditional Chinese / English) with status, plain-language problems, setup wizard, recovery, sign-in and desktop shortcuts. Ordinary users no longer need the command line.
- Added `LivingRoom Bridge.cmd`, which finds PowerShell 7.4+, offers to install it with winget and avoids the "not digitally signed" error on downloaded files.
- Added `apply` / `unapply`: back up `sunshine.conf`, replace only the managed keys, restart Sunshine, and restore the original values later.
- Added `start` to run the watcher in the background without signing out.
- Added exclusions (`excludes`) for non-game programs in Steam libraries. Wallpaper Engine, SteamVR and Steam's own folders are excluded by default.
- Added a display safety net that restores the saved monitor layout if Sunshine stops during a stream.
- The watcher now reports its current problem in `health.txt` and falls back to the current audio defaults when no baseline was recorded.
- `setup -Audio` hides Steam's virtual microphone and marks the suggested speaker.
- Added the app icon and more offline tests (config merging, exclusions, UI construction).
- Profiles from 0.1.0 keep working.

## 0.1.0 — preview

- Added local setup and Sunshine snippet generation for an extended virtual desktop.
- Added Steam library discovery, Big Picture window placement and optional focus.
- Added optional Windows audio routing with a recovery journal.
- Added login shortcut management and offline checks.
