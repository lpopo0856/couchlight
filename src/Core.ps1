# SPDX-License-Identifier: GPL-3.0-or-later
# Pure functions shared by the wizard, watcher, UI and tests.
$script:ManagedKeys = @(
    'output_name', 'dd_configuration_option', 'dd_resolution_option', 'dd_manual_resolution',
    'dd_refresh_rate_option', 'dd_manual_refresh_rate', 'dd_config_revert_on_disconnect',
    'dd_config_revert_delay', 'audio_sink', 'origin_web_ui_allowed', 'hevc_mode', 'av1_mode'
)
# Folders under steamapps\common that ship with Steam or are not games.
$script:DefaultExcludes = @('wallpaper_engine', 'SteamVR', 'Steamworks Shared', 'Steam Controller Configs')

function Read-DisplayCatalog([string]$Text) {
    $blocks = [regex]::Matches($Text, '(?ms)Currently available display devices:\s*(\[.*?^\])')
    if (!$blocks.Count) { throw 'No display inventory. Restart Sunshine and check its log format.' }
    $blocks[-1].Groups[1].Value | ConvertFrom-Json
}

function Get-DisplayCode($Device) {
    if (!$Device.edid) { throw 'This monitor does not advertise EDID. Select an EDID-capable virtual display.' }
    $code = "$($Device.edid.manufacturer_id)$($Device.edid.product_code)"
    if ($code -notmatch '^[a-zA-Z]{3}[a-fA-F0-9]{4}$') { throw 'Invalid EDID code' }
    $code.ToUpperInvariant()
}

function Select-StreamMonitor($Displays, [string]$Code) {
    $found = @($Displays | Where-Object { $_.Id -like "*#$Code#*" })
    if ($found.Count -gt 1) { throw 'Ambiguous monitor ID. Disable duplicate virtual displays.' }
    if ($found.Count) { $found[0] }
}

function Get-SessionEvent([string[]]$Lines) {
    for ($i = $Lines.Count - 1; $i -ge 0; $i--) {
        if ($Lines[$i] -match '\bCLIENT (DISCONNECTED|CONNECTED)\s*$') { return $Matches[1] }
    }
    'UNKNOWN'
}

