# SPDX-License-Identifier: GPL-3.0-or-later
# Shared state and helpers for the command line, the watcher and the UI.
$script:BridgeVersion = '0.8.0-preview'
$script:AppRoot = Split-Path $PSScriptRoot -Parent
$script:Entry = Join-Path $script:AppRoot 'Couchlight.ps1'
$script:MutexName = 'Local\Couchlight-v1'
$script:LinkFile = Join-Path ([Environment]::GetFolderPath('Startup')) 'Couchlight.lnk'
$script:IconFile = Join-Path $script:AppRoot 'assets\Couchlight.ico'
# Present when Couchlight was installed with the MSI: shortcuts start it instead of pwsh, so no console window flashes.
$script:Launcher = Join-Path $script:AppRoot 'Couchlight.exe'
. "$PSScriptRoot\I18n.ps1"
. "$PSScriptRoot\Components.ps1"
$script:SunshineUser = 'couchlight'
$script:SunshineUrl = 'https://localhost:47990'
# Microsoft's WebView2 SDK, downloaded from nuget.org on first use of the built-in admin window (not bundled).
# The package hash is the SHA-512 nuget.org publishes for this version; the DLLs must carry Microsoft's signature.
$script:WebViewSdk = @{
    Version = '1.0.4370.26'
    Url     = 'https://api.nuget.org/v3-flatcontainer/microsoft.web.webview2/1.0.4370.26/microsoft.web.webview2.1.0.4370.26.nupkg'
    Sha512  = '6y+vmgBDP/1YeSZiQt9JRSj3w5ffdiL/uu/SwIQ3hSgyvqcnRGunhOvwGGG5WOrDp150G6MP8JjRG8AtW5FZ5w=='
    Files   = [ordered]@{
        'lib_manual/netcoreapp3.0/Microsoft.Web.WebView2.Core.dll'     = 'Microsoft.Web.WebView2.Core.dll'
        'lib_manual/netcoreapp3.0/Microsoft.Web.WebView2.WinForms.dll' = 'Microsoft.Web.WebView2.WinForms.dll'
        'runtimes/win-x64/native/WebView2Loader.dll'                   = 'WebView2Loader.dll'
        'LICENSE.txt'                                                  = 'LICENSE.txt'
    }
}

