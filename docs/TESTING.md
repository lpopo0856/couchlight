# Verification

Run `pwsh -NoProfile -File .\tests\Test.ps1` on Windows. This compiles the interop sources, builds the control panel off-screen and uses synthetic data in a temporary folder. It does not move windows, change Sunshine or install a shortcut.

## Hardware checklist

Start with one client, no unsaved work and a backup of Sunshine settings. Use a borderless game. Record results per Windows, Sunshine, client and driver version.

- [ ] With no client, both physical monitors keep their layout. Steam launched locally uses local speakers.
- [ ] Connect via Moonlight. Confirm the virtual screen becomes active without replacing the primary screen (or, with the main-screen option on, becomes primary and hands it back after disconnect). Compare capture resolution and refresh rate in Sunshine's log with the requested mode.
- [ ] Launch Big Picture and a game. Check controller focus and window placement. Confirm the regular Steam window is left alone.
- [ ] With a virtual speaker selected, play a browser clip and a game while streaming: both are heard on the TV and the PC speakers are silent. After disconnecting, audio returns to the PC speakers.
- [ ] Turn each physical monitor off and back on. Check stream statistics for sustained frame loss.
- [ ] Disconnect without quitting the game. Confirm display rollback and local sound. Repeat with the game closed first, then reopen it locally for pending restoration.
- [ ] Test session resume, network loss, stopping Sunshine and the next sign-in. Record any incomplete restoration.
- [ ] Install the MSI (or open `Couchlight.cmd` from the ZIP), run Setup and Apply, and confirm the original settings were saved as `sunshine-original.conf`.
- [ ] MSI: install without administrator rights; Couchlight appears in the Start menu, on the desktop and in *Settings → Apps*. Install a newer MSI while the panel and watcher run: both close, files update without a "files in use" prompt, and the watcher starts again if Couchlight starts with Windows. Uninstall: the program folder, shortcuts and start-with-Windows shortcut are gone; `%LOCALAPPDATA%\Couchlight` stays.
- [ ] Required programs on a PC without Sunshine, VDD or ViGEmBus: the window opens on first launch and lists each pinned release; one approval installs all three; Sunshine gets the `couchlight` login; the panel shows no missing programs; a virtual display appears; a controller works in a game.
- [ ] On a PC where Sunshine was installed by hand: it shows *Installed*, is not reinstalled, and is not offered for removal.
- [ ] Uninstall Couchlight after it installed programs: the prompt lists only those; *No* keeps them; *Yes* asks for approval once Couchlight is gone and removes them (`components.log`).
- [ ] Pairing: remove this PC in Moonlight and pick it again. The PIN window opens with the device's name, its address marked as your local network, and a countdown. Click **Deny**: Moonlight reports the request was refused. Pick the PC again, type a wrong PIN: the window says to start over in Moonlight. Then pair with the right PIN.
- [ ] Pause a paired device: it cannot connect (an active stream ends) and shows *(paused)* in the panel; **Resume** lets it connect again.
- [ ] Switch the language from the globe button and from the tray menu; panel, tray menu and PIN window follow. Set *Automatic* and confirm it matches the Windows display language.
- [ ] Stop the Sunshine service during a stream. Confirm the local display layout returns within about 20 seconds.
- [ ] Open a program listed under Not games during a stream. Confirm it is not moved.
- [ ] Stop and uninstall, then use Restore original Sunshine settings. Confirm the shortcut was removed and `sunshine.conf` matches the original values.

A pass for one configuration does not imply a pass for all games or hosts.
