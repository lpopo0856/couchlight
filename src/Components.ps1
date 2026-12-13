# SPDX-License-Identifier: GPL-3.0-or-later
# Programs Couchlight can install for the user: Sunshine, Virtual Display Driver (VDD) and ViGEmBus.
# Nothing is bundled. Each Couchlight version pins one official release of each, by URL, SHA-256 and publisher
# signature; a download that does not match is never run. Programs already on the PC are left alone. What
# Couchlight itself installed is recorded in components-owned.json, so uninstalling Couchlight can offer to remove
# exactly those (and nothing it did not install).

$script:Components = [ordered]@{
    sunshine = [ordered]@{
        Name    = 'Sunshine'
        Version = '2026.914.233613'
        License = 'GPL-3.0'
        Source  = 'https://github.com/SunshineStream/Sunshine/releases/tag/v2026.914.233613'
        Url     = 'https://github.com/SunshineStream/Sunshine/releases/download/v2026.914.233613/Sunshine-Windows-AMD64-installer.msi'
        File    = 'Sunshine-Windows-AMD64-installer.msi'
        Sha256  = '1d7fed8beecd5889dc7ff14cf9f42d6d38f37c3066c13c6c2a5f4e91847e0ccf'
        Signer  = 'CN=David Lane'                       # LizardByte maintainer who signs the Windows installer
    }
    vdd = [ordered]@{
        Name    = 'Virtual Display Driver'
        Version = '26.12.3'
        License = 'MIT'
        Source  = 'https://github.com/VirtualDrivers/Virtual-Display-Driver/releases/tag/26.12.3'
        Url     = 'https://github.com/VirtualDrivers/Virtual-Display-Driver/releases/download/26.12.3/VirtualDisplayDriver-x64.Driver.Only.zip'
        File    = 'VirtualDisplayDriver-x64.Driver.Only.zip'
        Sha256  = '9238068c6288e05445381e7bfb111d71e1a554d44f5f9293d5156d181c83c066'
        Signer  = 'CN=SignPath Foundation'              # checked on MttVDD.cat and MttVDD.dll inside the ZIP
    }
    vigembus = [ordered]@{
        Name    = 'ViGEmBus'
        Version = '1.22.0'
        License = 'BSD-3-Clause'
        Source  = 'https://github.com/nefarius/ViGEmBus/releases/tag/v1.22.0'
        Url     = 'https://github.com/nefarius/ViGEmBus/releases/download/v1.22.0/ViGEmBus_1.22.0_x64_x86_arm64.exe'
        File    = 'ViGEmBus_1.22.0_x64_x86_arm64.exe'
        Sha256  = '89220a7865076b342892f98865f3499fb7c4cfd673159e89d352c360fd014c6a'
        Signer  = 'CN=Nefarius Software Solutions e.U.'
    }
}
$script:VddHardwareId = 'Root\MttVDD'
$script:VddSettingsDir = 'C:\VirtualDisplayDriver'

function Get-OwnedFile { Join-Path $script:homeDir 'components-owned.json' }
function Get-DownloadDir { Join-Path $script:homeDir 'downloads' }

function Get-UninstallEntries {
    $keys = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName } |
        ForEach-Object { [pscustomobject]@{ Name = $_.DisplayName; Version = $_.DisplayVersion; Code = $_.PSChildName; Date = [string]$_.InstallDate } }
}

function Get-VddDevices {
    @(Get-CimInstance Win32_PnPEntity -Filter "PNPClass='Display'" -ErrorAction SilentlyContinue |
        Where-Object { $_.HardwareID -contains $script:VddHardwareId })
}

# Installed state of every component, whoever installed it.
function Get-ComponentState {
    $entries = @(Get-UninstallEntries)
    $owned = @(Get-OwnedComponents)
    foreach ($key in $script:Components.Keys) {
        $installed = switch ($key) {
            'sunshine' { [bool](Get-Service SunshineService -ErrorAction SilentlyContinue) -or [bool]($entries | Where-Object Name -eq 'Sunshine') }
            'vdd'      { (Get-VddDevices).Count -gt 0 }
            'vigembus' { [bool](Get-Service ViGEmBus -ErrorAction SilentlyContinue) }
        }
        [pscustomobject]@{ Key = $key; Installed = $installed; Owned = [bool]($owned | Where-Object Key -eq $key) }
    }
}

# --- What Couchlight installed --------------------------------------------------------------------------------

function Read-OwnedRecords {
    $file = Get-OwnedFile
    if (!(Test-Path -LiteralPath $file)) { return @() }
    try { @(Get-Content -LiteralPath $file -Raw | ConvertFrom-Json) } catch { @() }
}

