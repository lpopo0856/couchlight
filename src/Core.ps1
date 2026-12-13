# Pure functions shared by the wizard, watcher, UI and tests.
$script:ManagedKeys = @(
    'output_name', 'dd_configuration_option', 'dd_resolution_option', 'dd_manual_resolution',
    'dd_refresh_rate_option', 'dd_manual_refresh_rate', 'dd_config_revert_on_disconnect',
    'dd_config_revert_delay', 'audio_sink'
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
    if ($Config.schema -notin 1, 2 -or $Config.displayCode -notmatch '^[A-Z]{3}[A-F0-9]{4}$' -or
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
    foreach ($item in $Config.excludes) {
        if ($item -notmatch '^[^*?"<>|\r\n]+$') { throw 'Exclusions cannot contain wildcards or line breaks' }
    }
    if ($null -ne $Config.displaySafety -and $Config.displaySafety -isnot [bool]) { throw 'Expected boolean for displaySafety' }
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

function Get-RouteDecision([string]$Current, [string]$Old, [string]$Target, [bool]$Streaming) {
    if ($Streaming -and $Current -eq $Old -and $Current -ne $Target) { return 'apply' }
    if (!$Streaming -and $Current -eq $Target -and $Current -ne $Old) { return 'restore' }
    'keep'
}