function Initialize-BridgePaths([string]$Dir) {
    if (!$Dir) {
        # 0.2.0 and earlier used LivingRoomBridge; keep using it until the user moves it.
        $Dir = Join-Path $env:LOCALAPPDATA 'Couchlight'
        $legacy = Join-Path $env:LOCALAPPDATA 'LivingRoomBridge'
        if (!(Test-Path -LiteralPath $Dir) -and (Test-Path -LiteralPath $legacy)) { $Dir = $legacy }
    }
    $script:homeDir = $Dir
    $script:profileFile = Join-Path $Dir 'settings.json'
    $script:stopFile = Join-Path $Dir 'stop.request'
    $script:healthFile = Join-Path $Dir 'health.txt'
    $script:sessionFlag = Join-Path $Dir 'session.flag'
    $script:eventsFile = Join-Path $Dir 'events.log'
    $script:pendingFile = Join-Path $Dir 'pairing-pending.json'
    $script:originalConf = Join-Path $Dir 'sunshine-original.conf'
    # Sunshine admin password (DPAPI, this Windows user only) and a copy of Sunshine's public certificate to pin.
    $script:credFile = Join-Path $Dir 'sunshine-cred.bin'
    $script:pinFile = Join-Path $Dir 'sunshine-cert.pem'
    $script:sdkDir = Join-Path $Dir "webview2-sdk\$($script:WebViewSdk.Version)"
    $script:webDataDir = Join-Path $Dir 'webview'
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
function Get-SunshineExe([string]$Log) { Join-Path (Split-Path (Split-Path $Log -Parent) -Parent) 'sunshine.exe' }
function Get-SunshineCert([string]$Log) { Join-Path (Split-Path $Log -Parent) 'credentials\cacert.pem' }

$script:CredEntropy = [Text.Encoding]::UTF8.GetBytes('Couchlight.Sunshine')
function Save-SunshineCredential([string]$User, [string]$Password) {
    [IO.Directory]::CreateDirectory($script:homeDir) | Out-Null
    $plain = [Text.Encoding]::UTF8.GetBytes((@{ user = $User; password = $Password } | ConvertTo-Json -Compress))
    $sealed = [Security.Cryptography.ProtectedData]::Protect($plain, $script:CredEntropy, 'CurrentUser')
    [IO.File]::WriteAllBytes("$($script:credFile).tmp", $sealed)
    [IO.File]::Move("$($script:credFile).tmp", $script:credFile, $true)
}
function Read-SunshineCredential {
    if (!(Test-Path -LiteralPath $script:credFile)) { return $null }
    $plain = [Security.Cryptography.ProtectedData]::Unprotect([IO.File]::ReadAllBytes($script:credFile), $script:CredEntropy, 'CurrentUser')
    [Text.Encoding]::UTF8.GetString($plain) | ConvertFrom-Json
}

# Calls Sunshine's local admin API with the saved password, trusting only the pinned Sunshine certificate.
function Invoke-SunshineApi([string]$Method, [string]$Path, $Body, $Credential, [int]$TimeoutSeconds = 10) {
    if (!$Credential) { $Credential = Read-SunshineCredential }
    if (!$Credential) { throw (T 'err_no_password') }
    if (!(Test-Path -LiteralPath $script:pinFile)) { throw (T 'err_cert_not_trusted') }
    if (!('SunshineApi' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'SunshineApi.cs') }
    $json = if ($null -ne $Body) { ConvertTo-Json -InputObject $Body -Compress } else { $null }
    try { $r = [SunshineApi]::Send($Method, $script:SunshineUrl, $Path, $Credential.user, $Credential.password, $script:pinFile, $json, $TimeoutSeconds) }
    catch { throw (T 'err_unreachable' $_.Exception.InnerException.Message) }
    if ($r.Status -eq 401) { throw (T 'err_rejected') }
    if ($r.Status -ge 400) { throw (T 'err_api_failed' $Path $r.Status $r.Body) }
    if ($r.Body) { $r.Body | ConvertFrom-Json } else { $null }
}
function Test-WebViewSdk {
    foreach ($name in $script:WebViewSdk.Files.Values) { if (!(Test-Path -LiteralPath (Join-Path $script:sdkDir $name))) { return $false } }
    $true
}

function Install-WebViewSdk {
    $work = Join-Path ([IO.Path]::GetTempPath()) ('couchlight-sdk-' + [guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    try {
        $pkg = Join-Path $work 'sdk.nupkg'
        Invoke-WebRequest -Uri $script:WebViewSdk.Url -OutFile $pkg -UseBasicParsing
        $hash = [Convert]::ToBase64String([Security.Cryptography.SHA512]::HashData([IO.File]::ReadAllBytes($pkg)))
        if ($hash -ne $script:WebViewSdk.Sha512) { throw (T 'err_sdk_hash') }
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $zip = [IO.Compression.ZipFile]::OpenRead($pkg)
        $stage = Join-Path $work 'out'; [void][IO.Directory]::CreateDirectory($stage)
        try {
            foreach ($entry in $script:WebViewSdk.Files.GetEnumerator()) {
                $item = $zip.GetEntry($entry.Key); if (!$item) { throw "WebView2 SDK is missing $($entry.Key)" }
                [IO.Compression.ZipFileExtensions]::ExtractToFile($item, (Join-Path $stage $entry.Value), $true)
            }
        } finally { $zip.Dispose() }
        foreach ($dll in Get-ChildItem $stage -Filter *.dll) {
            $sig = Get-AuthenticodeSignature -LiteralPath $dll.FullName
            if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(^|, )CN=Microsoft Corporation(,|$)') { throw (T 'err_sdk_signature' $dll.Name) }
        }
        if (Test-Path -LiteralPath $script:sdkDir) { Remove-Item -LiteralPath $script:sdkDir -Recurse -Force }
        [void][IO.Directory]::CreateDirectory((Split-Path $script:sdkDir -Parent))
        Move-Item -LiteralPath $stage -Destination $script:sdkDir
    } finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}

# Compiles the admin window against the downloaded SDK (once per process) and returns a new window.
function New-SunshineAdminWindow([string]$Title) {
    $cred = Read-SunshineCredential
    if (!$cred) { throw (T 'err_no_password') }
    if (!(Test-Path -LiteralPath $script:pinFile)) { throw (T 'err_cert_not_trusted') }
    if (!('SunshineAdminWindow' -as [type])) {
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $refs = @('Microsoft.Web.WebView2.Core.dll', 'Microsoft.Web.WebView2.WinForms.dll') | ForEach-Object { Join-Path $script:sdkDir $_ }
        foreach ($r in $refs) { Add-Type -Path $r }
        $framework = 'System.Windows.Forms', 'System.Windows.Forms.Primitives', 'System.Drawing', 'System.Drawing.Primitives', 'System.ComponentModel',
            'System.ComponentModel.Primitives', 'System.ComponentModel.TypeConverter', 'System.Diagnostics.Process', 'System.Memory', 'System.Runtime',
            'System.Runtime.InteropServices', 'System.Private.Uri', 'System.Threading.Tasks', 'System.Security.Cryptography', 'netstandard', 'mscorlib', 'System', 'System.Core'
        Add-Type -Path (Join-Path $PSScriptRoot 'webview\SunshineAdminWindow.cs') -ReferencedAssemblies ($refs + $framework) -IgnoreWarnings -WarningAction SilentlyContinue
    }
    $w = [SunshineAdminWindow]::new($script:SunshineUrl, $cred.user, $cred.password, $script:pinFile, $script:webDataDir, $Title)
    if (Test-Path $script:IconFile) { $w.Icon = [Drawing.Icon]::new($script:IconFile) }
    $w
}

function Get-PairedClients { @((Invoke-SunshineApi GET '/api/clients/list').named_certs) }
function Get-PendingPairings { @((Invoke-SunshineApi GET '/api/pin').pairings) }
function Submit-PairingPin([string]$PairingId, [string]$Pin, [string]$Name) {
    Test-PairingInput $PairingId $Pin $Name
    # Sunshine answers only after the client finishes pairing or gives up (up to its 10 s ping timeout).
    [bool](Invoke-SunshineApi POST '/api/pin' @{ pairing_id = $PairingId; pin = $Pin; name = $Name } $null 30).status
}
function Remove-PairedClient([string]$Uuid) { [bool](Invoke-SunshineApi POST '/api/clients/unpair' @{ uuid = $Uuid }).status }
# Refuses a waiting request; Moonlight is told the operator cancelled it.
function Deny-PairingRequest([string]$PairingId) {
    if ($PairingId -notmatch '^[0-9a-fA-F]{32}$') { throw 'Invalid pairing request id' }
    [bool](Invoke-SunshineApi DELETE '/api/pin' @{ pairing_id = $PairingId }).status
}
# A paused client stays paired but cannot connect; pausing ends its stream. Sunshine before 2025 has no such switch.
function Set-PairedClientEnabled([string]$Uuid, [bool]$Enabled) {
    [bool](Invoke-SunshineApi POST '/api/clients/update' @{ uuid = $Uuid; enabled = $Enabled }).status
}
function Test-ClientPaused($Client) { $Client.PSObject.Properties['enabled'] -and $Client.enabled -eq $false }

# The watcher keeps the waiting requests here, with when it first saw each, for the countdown and the control panel.
function Read-PendingPairingFile {
    if (!(Test-Path -LiteralPath $script:pendingFile)) { return @() }
    $item = Get-Item -LiteralPath $script:pendingFile
    if (([DateTime]::UtcNow - $item.LastWriteTimeUtc).TotalSeconds -gt 30) { return @() }  # watcher gone
    try { @(Get-Content -LiteralPath $script:pendingFile -Raw | ConvertFrom-Json) | Where-Object { $_ -and $_.id -match '^[0-9a-fA-F]{32}$' } } catch { @() }
}

function New-BridgeProfile {
    param($Device, [string]$Log, [string]$Steam, [int]$Width, [int]$Height, [decimal]$Hz,
          [string]$Sink, [bool]$Focus, [string[]]$Excludes, [string[]]$ExtraRoots, [bool]$DisplaySafety = $true, [bool]$Primary = $false, [string]$Codec = 'auto')
    $code = Get-DisplayCode $Device
    if (!$Steam -or !(Test-Path -LiteralPath (Join-Path $Steam 'steam.exe'))) { throw 'Steam was not found. Pass -SteamPath with your Steam installation folder.' }
    $cfg = [ordered]@{
        schema = 3; log = $Log; steam = $Steam; displayCode = $code; displayId = $Device.device_id
        width = $Width; height = $Height; hz = [double]$Hz; sink = $Sink
        focus = $Focus; extraRoots = @($ExtraRoots | Where-Object { $_ }); excludes = @($Excludes | Where-Object { $_ })
        displaySafety = $DisplaySafety; primary = $Primary; codec = $Codec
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

# Starts another Couchlight process (watcher, PIN window, admin page). Couchlight.exe when installed, so no console flashes.
function Start-CouchlightProcess([string[]]$Arguments) {
    if (Test-Path -LiteralPath $script:Launcher) { Start-Process $script:Launcher -ArgumentList $Arguments; return }
    Start-Process (Get-PwshPath) -WindowStyle Hidden -ArgumentList (@(
        '-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$($script:Entry)`"") + $Arguments)
}

function Start-BridgeBackground {
    if (Test-Running) { return $true }
    Start-CouchlightProcess @('run')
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
    if (Test-Path -LiteralPath $script:Launcher) {
        $link.TargetPath = $script:Launcher
        $link.Arguments = $Action
    } else {
        $link.TargetPath = Get-PwshPath
        $link.Arguments = "-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$($script:Entry)`" $Action"
    }
    $link.WorkingDirectory = $script:AppRoot
    $link.WindowStyle = 7
    if (Test-Path -LiteralPath $script:IconFile) { $link.IconLocation = "$($script:IconFile),0" }
    $link.Description = 'Couchlight'
    $link.Save()
}

function Test-OwnShortcut([string]$Path) {
    if (!(Test-Path -LiteralPath $Path)) { return $false }
    $link = (New-Object -ComObject WScript.Shell).CreateShortcut($Path)
    $link.Arguments.Contains($script:Entry) -or $link.TargetPath -eq $script:Launcher
}

# After an MSI install, point Couchlight shortcuts made by a ZIP copy (pwsh + some Couchlight.ps1) at Couchlight.exe.
function Update-ZipShortcuts {
    if (!(Test-Path -LiteralPath $script:Launcher)) { return }
    $shell = New-Object -ComObject WScript.Shell
    $links = @(@($script:LinkFile, 'run'), @((Join-Path ([Environment]::GetFolderPath('Desktop')) 'Couchlight.lnk'), 'ui'))
    foreach ($l in $links) {
        if (!(Test-Path -LiteralPath $l[0])) { continue }
        $link = $shell.CreateShortcut($l[0])
        if ($link.TargetPath -eq $script:Launcher -or $link.Arguments -notmatch '\\Couchlight\.ps1"') { continue }
        New-BridgeShortcut $l[0] $l[1]
    }
}

# Closes every Couchlight window and the watcher of this copy, so the installer can replace or remove its files.
function Stop-CouchlightProcesses {
    try { Stop-Bridge } catch { }
    $mine = $script:Entry.ToLowerInvariant()
    Get-CimInstance Win32_Process -Filter "Name='pwsh.exe'" | Where-Object {
        $_.ProcessId -ne $PID -and $_.CommandLine -and $_.CommandLine.ToLowerInvariant().Contains($mine)
    } | ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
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
