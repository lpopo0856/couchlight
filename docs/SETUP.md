# Operator guide

Most people only need the control panel (`LivingRoom Bridge.cmd`). This page explains what it does underneath, for troubleshooting and for command-line use.

## Before connecting

Use a normal Windows 11 x64 desktop session with Steam installed. PowerShell 7.4 or later must be installed; the `.cmd` launcher offers `winget install Microsoft.PowerShell` when it is missing. Use a fixed folder that other users cannot modify. Do not run two copies of the watcher.

1. Confirm a working Sunshine / Moonlight pair. Install a signed virtual display driver separately and verify its signature, publisher and release hash. Enable a single virtual display whose EDID differs from every other display, and confirm the desired resolution and refresh rate are supported.
2. In Windows Display settings disconnect just the virtual display, leaving the driver installed. Restart Sunshine and confirm its log lists the virtual display even while inactive. If it is absent, stop here. Never select a physical monitor as a substitute.
3. Run **Setup…** in the UI, or `inspect` then `setup` on the command line. Both read the display inventory from Sunshine's English log and reject duplicate EDID codes. Command-line options `-SunshineLog 'D:\Tools\Sunshine\config\sunshine.log'` and `-SteamPath 'D:\Steam'` cover nonstandard locations.
4. Setup writes `settings.json` and `sunshine-snippet.txt` to `%LOCALAPPDATA%\LivingRoomBridge`. **Apply to Sunshine** (or `apply`) then, with administrator approval:
   - saves the current `sunshine.conf` once as `sunshine-original.conf` in that folder,
   - replaces only the keys it manages (`output_name`, `dd_*`, `audio_sink`) and keeps every other line,
   - restarts the Sunshine service, which ends any stream.
   It does nothing when Sunshine already has the same values. `unapply` (or **Restore original Sunshine settings** in Setup) puts the original values of those keys back.
5. Match Moonlight's resolution and refresh rate and enable game optimization. Start the watcher while not streaming, then connect. The watcher finds the virtual display by EDID rather than Windows display number. Sunshine must support `ensure_active` and `dd_config_revert_on_disconnect`.
6. **Not games** (`excludes` in settings.json) lists folder names directly under a Steam library's `steamapps\common`, or full paths of folders or executables. Defaults: `wallpaper_engine`, `SteamVR`, `Steamworks Shared`, `Steam Controller Configs`. To include non-Steam games, add absolute folders containing only games to `extraRoots`. Restart the watcher after editing settings.json by hand; the UI does this for you.

## Audio

With streaming disconnected, choose a physical local output as the Windows default for **all** roles. In Setup, enable audio routing and choose an active virtual endpoint dedicated to Sunshine (Steam Streaming Speakers is suggested; Steam's virtual microphone is hidden). Apply the new `audio_sink` and enable Moonlight's **Play audio on host PC** option, or use `--audio-on-host` with Moonlight Qt. If the log shows an automatically selected virtual sink or the default keeps changing, disconnect and turn this feature off.

Windows can briefly change the system default while connecting. The watcher remembers your local defaults while not streaming, applies per-app playback for Steam, Steam web helpers and eligible games, and returns local defaults where Sunshine selected the target. Some audio can briefly play on the other output. Do not rely on audio separation for privacy.

The journal (`routes.json`) is keyed by executable path and records playback roles before changing them. On disconnect, the watcher restores a role only if it still points at the selected endpoint, so manual changes are kept. A process that closed during the stream is restored the next time it runs while not streaming. Applications that pick an audio device internally need their own settings.

## Display safety net

While the virtual display is inactive the watcher keeps a copy of the active Windows display layout (`layout-*.bin`). If Sunshine stops while a stream was active and the virtual display stays on for more than 15 seconds, the watcher validates and restores that layout. **Recover** (`restore`) does the same immediately when the virtual display is still active. Set `"displaySafety": false` in settings.json to turn this off.

## Problems

The watcher writes the current problem, if any, to `health.txt`; the UI shows it in red and clears it once the watcher recovers. Every action is logged to `events.log`.

## Commands

Run `pwsh -NoProfile -File .\Bridge.ps1 COMMAND`. If Windows blocks the downloaded scripts, run `Get-ChildItem -Recurse | Unblock-File` once in the project folder.

| Command | Effect |
|---|---|
| ui | Open the control panel |
| inspect | List displays, audio devices and Steam without writing anything |
| setup | Generate a local profile and suggested Sunshine settings |
| preview | Print the generated Sunshine settings |
| apply | Back up and write the settings to Sunshine, restart it (administrator) |
| unapply | Restore the original values of the managed Sunshine keys (administrator) |
| run | Watch in the current terminal, one instance per user session |
| start | Start the watcher in the background |
| stop | Request a clean stop and restore audio |
| status | Report watcher, Sunshine settings, problems and recent events |
| install | Start the watcher at sign-in |
| restore | Stop, retry pending audio restores, restore the display layout if needed |
| uninstall | Restore and remove the sign-in shortcut |

Session detection depends on Sunshine's English `CLIENT CONNECTED` / `CLIENT DISCONNECTED` log lines and assumes one stream at a time. Keep Sunshine logging enabled. The watcher polls about every 1.5 seconds.

## Rollback

Disconnect Moonlight and wait for Sunshine's display rollback. Click **Recover** (or run `restore`). If audio restores remain pending, open each listed game while not streaming and recover again. Run `uninstall` (or turn off start at sign-in) before moving the folder. Use **Restore original Sunshine settings** (`unapply`) and revert Moonlight's host audio option. Disable the extra display in Windows if needed. This tool never removes drivers.

If the watcher cannot run, remove the LivingRoom Bridge shortcut from `shell:startup` and use Windows Sound → Volume mixer to return affected apps to Default. Never upload your settings, journal or logs.
