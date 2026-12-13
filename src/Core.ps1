# Pure functions shared by the wizard, watcher and tests.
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

function Test-GamePath([string]$Path, [string[]]$Roots) {
    if (!$Path) { return $false }
    foreach ($item in $Roots) {
        $root = $item.TrimEnd('\') + '\'
        if ($Path.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    $false
}

function Test-Settings($Config) {
    if ($Config.schema -ne 1 -or $Config.displayCode -notmatch '^[A-Z]{3}[A-F0-9]{4}$' -or
        $Config.displayId -notmatch '^\{[a-f0-9-]{36}\}$' -or
        $Config.log -notmatch '^[A-Z]:\\[^\r\n]+\.log$' -or
        $Config.steam -notmatch '^[A-Z]:\\[^\r\n]+$') { throw 'Invalid profile. Run setup again.' }
    foreach ($key in 'width','height','hz') {
        if ($Config.$key -notmatch '^[1-9][0-9]{0,4}$') { throw "Invalid $key" }
    }
    foreach ($key in 'audio','focus') {
        if ($Config.$key -isnot [bool]) { throw "Expected boolean for $key" }
    }
    if ($Config.audio -and $Config.sink -notmatch '^\{0\.0\.0\.00000000\}\.\{[a-f0-9-]{36}\}$') { throw 'Invalid playback endpoint' }
    foreach ($root in $Config.extraRoots) {
        if ($root -notmatch '^[A-Z]:\\[^*?\r\n]+$') { throw 'Use absolute game folders without wildcards' }
    }
}

function Get-SunshineLines($Config) {
    Test-Settings $Config
    "output_name = $($Config.displayId)"
    'dd_configuration_option = ensure_active'
    'dd_resolution_option = manual'
    "dd_manual_resolution = $($Config.width)x$($Config.height)"
    'dd_refresh_rate_option = manual'
    "dd_manual_refresh_rate = $($Config.hz)"
    'dd_config_revert_on_disconnect = enabled'
    'dd_config_revert_delay = 1500'
    if ($Config.audio) { "audio_sink = $($Config.sink)" }
}

function Get-RouteDecision([string]$Current, [string]$Old, [string]$Target, [bool]$Streaming) {
    if ($Streaming -and $Current -eq $Old -and $Current -ne $Target) { return 'apply' }
    if (!$Streaming -and $Current -eq $Target -and $Current -ne $Old) { return 'restore' }
    'keep'
}
