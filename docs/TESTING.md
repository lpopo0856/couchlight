# Verification

Run `pwsh -NoProfile -File .\tests\Test.ps1` on Windows. This compiles the interop sources and uses synthetic data. It does not call the audio setters, move windows or install a shortcut.

## Hardware checklist

Start with one client, no unsaved work and a backup of Sunshine settings. Use a borderless game. Record results per Windows, Sunshine, client and driver version.

- [ ] With no client, both physical monitors keep their layout. Steam launched locally uses local speakers.
- [ ] Connect via Moonlight. Confirm the virtual screen becomes active without replacing the primary screen. Compare capture resolution and refresh rate in Sunshine's log with the requested mode.
- [ ] Launch Big Picture and a game. Check controller focus and window placement. Confirm the regular Steam window is left alone.
- [ ] With audio enabled, play a browser clip and a game. Verify each endpoint by ear. Repeat with audio disabled.
- [ ] Turn each physical monitor off and back on. Check stream statistics for sustained frame loss.
- [ ] Disconnect without quitting the game. Confirm display rollback and local sound. Repeat with the game closed first, then reopen it locally for pending restoration.
- [ ] Test session resume, network loss, stopping Sunshine and the next sign-in. Record any incomplete restoration.
- [ ] Stop and uninstall. Confirm the shortcut was removed, then restore Sunshine settings manually.

A pass for one configuration does not imply a pass for all games or hosts.
