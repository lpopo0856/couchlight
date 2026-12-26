# SPDX-License-Identifier: GPL-3.0-or-later
#requires -Version 7.4
[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet('ui','setup','inspect','status','run','start','stop','restore','install','uninstall','preview','apply','unapply','autostart-on','autostart-off','sunshine-start','sunshine-stop','sunshine-autostart-on','sunshine-autostart-off','sunshine-password-reset','sunshine-trust','clients','pair','admin','shutdown','resume','components','components-install','components-remove','components-uninstall-prompt')]
    [string]$Action='status',
    [string]$SunshineLog = "$env:ProgramFiles\Sunshine\config\sunshine.log",
    [string]$SteamPath,
    [ValidateRange(320,16384)][int]$Width=2560,
    [ValidateRange(200,16384)][int]$Height=1440,
    [ValidateRange(1,500)][decimal]$Hz=60,
    [switch]$Focus,
    [switch]$Primary,
    [ValidateSet('auto','h264','hevc','av1')][string]$Codec='auto',
    [string]$ProfileDir,
    [string]$PairingId,
    [string]$Only,  # components-install: comma-separated keys (sunshine, vdd, vigembus); default: whatever is missing
    [string]$ProductCode   # components-uninstall-prompt: the MSI being uninstalled (Couchlight's own product code)
)
$ErrorActionPreference='Stop'
if (!$IsWindows -or [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -ne 'X64') {
    throw 'Use PowerShell 7.4+ x64 on Windows.'
}
. "$PSScriptRoot\src\Core.ps1"
. "$PSScriptRoot\src\Common.ps1"
Initialize-BridgePaths $ProfileDir

function Select-Entry($Items,[string]$Message) {
    if (!$Items.Count) { throw 'No devices found.' }
    for ($i=0;$i -lt $Items.Count;$i++) { Write-Host "[$i] $($Items[$i])" }
    $choice=Read-Host $Message
    if ($choice -notmatch '^\d+$' -or [int]$choice -ge $Items.Count) { throw 'Invalid selection' }
    [int]$choice
}

function Test-Admin {
    ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Re-run this action elevated. The profile folder is passed explicitly so another admin account writes to the same place.
function Invoke-Elevated([string]$Name, [string]$Prefix = 'Sunshine was not changed: ') {
    $argList = @('-NoLogo','-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$entry`"",$Name,'-ProfileDir',"`"$homeDir`"",'-SunshineLog',"`"$SunshineLog`"")
    try { $p = Start-Process (Get-PwshPath) -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList $argList }
    catch { throw 'Administrator approval was declined.' }
    if ($p.ExitCode -ne 0) {
        $msg = if (Test-Path "$homeDir\apply-error.txt") { Get-Content "$homeDir\apply-error.txt" -Raw } else { "exit code $($p.ExitCode)" }
        throw "$Prefix$msg"
    }
}

# Sets a new random admin password for Sunshine (user 'couchlight'), saves it for this Windows user and pins
# Sunshine's public certificate. Needs administrator rights. Does not restart Sunshine.
function Reset-SunshineCredential([string]$Log) {
    $exe = Get-SunshineExe $Log
    $password = New-SunshinePassword
    $p = Start-Process $exe -ArgumentList '--creds', $SunshineUser, $password -WorkingDirectory (Split-Path $exe) -WindowStyle Hidden -Wait -PassThru
    if ($p.ExitCode -ne 0) { throw "sunshine.exe --creds failed (exit code $($p.ExitCode))" }
    $state = Get-Content -LiteralPath (Join-Path (Split-Path $Log -Parent) 'sunshine_state.json') -Raw | ConvertFrom-Json
    if ($state.username -ne $SunshineUser) { throw 'Sunshine did not store the new username.' }
    # A new Sunshine creates its certificate when it first starts.
    $cert = Get-SunshineCert $Log
    for ($i = 0; $i -lt 30 -and !(Test-Path -LiteralPath $cert); $i++) { Start-Sleep 1 }
    Copy-Item -LiteralPath $cert -Destination $pinFile -Force
    Save-SunshineCredential $SunshineUser $password
}

function Write-SunshineConf([string]$Conf, [string[]]$Lines) {
    $text = ($Lines -join "`r`n") + "`r`n"
    [IO.File]::WriteAllText("$Conf.tmp", $text, [Text.UTF8Encoding]::new($false))
    [IO.File]::Move("$Conf.tmp", $Conf, $true)
    $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
    if ($svc) { Restart-Service SunshineService } else { Write-Warning 'SunshineService not found. Restart Sunshine manually.' }
}

$entry = $script:Entry

# PIN window for one pairing request; the watcher opens it when Moonlight starts pairing.
if ($Action -eq 'pair') { . "$PSScriptRoot\src\App.ps1"; Show-PairPrompt $PairingId; return }

# Sunshine's admin page in Couchlight's window (from the tray icon).
if ($Action -eq 'admin') { . "$PSScriptRoot\src\App.ps1"; Open-SunshineAdmin -Standalone; return }

if ($Action -eq 'ui') { Update-LegacyShortcuts; Update-ZipShortcuts; . "$PSScriptRoot\src\App.ps1"; Show-BridgeApp; return }

if ($Action -eq 'inspect') {
    $devices = @(Get-Devices $SunshineLog)
    $guess = Select-LikelyVirtual $devices
    $devices | Format-Table friendly_name,display_name,device_id,@{n='Code';e={Get-DisplayCode $_}},@{n='Likely virtual';e={$_ -eq $guess}}
    Get-Outputs | Format-Table Name,Label,Id,Suggested,Microphone -AutoSize
    "Steam: $(Get-SteamPath $SteamPath)"
    return
}

if ($Action -eq 'setup') {
    if (Test-Running) { throw 'Stop the watcher first.' }
    $all = @(Get-Devices $SunshineLog)
    $i = Select-Entry @($all | ForEach-Object {"$($_.friendly_name)  $($_.device_id)"}) 'Select your VIRTUAL display'
    $device = $all[$i]
    $code = Get-DisplayCode $device
    if (@($all | Where-Object {(Get-DisplayCode $_) -eq $code}).Count -ne 1) { throw 'Duplicate EDID codes' }
    # Sunshine moves all PC audio to this virtual speaker while streaming (usually Steam Streaming Speakers).
    $devices = @(Get-Outputs | Where-Object { !$_.Microphone } | Sort-Object { !$_.Suggested }, Name)
    $labels = @($devices | ForEach-Object {"$($_.Name) $($_.Label)$(if ($_.Suggested) {'  (suggested)'})"}) + "Don't set (Sunshine decides)"
    $i = Select-Entry $labels 'Select the virtual speaker Sunshine streams from'
    $sink = if ($i -lt $devices.Count) { $devices[$i].Id } else { '' }
    $cfg = New-BridgeProfile -Device $device -Log $SunshineLog -Steam (Get-SteamPath $SteamPath) -Width $Width -Height $Height -Hz $Hz `
        -Sink $sink -Focus ([bool]$Focus) -Excludes $script:DefaultExcludes -ExtraRoots @() -Primary ([bool]$Primary) -Codec $Codec
    $lines = Get-SunshineLines ([pscustomobject]$cfg)
    Write-Host ($lines -join [Environment]::NewLine)
    if ((Read-Host 'Save local profile and snippet? Type YES') -cne 'YES') { return }
    Save-BridgeProfile $cfg
    "Saved in $homeDir. Run 'apply' to write these settings to Sunshine (asks for administrator approval)."
    return
}

if ($Action -eq 'status') {
    "Couchlight $BridgeVersion"
    "Profile: $profileFile (exists: $(Test-Path $profileFile))"
    "Running: $(Test-Running)   Login: $(Test-Path $LinkFile)"
    $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
    if ($svc) { "Sunshine: $($svc.Status), starts with Windows: $($svc.StartType -eq 'Automatic')" }
    if (Test-Path $profileFile) { "Sunshine settings: $(Get-ApplyState (Read-Profile))" }
    "Sunshine password saved: $(Test-Path $credFile)"
    if (Test-Path $healthFile) { "Problem: $(Get-Content $healthFile -Raw)" }
    if (Test-Path $eventsFile) { Get-Content $eventsFile -Tail 8 }
    return
}

if ($Action -eq 'stop') { Stop-Bridge; return }

# Programs Couchlight can install (src/Components.ps1). Downloads run as the user; installing needs one approval.
if ($Action -eq 'components') {
    Get-ComponentState | ForEach-Object {
        $c = $script:Components[$_.Key]
        '{0,-24} {1,-16} {2}' -f $c.Name, $c.Version, $(if ($_.Owned) { 'installed by Couchlight' } elseif ($_.Installed) { 'installed' } else { 'not installed' })
    }
    return
}
if ($Action -eq 'components-install') {
    $planFile = Join-Path $homeDir 'components-plan.txt'
    $flag = Join-Path $homeDir 'components-restart.flag'
    $elevatedRun = (Test-Admin) -and (Test-Path -LiteralPath $planFile) -and ((Get-Item -LiteralPath $planFile).LastWriteTime -gt (Get-Date).AddMinutes(-30))
    if (!$elevatedRun) {
        $keys = @($(if ($Only) { $Only -split ',' | ForEach-Object Trim } else { (Get-ComponentState | Where-Object { !$_.Installed }).Key }) | Where-Object { $_ })
        foreach ($k in $keys) { if ($k -notin $script:Components.Keys) { throw "Unknown component: $k" } }
        $keys = @($keys | Where-Object { $k = $_; !(Get-ComponentState | Where-Object { $_.Key -eq $k -and $_.Installed }) })
        if (!$keys) { 'Nothing to install.'; return }
        foreach ($k in $keys) { "Downloading $($script:Components[$k].Name) $($script:Components[$k].Version)"; [void](Save-ComponentDownload $k) }
        [IO.Directory]::CreateDirectory($homeDir) | Out-Null
        Set-Content -LiteralPath $planFile ($keys -join ',')
        Remove-Item -LiteralPath $flag -ErrorAction SilentlyContinue
        try {
            if (Test-Admin) { $elevatedRun = $true } else { Invoke-Elevated $Action ''; "Installed: $(($keys | ForEach-Object { $script:Components[$_].Name }) -join ', ')"; if (Test-Path $flag) { 'Restart Windows to finish.' }; return }
        } finally { if (!$elevatedRun) { Remove-Item -LiteralPath $planFile -ErrorAction SilentlyContinue } }
    }
    try {
        $keys = @((Get-Content -LiteralPath $planFile -Raw).Trim() -split ',' | Where-Object { $_ -in $script:Components.Keys })
        $sunBefore = "$((Read-OwnedRecords | Where-Object Key -eq 'sunshine').InstalledAt)"
        try {
            $result = Install-Components $keys
            if ($result.Restart) { New-Item -ItemType File -Force -Path $flag | Out-Null }
        } finally {
            # A Sunshine that Couchlight just installed gets Couchlight's admin login and a freshly pinned certificate,
            # also when a login file is left over from a removed Sunshine, and also when a later component failed.
            $sunAfter = "$((Read-OwnedRecords | Where-Object Key -eq 'sunshine').InstalledAt)"
            if ($sunAfter -and $sunAfter -ne $sunBefore) {
                Reset-SunshineCredential $SunshineLog
                Restart-Service SunshineService -ErrorAction SilentlyContinue
            }
        }
        Remove-Item -LiteralPath $planFile, "$homeDir\apply-error.txt" -ErrorAction SilentlyContinue
    } catch { $_.Exception.Message | Set-Content "$homeDir\apply-error.txt"; Remove-Item -LiteralPath $planFile -ErrorAction SilentlyContinue; throw }
    return
}
# Removes only what Couchlight installed and is still present (see components-owned.json).
if ($Action -eq 'components-remove') {
    $owned = @(Get-OwnedComponents)
    if (!$owned) { 'Couchlight did not install any component that is still present.'; return }
    $code = Start-ComponentCleanup $owned -Wait
    if ($code -eq 1223) { throw 'Administrator approval was declined.' }
    # The script forgets what it removed and keeps a record of anything it could not remove.
    $left = @(Get-OwnedComponents | ForEach-Object { $_.Key })
    $gone = @($owned | Where-Object { $_.Key -notin $left } | ForEach-Object { $script:Components[$_.Key].Name })
    $kept = @($owned | Where-Object { $_.Key -in $left } | ForEach-Object { $script:Components[$_.Key].Name })
    if ($kept) { throw "Not removed: $($kept -join ', '). Removed: $(if ($gone) { $gone -join ', ' } else { '-' }). See $homeDir\components.log" }
    "Removed: $($gone -join ', ')"
    return
}
# The MSI runs this while Couchlight is being uninstalled: offer to remove what Couchlight installed, nothing else.
if ($Action -eq 'components-uninstall-prompt') {
    $owned = @(Get-OwnedComponents)
    if (!$owned) { return }
    $names = ($owned | ForEach-Object { '• {0} {1}' -f $script:Components[$_.Key].Name, $_.Version }) -join "`n"
    # On top of the uninstall progress window, with No as the default answer.
    Add-Type -Namespace Couchlight -Name Native -MemberDefinition '[DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);'
    $MB_YESNO = 0x4; $MB_ICONQUESTION = 0x20; $MB_DEFBUTTON2 = 0x100; $MB_SETFOREGROUND = 0x10000; $MB_TOPMOST = 0x40000
    # Owned by the uninstall's progress window (when there is one), so it is never hidden behind it.
    $owner = Get-Process msiexec -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero } | Select-Object -First 1
    $hwnd = if ($owner) { $owner.MainWindowHandle } else { [IntPtr]::Zero }
    $answer = [Couchlight.Native]::MessageBoxW($hwnd, (T 'components_uninstall_ask' $names), 'Couchlight', $MB_YESNO -bor $MB_ICONQUESTION -bor $MB_DEFBUTTON2 -bor $MB_SETFOREGROUND -bor $MB_TOPMOST)
    # IDYES. The cleanup waits until Couchlight's own uninstall has finished (by its product code), then asks for approval.
    if ($answer -eq 6) { Start-ComponentCleanup $owned -WaitForProduct $(if ($ProductCode -match '^\{[0-9A-Fa-f-]{36}\}$') { $ProductCode } else { '' }) }
    return
}

# Used by the MSI: close Couchlight before files change, then start the watcher again if it starts with Windows.
if ($Action -eq 'shutdown') { Stop-CouchlightProcesses; return }
if ($Action -eq 'resume') {
    Update-ZipShortcuts
    if ((Read-Profile) -and (Test-OwnShortcut $LinkFile)) { [void](Start-BridgeBackground) }
    return
}

# Start or stop Sunshine, or choose whether it starts with Windows (SunshineService, administrator).
if ($Action -in 'sunshine-start', 'sunshine-stop', 'sunshine-autostart-on', 'sunshine-autostart-off') {
    $change = Get-SunshineServiceChange $Action
    if (!(Get-Service SunshineService -ErrorAction SilentlyContinue)) { throw 'SunshineService not found. Is Sunshine installed as a service?' }
    if (!(Test-Admin)) { Invoke-Elevated $Action; return }
    try {
        if ($change.Kind -eq 'startup') { Set-Service SunshineService -StartupType $change.Value }
        elseif ($change.Value -eq 'Running') { Start-Service SunshineService }
        else { Stop-Service SunshineService -Force }
        Remove-Item "$homeDir\apply-error.txt" -ErrorAction SilentlyContinue
    } catch { $_.Exception.Message | Set-Content "$homeDir\apply-error.txt"; throw }
    return
}

if ($Action -eq 'unapply') {
    if (!(Test-Path $originalConf)) { throw 'No saved original Sunshine settings. Restore your own backup manually.' }
    $cfg = Read-Profile
    $log = if ($cfg) { $cfg.log } else { $SunshineLog }
    $conf = Get-SunshineConf $log
    if (!(Test-Admin)) { Invoke-Elevated 'unapply'; 'Original Sunshine display and audio settings restored.'; return }
    try {
        $merged = Merge-SunshineConfig (Get-Content -LiteralPath $conf) (Get-ManagedLines (Get-Content -LiteralPath $originalConf))
        Write-SunshineConf $conf $merged
        Remove-Item "$homeDir\apply-error.txt" -ErrorAction SilentlyContinue
    } catch { $_.Exception.Message | Set-Content "$homeDir\apply-error.txt"; throw }
    return
}

$cfg = Read-Profile
if (!$cfg) { throw 'Run setup first.' }
if ($Action -eq 'preview') { Get-SunshineLines $cfg; return }

# New random admin password for Sunshine (user 'couchlight'), saved for this Windows user only.
# Also pins Sunshine's public certificate and writes Couchlight's Sunshine settings, then restarts Sunshine once.
if ($Action -eq 'sunshine-password-reset') {
    if (!(Test-Admin)) { Invoke-Elevated $Action; 'Sunshine password reset and Sunshine restarted.'; return }
    try {
        Reset-SunshineCredential $cfg.log
        $conf = Get-SunshineConf $cfg.log
        $current = Get-Content -LiteralPath $conf
        if (!(Test-Path $originalConf)) { $current | Set-Content -LiteralPath $originalConf }
        Write-SunshineConf $conf (Merge-SunshineConfig $current (Get-SunshineLines $cfg))
        Remove-Item "$homeDir\apply-error.txt" -ErrorAction SilentlyContinue
    } catch { $_.Exception.Message | Set-Content "$homeDir\apply-error.txt"; throw }
    return
}

# Pins Sunshine's public certificate after the user typed their existing password into the panel.
if ($Action -eq 'sunshine-trust') {
    if (!(Test-Admin)) { Invoke-Elevated $Action; return }
    try { Copy-Item -LiteralPath (Get-SunshineCert $cfg.log) -Destination $pinFile -Force; Remove-Item "$homeDir\apply-error.txt" -ErrorAction SilentlyContinue }
    catch { $_.Exception.Message | Set-Content "$homeDir\apply-error.txt"; throw }
    return
}

if ($Action -eq 'clients') {
    Get-PairedClients | ForEach-Object { "$($_.name)  $($_.uuid)$(if ($_.enabled -eq $false) { '  (disabled)' })" }
    return
}

if ($Action -eq 'apply') {
    $conf = Get-SunshineConf $cfg.log
    if (!(Test-Path -LiteralPath $conf)) { throw "sunshine.conf not found next to $($cfg.log)" }
    if ((Get-ApplyState $cfg) -eq 'applied') { 'Sunshine already uses these settings.'; return }
    if (!(Test-Admin)) { Invoke-Elevated 'apply'; 'Sunshine settings applied and Sunshine restarted.'; return }
    try {
        $current = Get-Content -LiteralPath $conf
        if (!(Test-Path $originalConf)) { $current | Set-Content -LiteralPath $originalConf }
        Write-SunshineConf $conf (Merge-SunshineConfig $current (Get-SunshineLines $cfg))
        Remove-Item "$homeDir\apply-error.txt" -ErrorAction SilentlyContinue
    } catch { $_.Exception.Message | Set-Content "$homeDir\apply-error.txt"; throw }
    return
}

if ($Action -eq 'start') {
    if (Start-BridgeBackground) { 'Watcher running in the background.' } else { throw "Watcher did not start. See $eventsFile" }
    return
}

if ($Action -eq 'autostart-off') {
    if (Test-Path $LinkFile) {
        if (!(Test-OwnShortcut $LinkFile)) { throw 'Unexpected shortcut target.' }
        Remove-Item -LiteralPath $LinkFile
    }
    'Couchlight no longer starts with Windows.'
    return
}

if ($Action -in 'install','autostart-on') {
    if ($Action -eq 'autostart-on' -and (Test-Path $LinkFile)) { 'Couchlight already starts with Windows.'; return }
    if (Test-Path $LinkFile) { throw 'Login shortcut already exists.' }
    New-BridgeShortcut $LinkFile 'run'
    "Starts at next sign-in. To start now run: pwsh -File .\Couchlight.ps1 start"
    return
}

if ($Action -in 'restore','uninstall') { Stop-Bridge }
$lock = [Threading.Mutex]::new($false, $MutexName)
try {
    try { $owned = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
    if (!$owned) { throw 'A watcher is already running.' }
    if (Test-Path $stopFile) { Remove-Item -LiteralPath $stopFile }
    . "$PSScriptRoot\src\Watcher.ps1"
    if ($Action -eq 'run') { Start-Bridge }
    else {
        if ($cfg.displaySafety -ne $false -and !(Restore-SafeLayout -Force) -and $Action -eq 'restore' -and (Get-StreamDisplay)) {
            throw 'The virtual display is still on. Turn it off in Windows Display settings.'
        }
        if ($Action -eq 'uninstall' -and (Test-Path $LinkFile)) {
            if (!(Test-OwnShortcut $LinkFile)) { throw 'Unexpected shortcut target.' }
            Remove-Item -LiteralPath $LinkFile
            'Login shortcut removed. Profile retained. Run unapply to restore the original Sunshine settings.'
        }
    }
} finally {
    if ($owned) { $lock.ReleaseMutex() }
    $lock.Dispose()
}
