# Security

Use GitHub's private vulnerability reporting for the repository when enabled. If unavailable, ask the maintainer for a private channel without disclosing details. Do not include credentials, pairing files or unredacted logs. The current preview is the maintained development line.

Run from a folder writable only by your account and trusted administrators. Review changes before starting the watcher, especially if login startup is enabled. Run as a standard user. Only `apply` and `unapply` ask for administrator approval, to edit `sunshine.conf` and restart the Sunshine service. No driver installer, remote control server, update agent or telemetry is included.

The audio option calls undocumented Windows interfaces. Windows updates can change their behavior. Treat Sunshine's log as a session hint, never an authentication boundary. All clients of the configured Sunshine instance share the same profile. Use only trusted paired clients.

Application paths and device IDs may be saved locally. Keep the profile directory private. Do not upload a working machine's backup or this directory in a bug report.
