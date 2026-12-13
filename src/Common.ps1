# Shared state and helpers for the command line, the watcher and the UI.
$script:BridgeVersion = '0.2.2-preview'
$script:AppRoot = Split-Path $PSScriptRoot -Parent
$script:Entry = Join-Path $script:AppRoot 'Couchlight.ps1'
$script:MutexName = 'Local\Couchlight-v1'
$script:LinkFile = Join-Path ([Environment]::GetFolderPath('Startup')) 'Couchlight.lnk'
$script:IconFile = Join-Path $script:AppRoot 'assets\Couchlight.ico'

function Initialize-BridgePaths([string]$Dir) {
    if (!$Dir) {
        # 0.2.0 and earlier used LivingRoomBridge; keep using it until the user moves it.
        $Dir = Join-Path $env:LOCALAPPDATA 'Couchlight'
        $legacy = Join-Path $env:LOCALAPPDATA 'LivingRoomBridge'
        if (!(Test-Path -LiteralPath $Dir) -and (Test-Path -LiteralPath $legacy)) { $Dir = $legacy }
    }
    $script:homeDir = $Dir
    $script:profileFile = Join-Path $Dir 'settings.json'
    $script:journal = Join-Path $Dir 'routes.json'
    $script:normal = Join-Path $Dir 'outputs.json'
    $script:stopFile = Join-Path $Dir 'stop.request'
    $script:healthFile = Join-Path $Dir 'health.txt'
    $script:sessionFlag = Join-Path $Dir 'session.flag'
    $script:eventsFile = Join-Path $Dir 'events.log'
    $script:originalConf = Join-Path $Dir 'sunshine-original.conf'
    # One watcher per profile. The default profile keeps the original name; other folders (tests, -ProfileDir) get their own.
    $local = [Environment]::GetFolderPath('LocalApplicationData')
    $script:MutexName = if ($Dir -in (Join-Path $local 'Couchlight'), (Join-Path $local 'LivingRoomBridge')) { 'Local\Couchlight-v1' } else {
        $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Dir.ToLowerInvariant()))).Substring(0, 12)
        "Local\Couchlight-v1-$hash"
    }
}

function Get-PwshPath { Join-Path $PSHOME 'pwsh.exe' }

function Test-Running {
    $names = @($script:MutexName)
    # A 0.2.0 watcher (LivingRoom Bridge) may still be running after an in-place upgrade.
    if ($script:MutexName -eq 'Local\Couchlight-v1') { $names += 'Local\LivingRoomBridge-v1' }
    foreach ($name in $names) {
        $lock = $null
        if ([Threading.Mutex]::TryOpenExisting($name, [ref]$lock)) { $lock.Dispose(); return $true }
    }
    $false
}

function Save-Json($Object, [string]$Path) {
    ConvertTo-Json -InputObject $Object -Depth 8 | Set-Content -LiteralPath "$Path.tmp"
    [IO.File]::Move("$Path.tmp", $Path, $true)
}

function Read-Profile {
    if (!(Test-Path -LiteralPath $script:profileFile)) { return $null }
    $cfg = Get-Content -LiteralPath $script:profileFile -Raw | ConvertFrom-Json
    Test-Settings $cfg
    $cfg
}

function Read-Journal {
    if (!(Test-Path -LiteralPath $script:journal)) { return @{} }
    $j = Get-Content -LiteralPath $script:journal -Raw | ConvertFrom-Json -AsHashtable
    if ($j) { $j } else { @{} }
}

# Active playback endpoints. Steam's virtual microphone also registers a render endpoint; flag it.
function Get-Outputs {
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render' |
        Where-Object { $_.GetValue('DeviceState') -eq 1 } | ForEach-Object {
            $p = Get-Item -LiteralPath "$($_.PSPath)\Properties"
            $name = $p.GetValue('{b3f8fa53-0004-438e-9003-51a46e139bfc},6')
            [pscustomobject]@{
                Name = $name
                Label = $p.GetValue('{a45c254e-df1c-4efd-8020-67d146a850e0},2')
                Id = "{0.0.0.00000000}.$($_.PSChildName)"
                Microphone = $name -match 'Microphone|麥克風'
                Suggested = $name -match '^Steam Streaming Speakers'
            }
        }
}

function Get-Devices([string]$Log) {
    if (!(Test-Path -LiteralPath $Log)) { throw "Sunshine log not found: $Log" }
    $text = Get-Content -LiteralPath $Log -Raw
    @(Read-DisplayCatalog $text) | Where-Object edid
}

# Best guess at the virtual display: an inactive EDID device, or a known virtual vendor.
function Select-LikelyVirtual($Devices) {
    $named = @($Devices | Where-Object { "$($_.friendly_name) $(try { Get-DisplayCode $_ } catch {})" -match 'VDD|Virtual|MTT|IDD|Parsec|Sunshine' })
    if ($named.Count -eq 1) { return $named[0] }
    $inactive = @($Devices | Where-Object { !$_.display_name })
    if ($inactive.Count -eq 1) { return $inactive[0] }
    $null
}

