# Security

Use GitHub's private vulnerability reporting for the repository when enabled. If unavailable, ask the maintainer for a private channel without disclosing details. Do not include credentials, pairing files or unredacted logs. The current preview is the maintained development line.

The MSI installs per user into `%LOCALAPPDATA%\Programs\Couchlight`; run a ZIP copy from a folder writable only by your account and trusted administrators. Review changes before starting the watcher, especially if login startup is enabled. Run as a standard user. Administrator approval is asked only to change Sunshine: write `sunshine.conf` (`apply`, `unapply`), start, stop or set the startup of the Sunshine service, reset its admin password and copy its certificate. No driver installer, remote control server, update agent or telemetry is included.

Couchlight talks to Sunshine only at `https://localhost:47990`, pinned to Sunshine's own certificate. The Sunshine admin password is stored with Windows DPAPI for your account only and never logged. The only download is Microsoft's WebView2 SDK from nuget.org, after you agree, checked against the published SHA-512 and Microsoft's signature.

Treat Sunshine's log as a session hint, never an authentication boundary. All clients of the configured Sunshine instance share the same profile. Use only trusted paired clients.

Application paths and device IDs may be saved locally. Keep the profile directory private. Do not upload a working machine's backup or this directory in a bug report.