function Save-OwnedRecords($Records) {
    [IO.Directory]::CreateDirectory($script:homeDir) | Out-Null
    $file = Get-OwnedFile
    if (!@($Records).Count) { Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue; return }
    ConvertTo-Json -InputObject @($Records) -Depth 4 | Set-Content -LiteralPath $file -Encoding utf8
}

function Test-OwnedRecord($Record) {
    switch ($Record.Key) {
        { $_ -in 'sunshine', 'vigembus' } { return $Record.ProductCode -is [string] -and $Record.ProductCode -match '^\{[0-9A-Fa-f-]{36}\}$' }
        'vdd' { return $Record.InstanceId -is [string] -and $Record.InfName -is [string] -and $Record.InstanceId -match '^ROOT\\[A-Za-z0-9_]+\\\d{4}$' -and $Record.InfName -match '^oem\d+\.inf$' }
    }
    $false
}

# Records of components Couchlight installed that are still on the PC. Anything removed meanwhile is dropped.
function Get-OwnedComponents {
    foreach ($r in Read-OwnedRecords) {
        if (!(Test-OwnedRecord $r)) { continue }
        $present = switch ($r.Key) {
            'vdd' { [bool](Get-CimInstance Win32_PnPEntity -Filter "DeviceID='$($r.InstanceId -replace '\\', '\\')'" -ErrorAction SilentlyContinue) }
            # Same product code and the same install date: a copy the user reinstalled later is not Couchlight's.
            default { (Get-MsiProductState $r.ProductCode) -eq 5 -and (!$r.InstallDate -or (Get-MsiInstallDate $r.ProductCode) -eq $r.InstallDate) }
        }
        if ($present) { $r }
    }
}

# --- Download and verify (as the user) ------------------------------------------------------------------------

function Test-ComponentSignature([string]$Path, [string]$Signer) {
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    $sig.Status -eq 'Valid' -and $sig.SignerCertificate.Subject -match "(^|, )$([regex]::Escape($Signer))(,|$)"
}

