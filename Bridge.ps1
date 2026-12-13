#requires -Version 7.4
[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [ValidateSet('setup','inspect','status','run','stop','restore','install','uninstall','preview')]
    [string]$Action='status',
    [string]$SunshineLog = "$env:ProgramFiles\Sunshine\config\sunshine.log",
    [string]$SteamPath,
    [ValidateRange(320,16384)][int]$Width=2560,
    [ValidateRange(200,16384)][int]$Height=1440,
    [ValidateRange(1,500)][int]$Hz=60,
    [switch]$Audio,
    [switch]$Focus
)
$ErrorActionPreference='Stop'
if (!$IsWindows -or [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -ne 'X64') {
    throw 'Use PowerShell 7.4+ x64 on Windows.'
}
. "$PSScriptRoot\src\Core.ps1"
$homeDir=Join-Path $env:LOCALAPPDATA 'LivingRoomBridge'
$profileFile="$homeDir\settings.json"
$journal="$homeDir\routes.json"
$normal="$homeDir\outputs.json"
$stopFile="$homeDir\stop.request"
$linkFile=Join-Path ([Environment]::GetFolderPath('Startup')) 'LivingRoom Bridge.lnk'
$entry=$PSCommandPath
$mutexName='Local\LivingRoomBridge-v1'
function Test-Running {
    $lock=$null
    if ([Threading.Mutex]::TryOpenExisting($mutexName,[ref]$lock)) { $lock.Dispose(); return $true }
    $false
}
function Get-Outputs {
    Get-ChildItem 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render' |
        Where-Object { $_.GetValue('DeviceState') -eq 1 } | ForEach-Object {
            $p=Get-Item -LiteralPath "$($_.PSPath)\Properties"
            [pscustomobject]@{
                Name=$p.GetValue('{b3f8fa53-0004-438e-9003-51a46e139bfc},6')
                Label=$p.GetValue('{a45c254e-df1c-4efd-8020-67d146a850e0},2')
                Id="{0.0.0.00000000}.$($_.PSChildName)"
            }
        }
}
function Save-Json($Object,[string]$Path) {
    ConvertTo-Json -InputObject $Object -Depth 8 | Set-Content -LiteralPath "$Path.tmp"
    [IO.File]::Move("$Path.tmp",$Path,$true)
}
function Select-Entry($Items,[string]$Message) {
    if (!$Items.Count) { throw 'No devices found.' }
    for ($i=0;$i -lt $Items.Count;$i++) { Write-Host "[$i] $($Items[$i])" }
    $choice=Read-Host $Message
    if ($choice -notmatch '^\d+$' -or [int]$choice -ge $Items.Count) { throw 'Invalid selection' }
    [int]$choice
}
function Stop-Bridge {
    if (!(Test-Running)) { return }
    New-Item -ItemType File -Path $stopFile -Force | Out-Null
    for ($n=0;$n -lt 40 -and (Test-Running);$n++) { Start-Sleep -Milliseconds 250 }
    if (Test-Running) { throw 'Watcher still busy. Retry after it exits.' }
}
function Get-Devices {
    $text=Get-Content -LiteralPath $SunshineLog -Raw
    @(Read-DisplayCatalog $text) | Where-Object edid
}
function Get-SteamPath {
    if ($SteamPath) { return $SteamPath }
    (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath -replace '/','\'
}
if ($Action -eq 'inspect') {
    Get-Devices | Format-Table friendly_name,display_name,device_id,@{n='Code';e={Get-DisplayCode $_}}
    Get-Outputs | Format-Table -AutoSize
    "Steam: $(Get-SteamPath)"
    return
}
if ($Action -eq 'setup') {
    if ((Test-Running) -or (Test-Path $normal) -or ((Test-Path $journal) -and
        (Get-Content $journal -Raw | ConvertFrom-Json -AsHashtable).Count)) { throw 'Stop and restore the previous profile first.' }
    $all=@(Get-Devices)
    $i=Select-Entry @($all | ForEach-Object {"$($_.friendly_name)  $($_.device_id)"}) 'Select your VIRTUAL display'
    $device=$all[$i]
    $code=Get-DisplayCode $device
    if (@($all | Where-Object {(Get-DisplayCode $_) -eq $code}).Count -ne 1) { throw 'Duplicate EDID codes' }
    $steam=Get-SteamPath
    if (!$steam -or !(Test-Path -LiteralPath "$steam\steam.exe")) { throw 'Pass -SteamPath with your Steam installation folder.' }
    $sink=''
    if ($Audio) {
        Add-Type -Path "$PSScriptRoot\src\Endpoint.cs"
        $devices=@(Get-Outputs)
        $i=Select-Entry @($devices | ForEach-Object {"$($_.Name) $($_.Label) $($_.Id)"}) 'Select a virtual playback endpoint for Sunshine'
        $sink=$devices[$i].Id
        foreach($role in 0,1,2){if ([LivingRoom]::Endpoint($role) -eq $sink){throw 'Disconnect first and select a different local default playback device.'}}
    }
    $cfg=[ordered]@{schema=1; log=$SunshineLog; steam=$steam; displayCode=$code; displayId=$device.device_id
        width=$Width; height=$Height; hz=$Hz; audio=[bool]$Audio; sink=$sink; focus=[bool]$Focus; extraRoots=@()}
    $lines=Get-SunshineLines $cfg
    $lines | Out-Host
    if ((Read-Host 'Save local profile and snippet only? Type YES') -cne 'YES') {return}
    [IO.Directory]::CreateDirectory($homeDir) | Out-Null
    if (Test-Path $profileFile) {Copy-Item $profileFile "$profileFile.bak" -Force}
    Save-Json $cfg $profileFile
    $lines | Set-Content -LiteralPath "$homeDir\sunshine-snippet.txt"
    "Saved in $homeDir. Merge the snippet manually before starting the watcher."
    return
}
if ($Action -eq 'status') {
    "Profile: $profileFile (exists: $(Test-Path $profileFile))"
    "Running: $(Test-Running)   Login: $(Test-Path $linkFile)"
    if (Test-Path "$homeDir\events.log") {Get-Content "$homeDir\events.log" -Tail 8}
    return
}
if ($Action -eq 'stop') {Stop-Bridge;return}
if (!(Test-Path $profileFile)) {throw 'Run setup first.'}
$cfg=Get-Content -LiteralPath $profileFile -Raw | ConvertFrom-Json
Test-Settings $cfg
if ($Action -eq 'preview') {Get-SunshineLines $cfg;return}
if ($Action -eq 'install') {
    if (Test-Path $linkFile) {throw 'Login shortcut already exists.'}
    $link=(New-Object -ComObject WScript.Shell).CreateShortcut($linkFile)
    $link.TargetPath="$PSHOME\pwsh.exe"
    $link.Arguments='-NoProfile -NonInteractive -WindowStyle Hidden -File "'+$entry+'" run'
    $link.WorkingDirectory=$PSScriptRoot
    $link.WindowStyle=7
    $link.Save()
    "Starts at next sign-in. To test now run: pwsh -File .\Bridge.ps1 run"
    return
}
if ($Action -in 'restore','uninstall') {Stop-Bridge}
$lock=[Threading.Mutex]::new($false,$mutexName)
try {
    try {$owned=$lock.WaitOne(0)} catch [Threading.AbandonedMutexException] {$owned=$true}
    if (!$owned) {throw 'A watcher is already running.'}
    if (Test-Path $stopFile) {Remove-Item -LiteralPath $stopFile}
    . "$PSScriptRoot\src\Watcher.ps1"
    if ($Action -eq 'run') {Start-Bridge}
    else {
        Restore-Routes
        if ($saved.Count -or (Test-Path $normal)) {throw 'Pending audio restores. Open affected apps while offline and retry restore.'}
        if ($Action -eq 'uninstall' -and (Test-Path $linkFile)) {
            $shortcut=(New-Object -ComObject WScript.Shell).CreateShortcut($linkFile)
            if (!$shortcut.Arguments.Contains($entry)) {throw 'Unexpected shortcut target.'}
            Remove-Item -LiteralPath $linkFile
            'Login shortcut removed. Profile retained. Undo Sunshine settings separately.'
        }
    }
} finally {
    if ($owned) {$lock.ReleaseMutex()}
    $lock.Dispose()
}
