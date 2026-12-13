# Operator guide

## Before connecting

Use a normal Windows 11 x64 desktop session with Steam installed. PowerShell 7.4 or later must be available as `pwsh`. Use a fixed folder that other users cannot modify. Do not run two watchers for the same machine.

1. Confirm a working Sunshine / Moonlight pair. Install a signed virtual display driver separately. Verify signatures, publisher and release hashes before installation. Enable a single virtual display whose EDID differs from every other display. Confirm the desired resolution and refresh rate are supported.
2. In Windows Display settings disconnect just the virtual display, leaving the driver installed. Restart Sunshine to refresh the display catalog. Confirm the log lists the virtual display even while inactive. If it is absent, stop here. Do not select the physical monitor as a substitute.
3. Back up Sunshine's current settings and note your monitor layout. Run `inspect` then `setup`. Both accept `-SunshineLog 'D:\Tools\Sunshine\config\sunshine.log'` and `-SteamPath 'D:\Steam'` for nonstandard locations. The wizard reads inventory blocks from Sunshine's English log. It rejects duplicate EDID codes.
4. The wizard writes settings.json and sunshine-snippet.txt to the current user's LocalAppData LivingRoomBridge folder. Use `preview` to reprint the snippet. Keep each key only once when applying it via Sunshine settings or merging it into sunshine.conf while the service is stopped. Preserve your original settings for rollback. Restart Sunshine and check its log.
5. Match Moonlight's resolution and refresh rate and enable game optimization. Start the watcher offline, then connect. The watcher detects the active virtual display by EDID rather than Windows display number. Sunshine must support ensure_active and dd_config_revert_on_disconnect.
6. To include non-Steam games, edit the extraRoots array in settings.json with absolute folders containing only games, for example `["D:\\Games\\Arcade"]`. Restart the watcher after changing libraries. Avoid broad folders.

## Audio

With streaming disconnected, choose a physical local output for **all** default playback roles. Re-run setup with `-Audio` plus any other desired flags. Choose an active virtual endpoint dedicated to Sunshine. Merge the new audio_sink entry and enable Moonlight's **Play audio on host PC** option, or use `--audio-on-host` with Moonlight Qt. Verify Sunshine captures the explicit device ID. If the log shows an automatically selected virtual sink or the default keeps changing, disconnect and disable this feature.

Windows can briefly change the system default while connecting. The watcher saves local defaults, applies per-app playback for Steam, Steam web helpers and eligible games, and returns local defaults where Sunshine selected the target. Some audio can briefly play on the other output. Do not rely on audio separation for privacy. Use a supported dedicated output and avoid changing drivers during a session.

The journal is keyed by executable path. It records playback roles before applying changes. On disconnect, the watcher restores a role only if it still points at the selected endpoint. A closed process may need to be reopened offline. Check routes.json for pending paths. Applications using an explicit audio device internally may require their own settings.

## Lifecycle

| Command | Effect |
|---|---|
| inspect | List local devices without writing a profile |
| setup | Generate a local profile and a suggested configuration |
| preview | Print the generated Sunshine settings |
| run | Watch in the current session, one instance per user session |
| status | Report watcher, shortcut and recent events |
| install | Create the current user's Startup shortcut for the next login |
| stop | Request a clean stop and attempt audio rollback |
| restore | Stop and retry pending audio restores |
| uninstall | Restore and remove the matching login shortcut |

Run commands with `pwsh -NoProfile -File .\Bridge.ps1 COMMAND`. For a clean stop use a second terminal. The preview polls about every 1.5 seconds. Session detection depends on English CLIENT CONNECTED and CLIENT DISCONNECTED log lines and assumes a single simultaneous stream. Keep logs enabled.

## Rollback

Disconnect Moonlight. Wait for Sunshine's display rollback. Run restore. If routes remain pending, open each affected app locally and run restore again. Run uninstall before moving the folder. Restore the backed-up Sunshine settings, restart Sunshine and revert Moonlight's host audio setting. Disable the extra display in Windows if needed. This tool does not remove device drivers.

If the watcher cannot run, remove its LivingRoom Bridge shortcut from shell:startup. Use Windows Sound → Volume mixer to return affected apps to Default. Review current devices before removing any local state. A renamed or removed executable may require a manual reset. Never upload your settings, journal or logs.