# Checks one downloaded file: hash always; publisher signature on the file (MSI/EXE) or on the driver inside (ZIP).
function Test-ComponentFile([string]$Key, [string]$Path) {
    $c = $script:Components[$Key]
    if ((Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash -ne $c.Sha256) { throw (T 'err_component_hash' $c.Name) }
    if ($Key -eq 'vdd') {
        $tmp = Join-Path ([IO.Path]::GetTempPath()) "couchlight-vdd-$PID-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
        try {
            Expand-Archive -LiteralPath $Path -DestinationPath $tmp
            foreach ($f in 'MttVDD.cat', 'MttVDD.dll', 'MttVDD.inf') { if (!(Test-Path (Join-Path $tmp $f))) { throw (T 'err_component_signature' $c.Name) } }
            foreach ($f in 'MttVDD.cat', 'MttVDD.dll') { if (!(Test-ComponentSignature (Join-Path $tmp $f) $c.Signer)) { throw (T 'err_component_signature' $c.Name) } }
        } finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
    } elseif (!(Test-ComponentSignature $Path $c.Signer)) { throw (T 'err_component_signature' $c.Name) }
}

function Save-ComponentDownload([string]$Key) {
    $c = $script:Components[$Key]
    $dir = Get-DownloadDir; [IO.Directory]::CreateDirectory($dir) | Out-Null
    $path = Join-Path $dir $c.File
    if (!(Test-Path -LiteralPath $path) -or (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $c.Sha256) {
        $part = "$path.part"
        $ProgressPreference = 'SilentlyContinue'
        Invoke-WebRequest -Uri $c.Url -OutFile $part -UseBasicParsing
        Move-Item -LiteralPath $part -Destination $path -Force
    }
    Test-ComponentFile $Key $path
    $path
}

# --- Install (elevated) ---------------------------------------------------------------------------------------

# Windows Installer's own view of a product: 5 = installed (for this user or the machine).
function Get-MsiProductState([string]$Code) { [int](New-Object -ComObject WindowsInstaller.Installer).ProductState($Code) }
function Get-MsiInstallDate([string]$Code) { try { [string](New-Object -ComObject WindowsInstaller.Installer).ProductInfo($Code, 'InstallDate') } catch { '' } }

function Get-MsiProductCode([string]$Path) {
    $db = (New-Object -ComObject WindowsInstaller.Installer).OpenDatabase($Path, 0)
    try {
        $view = $db.OpenView("SELECT Value FROM Property WHERE Property = 'ProductCode'"); [void]$view.Execute()
        $code = [string]$view.Fetch().StringData(1); [void]$view.Close()
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($view)
    } finally { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($db) }   # closes the file
    $code
}

function Invoke-Installer([string]$Name, [string]$File, [string[]]$Arguments, [string]$Log) {
    $p = Start-Process $File -ArgumentList $Arguments -Wait -PassThru -WindowStyle Hidden
    if ($p.ExitCode -notin 0, 3010) { throw (T 'err_component_failed' $Name $p.ExitCode $Log) }
    $p.ExitCode -eq 3010
}

# Runs as administrator. Copies each verified download into a folder only administrators can change, checks it
# again there, installs it silently and records what was installed. Returns $true when Windows wants a restart.
function Install-Components([string[]]$Keys) {
    $work = Join-Path $env:WINDIR "Temp\Couchlight-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $work | Out-Null
    $log = Join-Path $script:homeDir 'components.log'
    $records = [Collections.Generic.List[object]]::new(@(Read-OwnedRecords))
    $restart = $false
    try {
        foreach ($key in $Keys) {
            $c = $script:Components[$key]
            $src = Join-Path (Get-DownloadDir) $c.File
            $file = Join-Path $work $c.File
            Copy-Item -LiteralPath $src -Destination $file
            Test-ComponentFile $key $file
            Add-Content -LiteralPath $log "$(Get-Date -Format s) Installing $($c.Name) $($c.Version)"
            $record = [ordered]@{ Key = $key; Version = $c.Version; InstalledAt = (Get-Date -Format s) }
            switch ($key) {
                'sunshine' {
                    $msiLog = Join-Path $script:homeDir 'sunshine-install.log'
                    $restart = (Invoke-Installer $c.Name 'msiexec.exe' @('/i', "`"$file`"", '/qn', '/norestart', '/l*v', "`"$msiLog`"") $msiLog) -or $restart
                    $record.ProductCode = Get-MsiProductCode $file
                }
                'vigembus' {
                    $before = @(Get-UninstallEntries).Code
                    $restart = (Invoke-Installer $c.Name $file @('/exenoui', '/qn', '/norestart') $log) -or $restart
                    $new = Get-UninstallEntries | Where-Object { $_.Code -notin $before -and $_.Name -match 'ViGEm' } | Select-Object -First 1
                    if (!$new -or !(Get-Service ViGEmBus -ErrorAction SilentlyContinue)) { throw (T 'err_component_failed' $c.Name '-' $log) }
                    $record.ProductCode = $new.Code
                }
                'vdd' {
                    $dir = Join-Path $work 'vdd'
                    Expand-Archive -LiteralPath $file -DestinationPath $dir
                    # The driver reads its settings from C:\VirtualDisplayDriver. Keep a file the user already has.
                    $record.SettingsCreated = !(Test-Path -LiteralPath $script:VddSettingsDir)
                    if (!(Test-Path -LiteralPath (Join-Path $script:VddSettingsDir 'vdd_settings.xml'))) {
                        New-Item -ItemType Directory -Force -Path $script:VddSettingsDir | Out-Null
                        Copy-Item -LiteralPath (Join-Path $dir 'vdd_settings.xml') -Destination $script:VddSettingsDir
                    }
                    if (!('DeviceSetup' -as [type])) { Add-Type -Path (Join-Path $PSScriptRoot 'DeviceSetup.cs') }
                    $reboot = $false
                    $record.InstanceId = [DeviceSetup]::CreateRootDevice((Join-Path $dir 'MttVDD.inf'), $script:VddHardwareId, [ref]$reboot)
                    $restart = $restart -or $reboot
                    $driver = Get-CimInstance Win32_PnPSignedDriver -Filter "DeviceID='$($record.InstanceId -replace '\\', '\\')'" | Select-Object -First 1
                    $record.InfName = $driver.InfName
                }
            }
            if ($record.ProductCode) { $record.InstallDate = Get-MsiInstallDate $record.ProductCode }
            $records.RemoveAll([Predicate[object]] { param($r) $r.Key -eq $key }) | Out-Null
            $records.Add([pscustomobject]$record)
            Save-OwnedRecords $records
            Add-Content -LiteralPath $log "$(Get-Date -Format s) Installed $($c.Name)"
        }
        # Sunshine lists displays when it starts; restart it so it sees a new virtual display.
        if ('vdd' -in $Keys -and (Get-Service SunshineService -ErrorAction SilentlyContinue)) { Restart-Service SunshineService -ErrorAction SilentlyContinue }
    } finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
    $restart
}

# --- Remove what Couchlight installed --------------------------------------------------------------------------

# A Windows PowerShell 5.1 script (it must outlive Couchlight's own files and bundled PowerShell) that waits until
# no Windows Installer operation is running, asks for administrator approval and removes the given components.
function New-ComponentCleanupScript($Records, [switch]$NoWait) {
    $q = { param($s) "'" + ($s -replace "'", "''") + "'" }
    $lines = [Collections.Generic.List[string]]::new()
    $lines.Add('# Couchlight: remove programs that Couchlight installed. Generated; deletes itself when done.')
    $lines.Add('param([switch]$Elevated)')
    $lines.Add('$ErrorActionPreference = ''Continue''')
    $lines.Add("`$owned = $(& $q (Get-OwnedFile))")
    $lines.Add("`$log = $(& $q (Join-Path $script:homeDir 'components.log'))")
    $lines.Add('if (!$Elevated) {')
    if (!$NoWait) {
        $lines.Add('    # Wait for the Couchlight uninstall (or any other installation) to finish.')
        $lines.Add('    for ($i = 0; $i -lt 600; $i++) { $m = $null; if (![Threading.Mutex]::TryOpenExisting(''Global\_MSIExecute'', [ref]$m)) { break }; $m.Dispose(); Start-Sleep 1 }')
        $lines.Add('    Start-Sleep 2')
    }
    $lines.Add('    try { $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList @(''-NoProfile'', ''-ExecutionPolicy'', ''Bypass'', ''-File'', "`"$PSCommandPath`"", ''-Elevated'') ; $code = $p.ExitCode } catch { $code = 1223 }')
    $lines.Add('    Remove-Item -LiteralPath $PSCommandPath -ErrorAction SilentlyContinue')
    $lines.Add('    exit $code')
    $lines.Add('}')
    $lines.Add('function Write-Log($m) { Add-Content -LiteralPath $log "$(Get-Date -Format s) $m" -ErrorAction SilentlyContinue }')
    $lines.Add('$removed = @()')
    foreach ($r in $Records) {
        if (!(Test-OwnedRecord $r)) { continue }
        $name = $script:Components[$r.Key].Name
        switch ($r.Key) {
            'vdd' {
                $lines.Add("Write-Log $(& $q "Removing $name")")
                $lines.Add("pnputil.exe /remove-device $(& $q $r.InstanceId) | Out-Null")
                $lines.Add("pnputil.exe /delete-driver $(& $q $r.InfName) /uninstall /force | Out-Null")
                if ($r.SettingsCreated) { $lines.Add("Remove-Item -LiteralPath $(& $q $script:VddSettingsDir) -Recurse -Force -ErrorAction SilentlyContinue") }
            }
            default {
                $lines.Add("Write-Log $(& $q "Removing $name")")
                $lines.Add("`$p = Start-Process msiexec.exe -ArgumentList '/x', $(& $q $r.ProductCode), '/qn', '/norestart' -Wait -PassThru")
                $lines.Add("Write-Log (""$name exit code "" + `$p.ExitCode)")
            }
        }
        $lines.Add("`$removed += $(& $q $r.Key)")
    }
    $lines.Add('# Forget what was removed; keep any other records.')
    $lines.Add('if (Test-Path -LiteralPath $owned) {')
    $lines.Add('    $all = Get-Content -LiteralPath $owned -Raw | ConvertFrom-Json   # assigned first: 5.1 does not unroll the array in a pipe')
    $lines.Add('    $left = @($all | Where-Object { $removed -notcontains $_.Key })')
    $lines.Add('    if ($left.Count) { ConvertTo-Json -InputObject $left -Depth 4 | Set-Content -LiteralPath $owned -Encoding UTF8 } else { Remove-Item -LiteralPath $owned }')
    $lines.Add('}')
    $lines.Add('exit 0')
    $lines -join "`r`n"
}

# Writes the cleanup script to %TEMP% and starts it with Windows PowerShell. With -Wait it also waits for it.
function Start-ComponentCleanup($Records, [switch]$Wait) {
    $path = Join-Path ([IO.Path]::GetTempPath()) "couchlight-cleanup-$([guid]::NewGuid().ToString('N').Substring(0, 12)).ps1"
    [IO.File]::WriteAllText($path, (New-ComponentCleanupScript $Records -NoWait:$Wait), [Text.UTF8Encoding]::new($true))
    $ps = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $p = Start-Process $ps -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$path`"") -WindowStyle Hidden -PassThru
    if ($Wait) { $p.WaitForExit(); return $p.ExitCode }
}
