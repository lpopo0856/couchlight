# SPDX-License-Identifier: GPL-3.0-or-later
#requires -Version 7.4
<#
  Builds Couchlight-v<version>.msi: the tracked project files, Couchlight.exe and PowerShell 7 (official ZIP,
  hash-pinned, Microsoft-signed). Needs the .NET SDK and the WiX Toolset:
    dotnet tool install --global wix --version 6.0.2
    wix extension add --global WixToolset.UI.wixext/6.0.2 WixToolset.Util.wixext/6.0.2
  Usage: pwsh -File installer/Build-Msi.ps1 [-OutDir out]
#>
# -MsiVersion overrides the package version (for upgrade tests only).
param([string]$OutDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'out'), [string]$MsiVersion)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$OutDir = [IO.Path]::GetFullPath($OutDir)   # WiX resolves relative bind paths against the .wxs folder

# PowerShell bundled with the MSI. SHA-256 from hashes.sha256 in the GitHub release of that version.
$Pwsh = @{
    Version = '7.7.1'
    Url     = 'https://github.com/PowerShell/PowerShell/releases/download/v7.7.1/PowerShell-7.7.1-win-x64.zip'
    Sha256  = '8f4c3878c8da9a5a599c23294fd585ab3c4269a4ec140cf18b7904cdca132a48'
}

$full = (Select-String -Path (Join-Path $root 'src\Common.ps1') -Pattern "BridgeVersion = '([^']+)'").Matches[0].Groups[1].Value
$version = ($full -split '-')[0]   # MSI versions are numbers only
if ($MsiVersion) { $version = $MsiVersion; $full = $MsiVersion }
if ($version -notmatch '^\d+\.\d+\.\d+$') { throw "Unexpected version $full" }

$work = Join-Path $OutDir 'msi-work'
$stage = Join-Path $work 'app'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Force $stage, $OutDir | Out-Null

# 1. Project files that are part of the app (tracked in git; current working-tree contents).
$skip = '^(\.github/|tests/|installer/|\.git|\.editorconfig$|Couchlight\.cmd$|CONTRIBUTING\.md$|assets/make-icon\.ps1$)'
$files = git -C $root ls-files | Where-Object { $_ -notmatch $skip }
foreach ($f in $files) {
    $dest = Join-Path $stage $f
    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
    Copy-Item -LiteralPath (Join-Path $root $f) -Destination $dest
}

# 2. PowerShell 7, cached next to the output.
$zip = Join-Path $OutDir "PowerShell-$($Pwsh.Version)-win-x64.zip"
if (!(Test-Path $zip) -or (Get-FileHash $zip -Algorithm SHA256).Hash -ne $Pwsh.Sha256) {
    Invoke-WebRequest $Pwsh.Url -OutFile "$zip.part"
    Move-Item "$zip.part" $zip -Force
}
if ((Get-FileHash $zip -Algorithm SHA256).Hash -ne $Pwsh.Sha256) { throw 'PowerShell ZIP hash mismatch' }
Expand-Archive $zip (Join-Path $stage 'pwsh')
$sig = Get-AuthenticodeSignature (Join-Path $stage 'pwsh\pwsh.exe')
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(^|, )CN=Microsoft Corporation(,|$)') { throw 'pwsh.exe is not signed by Microsoft' }

# 3. Couchlight.exe, compiled with the C# compiler included in Windows.
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /target:winexe /optimize+ /platform:anycpu "/win32icon:$root\assets\Couchlight.ico" `
    /reference:System.Windows.Forms.dll "/out:$stage\Couchlight.exe" "$PSScriptRoot\Launcher.cs"
if ($LASTEXITCODE) { throw 'Launcher did not compile' }

# 4. Wizard licence page (from LICENSE, paragraphs reflowed) and the Couchlight artwork (make-art.ps1).
$build = Join-Path $work 'build'
New-Item -ItemType Directory -Force $build | Out-Null
$notice = "Couchlight. Copyright (C) 2026 Couchlight contributors.`n`nCouchlight is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. It is distributed WITHOUT ANY WARRANTY. The full license follows. PowerShell 7, included in pwsh\, is under the MIT License (see pwsh\LICENSE.txt).`n`n"
$text = ($notice + (Get-Content (Join-Path $root 'LICENSE') -Raw)) -replace '\\', '\\' -replace '\{', '\{' -replace '\}', '\}'
$paras = ($text.Trim() -split '(\r?\n){2,}' | Where-Object { $_.Trim() } | ForEach-Object { ($_ -replace '\s*\r?\n\s*', ' ').Trim() }) -join '\par\par '
Set-Content (Join-Path $build 'License.rtf') ('{\rtf1\ansi\deff0{\fonttbl{\f0 Segoe UI;}}\fs18 ' + $paras + '}') -Encoding ascii

& (Join-Path $PSScriptRoot 'make-art.ps1') -OutDir $build

# 5. The MSI. (wix msi validate would report ICE38/64/91 for any per-user install under LocalAppData; that is intended.)
$msi = Join-Path $OutDir "Couchlight-v$full.msi"
wix build (Join-Path $PSScriptRoot 'Couchlight.wxs') -arch x64 -d "Version=$version" `
    -bindpath "app=$stage" -bindpath "build=$build" `
    -ext WixToolset.UI.wixext -ext WixToolset.Util.wixext -o $msi
if ($LASTEXITCODE) { throw 'wix build failed' }
Remove-Item (Join-Path $OutDir '*.wixpdb') -ErrorAction SilentlyContinue
# Guard against a package without PowerShell: installing it would remove the bundled copy.
$db = (New-Object -ComObject WindowsInstaller.Installer).OpenDatabase($msi, 0)
$view = $db.OpenView('SELECT FileName FROM File'); $view.Execute()
$names = while ($rec = $view.Fetch()) { ($rec.StringData(1) -split '\|')[-1] }
$view.Close(); $view = $db = $null
# A broken bind path once produced a 0.6 MB package that listed the files but did not contain them.
if ((Get-Item $msi).Length -lt 40MB) { throw 'MSI is too small: the bundled files were not embedded' }
foreach ($need in 'pwsh.exe', 'Couchlight.exe', 'Couchlight.ps1', 'en.json', 'App.ps1') { if ($need -notin $names) { throw "$need is missing from the MSI" } }
"Built $msi ($($names.Count) files, $([math]::Round((Get-Item $msi).Length / 1MB, 1)) MB)"