function Get-Libraries([string]$Vdf, [string]$Steam) {
    $folders = @($Steam)
    foreach ($entry in [regex]::Matches($Vdf, '(?im)^\s*"path"\s+"([^"]+)"')) {
        $folders += $entry.Groups[1].Value.Replace('\\','\')
    }
    $folders | Where-Object { $_ -match '^[A-Za-z]:\\' } |
        ForEach-Object { $_.TrimEnd('\') + '\steamapps\common\' } | Sort-Object -Unique
}

# Excludes are either absolute folders/files or a folder name directly under a library root.
function Test-GamePath([string]$Path, [string[]]$Roots, [string[]]$Excludes = @()) {
    if (!$Path) { return $false }
    foreach ($item in $Excludes) {
        if ($item -match '^[A-Za-z]:\\') {
            $ex = $item.TrimEnd('\')
            if ($Path.Equals($ex, [StringComparison]::OrdinalIgnoreCase) -or
                $Path.StartsWith($ex + '\', [StringComparison]::OrdinalIgnoreCase)) { return $false }
        }
    }
    foreach ($item in $Roots) {
        $root = $item.TrimEnd('\') + '\'
        if ($Path.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
            $top = $Path.Substring($root.Length).Split('\')[0]
            foreach ($name in $Excludes) {
                if ($name -and $name -notmatch '^[A-Za-z]:\\' -and $top -ieq $name) { return $false }
            }
            return $true
        }
    }
    $false
}

function Test-Settings($Config) {
    if ($Config.schema -notin 1, 2, 3 -or $Config.displayCode -notmatch '^[A-Z]{3}[A-F0-9]{4}$' -or
        $Config.displayId -notmatch '^\{[a-f0-9-]{36}\}$' -or
        $Config.log -notmatch '^[A-Z]:\\[^\r\n]+\.log$' -or
        $Config.steam -notmatch '^[A-Z]:\\[^\r\n]+$') { throw 'Invalid profile. Run setup again.' }
    foreach ($key in 'width','height') {
        if ($Config.$key -notmatch '^[1-9][0-9]{0,4}$') { throw "Invalid $key" }
    }
    # Fractional rates (e.g. 59.95) let the virtual display match a TV that does not run at exactly 60 Hz.
    if ((Format-RefreshRate $Config.hz) -notmatch '^[1-9][0-9]{0,2}(\.[0-9]{1,3})?$') { throw 'Invalid hz' }
    if ($Config.focus -isnot [bool]) { throw 'Expected boolean for focus' }
    # 'audio' (per-app routing) existed up to 0.2.x; old profiles may still carry it.
    if ($null -ne $Config.audio -and $Config.audio -isnot [bool]) { throw 'Expected boolean for audio' }
    if (($Config.audio -or $Config.sink) -and $Config.sink -notmatch '^\{0\.0\.0\.00000000\}\.\{[a-f0-9-]{36}\}$') { throw 'Invalid playback endpoint' }
    foreach ($root in $Config.extraRoots) {
        if ($root -notmatch '^[A-Z]:\\[^*?\r\n]+$') { throw 'Use absolute game folders without wildcards' }
    }
    foreach ($item in $Config.excludes) {
        if ($item -notmatch '^[^*?"<>|\r\n]+$') { throw 'Exclusions cannot contain wildcards or line breaks' }
    }
    if ($null -ne $Config.displaySafety -and $Config.displaySafety -isnot [bool]) { throw 'Expected boolean for displaySafety' }
    if ($null -ne $Config.primary -and $Config.primary -isnot [bool]) { throw 'Expected boolean for primary' }
    if ($null -ne $Config.codec -and $Config.codec -notin 'auto', 'h264', 'hevc', 'av1') { throw 'Invalid codec' }
}

# Shortest invariant text for a refresh rate: 60 -> "60", 59.95 -> "59.95". Strings and numbers from settings.json both work.
function Format-RefreshRate($Value) {
    $inv = [Globalization.CultureInfo]::InvariantCulture
    $number = 0.0
    if (![double]::TryParse("$Value", [Globalization.NumberStyles]::AllowDecimalPoint, $inv, [ref]$number)) { return "$Value" }
    $number.ToString('R', $inv)
}

function Get-SunshineLines($Config) {
    Test-Settings $Config
    "output_name = $($Config.displayId)"
    # ensure_primary: while streaming the virtual display is the main screen, so games list its modes and open there.
    # ensure_active (default): it is an extra screen and the PC's own main screen stays put.
    "dd_configuration_option = $(if ($Config.primary -eq $true) { 'ensure_primary' } else { 'ensure_active' })"
    'dd_resolution_option = manual'
    "dd_manual_resolution = $($Config.width)x$($Config.height)"
    'dd_refresh_rate_option = manual'
    "dd_manual_refresh_rate = $(Format-RefreshRate $Config.hz)"
    'dd_config_revert_on_disconnect = enabled'
    'dd_config_revert_delay = 1500'
    # Sunshine moves all host audio to this sink while streaming and switches back afterwards.
    if ($Config.sink) { "audio_sink = $($Config.sink)" }
    # Moonlight picks the codec among those Sunshine offers. 'auto' offers all the GPU can encode;
    # the others hide codecs a client would pick but cannot decode well. H.264 is always offered.
    switch ($Config.codec) {
        'h264' { 'hevc_mode = 1'; 'av1_mode = 1' }
        'hevc' { 'av1_mode = 1' }
        'av1'  { 'hevc_mode = 1' }
    }
    # Couchlight manages the admin password, so keep Sunshine's admin page on this PC only.
    'origin_web_ui_allowed = pc'
}

# Random password for Sunshine's admin page: letters and digits only, so it is safe on any command line.
function New-SunshinePassword([int]$Length = 32) {
    $alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789'
    -join (1..$Length | ForEach-Object { $alphabet[[Security.Cryptography.RandomNumberGenerator]::GetInt32($alphabet.Length)] })
}

# Sunshine accepts a pending pairing only with its 32-hex id, a 4-digit PIN and a 1-128 byte name.
function Test-PairingInput([string]$PairingId, [string]$Pin, [string]$Name) {
    if ($PairingId -notmatch '^[0-9a-fA-F]{32}$') { throw 'Invalid pairing request id' }
    if ($Pin -notmatch '^[0-9]{4}$') { throw $(if (Get-Command T -ErrorAction SilentlyContinue) { T 'err_pin_digits' } else { 'The PIN has 4 digits' }) }
    $bytes = [Text.Encoding]::UTF8.GetByteCount($Name)
    if ($bytes -lt 1 -or $bytes -gt 128) { throw 'Device name must be 1-128 bytes' }
}

# Where a pairing request comes from, judged by the address Sunshine saw: 'local' (this PC), 'lan' (private or
# link-local), 'vpn' (100.64.0.0/10 or fd7a:115c:a1e0::/48, e.g. Tailscale), 'internet' or 'unknown'. The device name is free text; this is not.
function Get-AddressKind([string]$Address) {
    $ip = $null
    if (![Net.IPAddress]::TryParse(($Address.Trim() -replace '^\[|\]$', ''), [ref]$ip)) { return 'unknown' }
    if ($ip.IsIPv4MappedToIPv6) { $ip = $ip.MapToIPv4() }
    if ([Net.IPAddress]::IsLoopback($ip)) { return 'local' }
    $b = $ip.GetAddressBytes()
    if ($ip.AddressFamily -eq [Net.Sockets.AddressFamily]::InterNetwork) {
        if ($b[0] -eq 10 -or ($b[0] -eq 172 -and $b[1] -ge 16 -and $b[1] -le 31) -or ($b[0] -eq 192 -and $b[1] -eq 168) -or
            ($b[0] -eq 169 -and $b[1] -eq 254)) { return 'lan' }
        if ($b[0] -eq 100 -and $b[1] -ge 64 -and $b[1] -le 127) { return 'vpn' }
        return 'internet'
    }
    # Tailscale's IPv6 range (fd7a:115c:a1e0::/48) sits inside the private fc00::/7 block, so check it first.
    if ($b[0] -eq 0xFD -and $b[1] -eq 0x7A -and $b[2] -eq 0x11 -and $b[3] -eq 0x5C -and $b[4] -eq 0xA1 -and $b[5] -eq 0xE0) { return 'vpn' }
    if ($ip.IsIPv6LinkLocal -or ($b[0] -band 0xFE) -eq 0xFC) { return 'lan' }
    'internet'
}

# Name to suggest for a new client: the name Moonlight reported, without control characters, cut to Sunshine's
# 128-byte limit on whole characters. Falls back when nothing is left.
function Get-SuggestedClientName([string]$Reported, [string]$Fallback) {
    $name = (($Reported -replace '[\p{Cc}\p{Cf}]', '') -replace '\s+', ' ').Trim()
    if (!$name) { return $Fallback }
    $info = [Globalization.StringInfo]::new($name)
    $count = $info.LengthInTextElements
    while ($count -gt 0 -and [Text.Encoding]::UTF8.GetByteCount($info.SubstringByTextElements(0, $count)) -gt 128) { $count-- }
    $name = $info.SubstringByTextElements(0, $count).Trim()
    if ($name) { $name } else { $Fallback }
}

# Sunshine drops a pending request 5 minutes after Moonlight sent it. Seconds left, counted from when it was first seen.
$script:PairingLifetimeSeconds = 300
function Get-PairingSecondsLeft([datetime]$FirstSeenUtc, [datetime]$NowUtc) {
    [int][Math]::Max(0, [Math]::Floor($script:PairingLifetimeSeconds - ($NowUtc - $FirstSeenUtc).TotalSeconds))
}
function Format-Countdown([int]$Seconds) { '{0}:{1:00}' -f [Math]::Floor($Seconds / 60), ($Seconds % 60) }

# What each control-panel Sunshine action does to SunshineService. All of them need administrator approval.
function Get-SunshineServiceChange([string]$Action) {
    switch ($Action) {
        'sunshine-start'  { @{ Kind = 'state'; Value = 'Running' } }
        'sunshine-stop'   { @{ Kind = 'state'; Value = 'Stopped' } }
        'sunshine-autostart-on'  { @{ Kind = 'startup'; Value = 'Automatic' } }
        'sunshine-autostart-off' { @{ Kind = 'startup'; Value = 'Manual' } }
        default { throw "Unknown Sunshine action: $Action" }
    }
}

function Get-ConfigKey([string]$Line) {
    if ($Line -match '^\s*([A-Za-z0-9_]+)\s*=') { $Matches[1].ToLowerInvariant() }
}

# Lines in a sunshine.conf that this tool manages.
function Get-ManagedLines([string[]]$Lines) {
    @($Lines | Where-Object { (Get-ConfigKey $_) -in $script:ManagedKeys })
}

# Replace every managed key in $Current with $Managed. Other lines keep their order.
function Merge-SunshineConfig([string[]]$Current, [string[]]$Managed) {
    $kept = [Collections.Generic.List[string]]::new()
    foreach ($line in $Current) { if ((Get-ConfigKey $line) -notin $script:ManagedKeys) { $kept.Add($line) } }
    while ($kept.Count -and !$kept[$kept.Count - 1].Trim()) { $kept.RemoveAt($kept.Count - 1) }
    if ($Managed.Count) {
        if ($kept.Count) { $kept.Add('') }
        foreach ($line in $Managed) { $kept.Add($line) }
    }
    , $kept.ToArray()
}

function Test-ConfigApplied([string[]]$Current, [string[]]$Desired) {
    $have = @(Get-ManagedLines $Current | ForEach-Object { ($_ -replace '\s*=\s*', ' = ').Trim() } | Sort-Object)
    $want = @($Desired | ForEach-Object { $_.Trim() } | Sort-Object)
    ($have -join "`n") -eq ($want -join "`n")
}