function Get-SteamPath([string]$Override) {
    if ($Override) { return $Override }
    (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath -replace '/', '\'
}

function Get-SunshineConf([string]$Log) { Join-Path (Split-Path $Log -Parent) 'sunshine.conf' }

function New-BridgeProfile {
    param($Device, [string]$Log, [string]$Steam, [int]$Width, [int]$Height, [int]$Hz,
          [bool]$Audio, [string]$Sink, [bool]$Focus, [string[]]$Excludes, [string[]]$ExtraRoots, [bool]$DisplaySafety = $true)
    $code = Get-DisplayCode $Device
    if (!$Steam -or !(Test-Path -LiteralPath (Join-Path $Steam 'steam.exe'))) { throw 'Steam was not found. Pass -SteamPath with your Steam installation folder.' }
    if ($Audio -and !$Sink) { throw 'Select a playback device for Sunshine.' }
    $cfg = [ordered]@{
        schema = 2; log = $Log; steam = $Steam; displayCode = $code; displayId = $Device.device_id
        width = $Width; height = $Height; hz = $Hz; audio = $Audio; sink = $(if ($Audio) { $Sink } else { '' })
        focus = $Focus; extraRoots = @($ExtraRoots | Where-Object { $_ }); excludes = @($Excludes | Where-Object { $_ })
        displaySafety = $DisplaySafety
    }
    Test-Settings ([pscustomobject]$cfg)
    $cfg
}

function Save-BridgeProfile($Config) {
    [IO.Directory]::CreateDirectory($script:homeDir) | Out-Null
    if (Test-Path -LiteralPath $script:profileFile) { Copy-Item -LiteralPath $script:profileFile "$($script:profileFile).bak" -Force }
    Save-Json $Config $script:profileFile
    Get-SunshineLines ([pscustomobject]$Config) | Set-Content -LiteralPath (Join-Path $script:homeDir 'sunshine-snippet.txt')
}

function Get-ApplyState($Config) {
    $conf = Get-SunshineConf $Config.log
    if (!(Test-Path -LiteralPath $conf)) { return 'missing' }
    if (Test-ConfigApplied (Get-Content -LiteralPath $conf) (Get-SunshineLines $Config)) { 'applied' } else { 'pending' }
}

function Start-BridgeBackground {
    if (Test-Running) { return $true }
    Start-Process (Get-PwshPath) -WindowStyle Hidden -ArgumentList @(
        '-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden',
        '-File', "`"$($script:Entry)`"", 'run')
    for ($n = 0; $n -lt 30 -and !(Test-Running); $n++) { Start-Sleep -Milliseconds 200 }
    Test-Running
}

function Stop-Bridge {
    if (!(Test-Running)) { return }
    [IO.Directory]::CreateDirectory($script:homeDir) | Out-Null
    New-Item -ItemType File -Path $script:stopFile -Force | Out-Null
    for ($n = 0; $n -lt 40 -and (Test-Running); $n++) { Start-Sleep -Milliseconds 250 }
    if (Test-Running) { throw 'Watcher still busy. Retry after it exits.' }
}

function New-BridgeShortcut([string]$Path, [string]$Action) {
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($Path)
    $link.TargetPath = Get-PwshPath
    $link.Arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($script:Entry)`" $Action"
    $link.WorkingDirectory = $script:AppRoot
    $link.WindowStyle = 7
    if (Test-Path -LiteralPath $script:IconFile) { $link.IconLocation = "$($script:IconFile),0" }
    $link.Description = 'Couchlight'
    $link.Save()
}

function Test-OwnShortcut([string]$Path) {
    if (!(Test-Path -LiteralPath $Path)) { return $false }
    (New-Object -ComObject WScript.Shell).CreateShortcut($Path).Arguments.Contains($script:Entry)
}

# 0.2.0 shortcuts were named 'LivingRoom Bridge' and started Bridge.ps1. Replace the ones that belong to this folder.
function Update-LegacyShortcuts {
    $shell = New-Object -ComObject WScript.Shell
    $pairs = @(
        @((Join-Path ([Environment]::GetFolderPath('Startup')) 'LivingRoom Bridge.lnk'), $script:LinkFile, 'run'),
        @((Join-Path ([Environment]::GetFolderPath('Desktop')) 'LivingRoom Bridge.lnk'), (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Couchlight.lnk'), 'ui'))
    foreach ($p in $pairs) {
        if (!(Test-Path -LiteralPath $p[0])) { continue }
        if (!$shell.CreateShortcut($p[0]).Arguments.Contains((Join-Path $script:AppRoot 'Bridge.ps1'))) { continue }
        if (!(Test-Path -LiteralPath $p[1])) { New-BridgeShortcut $p[1] $p[2] }
        Remove-Item -LiteralPath $p[0]
    }
}
