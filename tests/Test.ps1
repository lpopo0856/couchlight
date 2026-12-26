# SPDX-License-Identifier: GPL-3.0-or-later
#requires -Version 7.4
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
. "$root\src\Core.ps1"
$script:checks=0
function Check($condition,$description) {
    if (!$condition) {throw "FAIL: $description"}
    $script:checks++
}
foreach ($file in Get-ChildItem -LiteralPath $root -File -Filter *.ps1 -Recurse | Where-Object { $_.FullName -notlike (Join-Path $root 'out\*') }) {
    $errors=$null
    [void][Management.Automation.Language.Parser]::ParseFile($file.FullName,[ref]$null,[ref]$errors)
    Check (!$errors) "Parse $($file.Name): $($errors | Select-Object -First 1)"
}
foreach ($file in Get-ChildItem "$root\src\*.cs") {Add-Type -Path $file.FullName; Check $true $file.Name}
$sample=@"
Currently available display devices:
[
  {"device_id":"{00000000-0000-0000-0000-000000000001}","friendly_name":"Demo","edid":{"manufacturer_id":"ABC","product_code":"0123"}}
]
"@
$catalog=Read-DisplayCatalog ($sample + [char]10 + $sample.Replace('Demo','Current'))
Check ($catalog.friendly_name -eq 'Current') 'Latest snapshot'
Check ((Get-DisplayCode $catalog) -eq 'ABC0123') 'EDID code'
$screen=@{Id='DISPLAY#ABC0123#Test'}
Check ((Select-StreamMonitor @($screen) ABC0123).Id -eq $screen.Id) 'Monitor match'
Check ($null -eq (Select-StreamMonitor @($screen) XYZ0123)) 'No phantom display'
$blocked=$false
try {Select-StreamMonitor @($screen,$screen) ABC0123} catch {$blocked=$true}
Check $blocked 'Ambiguous display blocked'
Check ((Get-SessionEvent @('CLIENT CONNECTED','CLIENT DISCONNECTED')) -eq 'DISCONNECTED') 'Disconnect'
Check ((Get-SessionEvent @('CLIENT DISCONNECTED','[2026-01-01 00:00:00.000]: Info: CLIENT CONNECTED','other')) -eq 'CONNECTED') 'Resume'
Check ((Get-SessionEvent @('bad')) -eq 'UNKNOWN') 'Unknown session'

# Turning off only the virtual display: two monitors plus a virtual main screen (target 256) at 0,0
function New-Layout($Screens) {
    $p=[byte[]]::new(72*$Screens.Count); $m=[byte[]]::new(64*$Screens.Count)
    for ($i=0;$i -lt $Screens.Count;$i++) {
        [BitConverter]::GetBytes([uint32]$i).CopyTo($p,72*$i+12); [BitConverter]::GetBytes([uint32]$Screens[$i][0]).CopyTo($p,72*$i+28)
        [BitConverter]::GetBytes([uint32]1).CopyTo($m,64*$i); [BitConverter]::GetBytes([int]$Screens[$i][1]).CopyTo($m,64*$i+28); [BitConverter]::GetBytes([int]$Screens[$i][2]).CopyTo($m,64*$i+32)
    }
    ,@($p,$m)
}
Check ([Runtime.InteropServices.Marshal]::SizeOf([type][DisplayLayout].GetNestedType('TargetName','NonPublic')) -eq 420) 'Monitor name request has the size Windows expects'
$before=New-Layout @(@(33,-3840,-339),@(31,0,0))
Check ([DisplayLayout]::MainTarget($before[0],$before[1]) -eq 31) 'Main screen read from the saved layout'
Check ($null -eq [DisplayLayout]::MainTarget($null,$null)) 'No saved layout: no preferred main screen'
$now=New-Layout @(@(33,3840,0),@(256,0,0),@(31,7680,339))
$rest=[DisplayLayout]::RemovePath($now[0],$now[1],1,31)
Check ($rest.Length -eq 144 -and [BitConverter]::ToUInt32($rest,28) -eq 33 -and [BitConverter]::ToUInt32($rest,100) -eq 31) 'Only the virtual display is removed'
Check ([DisplayLayout]::MainTarget($rest,$now[1]) -eq 31 -and [BitConverter]::ToInt32($now[1],28) -eq -3840 -and [BitConverter]::ToInt32($now[1],32) -eq -339) 'Previous main screen is main again, positions kept'
$now=New-Layout @(@(33,3840,0),@(256,0,0),@(31,7680,339))
$rest=[DisplayLayout]::RemovePath($now[0],$now[1],1,$null)
Check ([DisplayLayout]::MainTarget($rest,$now[1]) -eq 33) 'Without a saved layout the closest screen becomes main'
$one=New-Layout @(,@(256,0,0))
Check ([DisplayLayout]::RemovePath($one[0],$one[1],0,$null).Length -eq 0) 'The only screen is never switched off'

# Libraries and exclusions
$roots=@(Get-Libraries '"path" "D:\\Games"' 'C:\Steam')
Check ($roots.Count -eq 2) 'Multiple libraries'
Check (Test-GamePath 'd:\games\steamapps\common\Demo\app.exe' $roots) 'Case insensitive'
Check (!(Test-GamePath 'D:\Games\steamapps\common-extra\app.exe' $roots)) 'Directory boundary'
Check (!(Test-GamePath 'D:\Games\steamapps\common\wallpaper_engine\ui32.exe' $roots $DefaultExcludes)) 'Default exclusion by folder name'
Check (Test-GamePath 'D:\Games\steamapps\common\Wallpaper Engine Clone\a.exe' $roots $DefaultExcludes) 'Exclusion matches whole folder names only'
Check (!(Test-GamePath 'D:\Games\steamapps\common\Demo\launcher.exe' $roots @('D:\Games\steamapps\common\Demo\launcher.exe'))) 'Exclusion by full path'
Check (Test-GamePath 'D:\Games\steamapps\common\Demo\game.exe' $roots @('D:\Games\steamapps\common\Demo\launcher.exe')) 'Full path exclusion is exact'

# Profile validation and Sunshine snippet
$cfg=@{schema=3;displayId=$catalog.device_id;displayCode='ABC0123';log='C:\Demo\sunshine.log';steam='C:\Steam';width=1920;height=1080;hz=60;sink='';focus=$false;extraRoots=@();excludes=@('wallpaper_engine');displaySafety=$true}
$lines=Get-SunshineLines $cfg
Check ($lines -contains 'dd_configuration_option = ensure_active') 'Extended display'
$prim=$cfg.Clone(); $prim.primary=$true
Check ((Get-SunshineLines $prim) -contains 'dd_configuration_option = ensure_primary') 'Virtual display as main screen'
$prim.primary='yes'; $blocked=$false; try {Test-Settings $prim} catch {$blocked=$true}; Check $blocked 'Rejects non-boolean primary'
Check ($lines -contains 'dd_manual_resolution = 1920x1080') 'Custom resolution'
Check (!($lines -match 'audio_sink')) 'No audio_sink without a virtual speaker'
$cfg.sink='{0.0.0.00000000}.{00000000-0000-0000-0000-000000000002}'
Check ((Get-SunshineLines $cfg) -contains "audio_sink = $($cfg.sink)") 'audio_sink written for the virtual speaker'
$v2=$cfg.Clone(); $v2.schema=2; $v2.audio=$false
Check ((Get-SunshineLines $v2) -contains "audio_sink = $($cfg.sink)") '0.2 profile with routing off still hands audio to Sunshine'
$frac=$cfg.Clone(); $frac.hz=[decimal]'59.95'  # PowerShell converts this via double: 59.950000000000002842
Check ((Get-SunshineLines $frac) -contains 'dd_manual_refresh_rate = 59.95') 'Fractional refresh rate written'
$fromJson=($frac | ConvertTo-Json | ConvertFrom-Json)
Check ((Get-SunshineLines $fromJson) -contains 'dd_manual_refresh_rate = 59.95') 'Fractional refresh rate survives settings.json'
foreach ($badHz in '59.9999','0.5','1000','60Hz') { $copy=$cfg.Clone(); $copy.hz=$badHz; $blocked=$false; try {Test-Settings $copy} catch {$blocked=$true}; Check $blocked "Rejects hz $badHz" }
foreach ($bad in @(@{hz=("60" + [char]10 + 'invalid')}, @{excludes=@("a`nb")}, @{excludes=@('*')}, @{schema=4}, @{displaySafety='yes'}, @{sink='speakers'})) {
    $copy=$cfg.Clone(); foreach ($k in $bad.Keys) {$copy[$k]=$bad[$k]}
    $blocked=$false
    try {Test-Settings $copy} catch {$blocked=$true}
    Check $blocked "Rejects invalid profile $($bad.Keys)"
}
$v1=$cfg.Clone(); $v1.schema=1; $v1.audio=$true; $v1.Remove('excludes'); $v1.Remove('displaySafety')
Test-Settings $v1; Check $true 'Accepts v0.1 profile'

# Languages: every translation has exactly the English keys and the same {n} placeholders.
. "$root\src\I18n.ps1"
$enTable=Read-LanguageTable 'en'
foreach ($code in $Languages.Keys) {
    $table=Read-LanguageTable $code
    $missing=@($enTable.Keys | Where-Object {!$table.ContainsKey($_)}); $extra=@($table.Keys | Where-Object {!$enTable.ContainsKey($_)})
    Check (!$missing -and !$extra) "$code has the English keys (missing: $($missing -join ','); extra: $($extra -join ','))"
    $bad=@($enTable.Keys | Where-Object {
        (([regex]::Matches($enTable[$_],'\{\d\}').Value | Sort-Object -Unique) -join ',') -ne (([regex]::Matches("$($table[$_])",'\{\d\}').Value | Sort-Object -Unique) -join ',')
    })
    Check (!$bad) "$code keeps placeholders ($($bad -join ','))"
}
$used=[regex]::Matches((Get-Content "$root\src\*.ps1" -Raw) -join "`n","(?<![\w-])T '([a-z0-9_]+)'").ForEach({$_.Groups[1].Value}) | Sort-Object -Unique
$unknown=@($used | Where-Object {$_ -ne 'key' -and !$enTable.ContainsKey($_)})
Check (!$unknown) "Every T key exists ($($unknown -join ','))"
Check ((Resolve-Language 'auto' 'zh-HK') -eq 'zh-TW' -and (Resolve-Language 'auto' 'zh-CN') -eq 'zh-CN' -and (Resolve-Language 'auto' 'ja-JP') -eq 'ja' -and (Resolve-Language 'auto' 'ko-KR') -eq 'ko' -and (Resolve-Language 'auto' 'de-DE') -eq 'en' -and (Resolve-Language 'ja' 'en-US') -eq 'ja') 'Language resolution'

# Codec choice
$cfg.codec='h264'; $l=Get-SunshineLines $cfg; Check (($l -contains 'hevc_mode = 1') -and ($l -contains 'av1_mode = 1')) 'H.264 only hides HEVC and AV1'
$cfg.codec='hevc'; $l=Get-SunshineLines $cfg; Check (($l -contains 'av1_mode = 1') -and !($l -match '^hevc_mode')) 'HEVC hides AV1 only'
$cfg.codec='av1'; $l=Get-SunshineLines $cfg; Check (($l -contains 'hevc_mode = 1') -and !($l -match '^av1_mode')) 'AV1 hides HEVC only'
$cfg.codec='auto'; Check (!((Get-SunshineLines $cfg) -match '^(hevc|av1)_mode')) 'Automatic leaves codecs to Sunshine'
$cfg.codec='vp9'; $blocked=$false; try {Get-SunshineLines $cfg} catch {$blocked=$true}; Check $blocked 'Rejects unknown codec'
$cfg.Remove('codec')
Check (((Merge-SunshineConfig @('hevc_mode = 3','x = 1') (Get-SunshineLines $cfg)) -match '^hevc_mode').Count -eq 0) 'Old codec lines replaced'

# Sunshine admin password and pairing input
$pw=New-SunshinePassword
Check ($pw.Length -eq 32 -and $pw -cmatch '^[A-Za-z2-9]+$' -and $pw -ne (New-SunshinePassword)) 'Random Sunshine password'
Check ((Get-SunshineLines $cfg) -contains 'origin_web_ui_allowed = pc') 'Admin page limited to this PC'
Test-PairingInput ('0123456789abcdef' * 2) '0420' 'Living room'; Check $true 'Valid pairing input'
foreach ($bad in @(@('xyz','0420','TV'), @(('0' * 32),'42','TV'), @(('0' * 32),'0420',''))) {
    $blocked=$false; try {Test-PairingInput @bad} catch {$blocked=$true}; Check $blocked "Rejects pairing input $($bad -join '/')"
}
# Where a pairing request comes from
$kinds=[ordered]@{'192.168.50.183'='lan'; '10.0.0.5'='lan'; '172.20.1.1'='lan'; '172.32.0.1'='internet'; '169.254.3.4'='lan'; '127.0.0.1'='local'
    '::1'='local'; '::ffff:192.168.1.9'='lan'; 'fe80::1%12'='lan'; 'fd12::7'='lan'; '100.101.1.2'='vpn'; '100.128.0.1'='internet'; '8.8.8.8'='internet'
    '2001:4860::8888'='internet'; 'fd7a:115c:a1e0::1'='vpn'; 'not-an-ip'='unknown'; ''='unknown'}
foreach ($a in $kinds.Keys) { Check ((Get-AddressKind $a) -eq $kinds[$a]) "Address $a is $($kinds[$a])" }
Check ((Get-SuggestedClientName "  roth`t PC `u{200B}" 'TV') -eq 'roth PC') 'Suggested name drops control characters and spaces'
Check ((Get-SuggestedClientName '   ' 'Living room TV') -eq 'Living room TV') 'Suggested name falls back when empty'
$long=Get-SuggestedClientName ('客' * 60 + '😀') 'TV'
Check ([Text.Encoding]::UTF8.GetByteCount($long) -le 128 -and $long -eq ('客' * 42)) 'Suggested name fits 128 bytes on whole characters'
$t0=[datetime]::new(2026,12,16,1,0,0,[DateTimeKind]::Utc)
Check ((Get-PairingSecondsLeft $t0 $t0.AddSeconds(28.5)) -eq 271 -and (Format-Countdown 271) -eq '4:31') 'Pairing countdown'
Check ((Get-PairingSecondsLeft $t0 $t0.AddMinutes(9)) -eq 0 -and (Format-Countdown 0) -eq '0:00') 'Countdown stops at zero'

# Sunshine service actions
Check ((Get-SunshineServiceChange 'sunshine-autostart-off').Value -eq 'Manual' -and (Get-SunshineServiceChange 'sunshine-autostart-on').Value -eq 'Automatic') 'Sunshine startup choices'
Check ((Get-SunshineServiceChange 'sunshine-start').Value -eq 'Running' -and (Get-SunshineServiceChange 'sunshine-stop').Kind -eq 'state') 'Sunshine start and stop'
$blocked=$false; try {Get-SunshineServiceChange 'sunshine-delete'} catch {$blocked=$true}; Check $blocked 'Unknown Sunshine action rejected'

# sunshine.conf merging
$conf=@('gamepad_driver = all','output_name = {old}','',' audio_sink={old-sink}','encoder = nvenc','')
$merged=Merge-SunshineConfig $conf (Get-SunshineLines $cfg)
Check ($merged[0] -eq 'gamepad_driver = all' -and $merged -contains 'encoder = nvenc') 'Unmanaged lines kept'
Check (@($merged | Where-Object {$_ -match '^\s*output_name'}).Count -eq 1) 'Managed key written once'
Check (@($merged | Where-Object {$_ -match '^\s*audio_sink'}).Count -eq 1 -and $merged -contains "audio_sink = $($cfg.sink)") 'Managed value replaced'
Check (Test-ConfigApplied $merged (Get-SunshineLines $cfg)) 'Applied state detected'
Check (!(Test-ConfigApplied $conf (Get-SunshineLines $cfg))) 'Pending state detected'
$undo=Merge-SunshineConfig $merged (Get-ManagedLines $conf)
Check (($undo -join '|') -eq 'gamepad_driver = all||encoder = nvenc||output_name = {old}| audio_sink={old-sink}') 'Undo restores original managed lines'
Check (((Merge-SunshineConfig @('gamepad_driver = all') @()) -join '|') -eq 'gamepad_driver = all') 'Undo without managed lines'

# Isolated setup, preview, apply detection and UI construction. Nothing outside a temp folder is touched.
if ($IsWindows) {
    $tmp=Join-Path ([IO.Path]::GetTempPath()) ("bridge-test-"+[guid]::NewGuid().ToString('N'))
    $before=$env:LOCALAPPDATA
    $env:LOCALAPPDATA=$tmp
    try {
        [void][IO.Directory]::CreateDirectory($tmp)
        New-Item -ItemType File -Path "$tmp\steam.exe" | Out-Null
        $sample | Set-Content "$tmp\sunshine.log"
        'gamepad_driver = all' | Set-Content "$tmp\sunshine.conf"
        function Read-Host($Prompt) { if ($Prompt -like 'Save local*') {return 'YES'}; '0' }
        & "$root\Couchlight.ps1" setup -SunshineLog "$tmp\sunshine.log" -SteamPath $tmp -Width 1920 -Height 1080 6>$null | Out-Null
        $preview=& "$root\Couchlight.ps1" preview
        Check ($preview -contains 'dd_manual_resolution = 1920x1080') 'Setup and preview'
        Check ((Get-Content "$tmp\sunshine.log" -Raw).Trim() -eq $sample.Trim()) 'Source untouched'
        $saved=Get-Content "$tmp\Couchlight\settings.json" -Raw | ConvertFrom-Json
        Check ($saved.schema -eq 3 -and $null -eq $saved.audio -and $saved.excludes -contains 'wallpaper_engine') 'New profiles include default exclusions'
        Check ((& "$root\Couchlight.ps1" status) -match 'Sunshine settings: pending') 'Status reports pending apply'
        Merge-SunshineConfig @('gamepad_driver = all') $preview | Set-Content "$tmp\sunshine.conf"
        Check ((& "$root\Couchlight.ps1" apply) -match 'already') 'Apply is a no-op when settings match'

        . "$root\src\Common.ps1"
        $legacyTmp=Join-Path $tmp 'legacy'; [void][IO.Directory]::CreateDirectory("$legacyTmp\LivingRoomBridge")
        $env:LOCALAPPDATA=$legacyTmp; Initialize-BridgePaths
        Check ($homeDir -eq "$legacyTmp\LivingRoomBridge") 'Falls back to the 0.2.0 profile folder'
        [void][IO.Directory]::CreateDirectory("$legacyTmp\Couchlight"); Initialize-BridgePaths
        Check ($homeDir -eq "$legacyTmp\Couchlight") 'Prefers the Couchlight profile folder'
        $env:LOCALAPPDATA=$tmp; Initialize-BridgePaths
        Check ($MutexName -like 'Local\Couchlight-v1-*') 'Test profile gets its own watcher lock'
        Check (!(Test-WebViewSdk) -and $sdkDir.StartsWith($tmp)) 'WebView2 SDK lives in the profile and starts missing'
        Check ($WebViewSdk.Url -like 'https://api.nuget.org/*' -and [Convert]::FromBase64String($WebViewSdk.Sha512).Length -eq 64) 'WebView2 SDK pinned to nuget.org with a SHA-512'
        Save-SunshineCredential 'couchlight' 'Example123'
        Check ((Read-SunshineCredential).password -eq 'Example123' -and ![IO.File]::ReadAllText($credFile).Contains('Example123')) 'Password stored encrypted'
        Remove-Item $credFile
        . "$root\src\App.ps1"
        # Fail the test instead of showing WinForms' "unhandled exception" dialog.
        [Windows.Forms.Application]::SetUnhandledExceptionMode([Windows.Forms.UnhandledExceptionMode]::ThrowException)
        $form=New-BridgeWindow
        $form.StartPosition='Manual'; $form.Location=[Drawing.Point]::new(-32000,-32000); $form.ShowInTaskbar=$false
        $form.Show()
        1..5 | ForEach-Object { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
        Check ($script:Rows['conf'].Text -and $script:Rows['watch'].Text -ne '…') 'UI shows and reads status offline'
        Check (!$script:BtnApply.Visible) 'UI hides Apply when Sunshine already matches'
        $script:SetupSeen=$null
        $closer=[Windows.Forms.Timer]@{Interval=800}
        $closer.Add_Tick({
            $closer.Stop()
            $dlg=[Windows.Forms.Application]::OpenForms | Where-Object {$_ -ne $script:Form} | Select-Object -First 1
            if ($dlg) {$script:SetupSeen=$dlg.Text; $dlg.DialogResult='Cancel'}
        })
        $closer.Start()
        Show-SetupDialog
        $closer.Dispose()
        Check $script:SetupSeen 'Setup dialog opens with an existing profile'
        $form.Close(); $form.Dispose()
    } finally {
        $env:LOCALAPPDATA=$before
        if ($tmp -like '*bridge-test-*' -and (Test-Path $tmp)) {Remove-Item -LiteralPath $tmp -Recurse -Force}
    }
}
# MSI sources: the package definition parses, the launcher compiles with the C# compiler in Windows,
# and shortcuts made by an installed copy start Couchlight.exe.
[xml]$wxs = Get-Content (Join-Path $root 'installer\Couchlight.wxs') -Raw
Check ($wxs.Wix.Package.Scope -eq 'perUser') 'MSI installs per user'
Check (@($wxs.Wix.Package.CustomAction.ExeCommand) -match 'shutdown' -and @($wxs.Wix.Package.CustomAction.ExeCommand) -match 'resume') 'MSI stops and resumes Couchlight'
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (Test-Path $csc) {
    $exe = Join-Path ([IO.Path]::GetTempPath()) "couchlight-launcher-$PID.exe"
    $null = & $csc /nologo /target:winexe /reference:System.Windows.Forms.dll "/out:$exe" (Join-Path $root 'installer\Launcher.cs')
    Check ($LASTEXITCODE -eq 0 -and (Test-Path $exe)) 'Launcher compiles'
    Remove-Item $exe -ErrorAction SilentlyContinue
}
$saved = $script:Launcher; $lnk = Join-Path ([IO.Path]::GetTempPath()) "couchlight-test-$PID.lnk"
try {
    $script:Launcher = Join-Path $env:WINDIR 'notepad.exe'   # any existing file stands in for Couchlight.exe
    New-BridgeShortcut $lnk 'run'
    $made = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
    Check ($made.TargetPath -eq $script:Launcher -and $made.Arguments -eq 'run') 'Installed copy makes Couchlight.exe shortcuts'
    Check (Test-OwnShortcut $lnk) 'Installed copy recognises its shortcuts'
} finally { $script:Launcher = $saved; Remove-Item $lnk -ErrorAction SilentlyContinue }

# Components Couchlight can install: pinned releases, ownership records and the uninstall cleanup.
foreach ($k in $script:Components.Keys) {
    $c = $script:Components[$k]
    Check ($c.Sha256 -match '^[0-9a-f]{64}$' -and $c.Url -like 'https://github.com/*' -and $c.Url.EndsWith($c.File) -and $c.Signer -like 'CN=*') "Component $k is pinned"
}
Check ([bool](Select-String -Path (Join-Path $root 'installer\Couchlight.wxs') -Pattern 'components-uninstall-prompt' -SimpleMatch)) 'MSI offers removal of components on uninstall'
Check ((Get-Content (Join-Path $root 'installer\Couchlight.wxs') -Raw).Contains('components-uninstall-prompt -ProductCode [ProductCode]')) 'Uninstall prompt knows which product is being removed'
Check ((Get-Content (Join-Path $root 'installer\Couchlight.wxs') -Raw) -match 'OfferComponentRemoval" After="RemoveAutostart" Condition="[^"]*NOT UPGRADINGPRODUCTCODE AND UILevel &gt; 2') 'Removal prompt: real uninstall with UI only'
$savedHome = $script:homeDir; $script:homeDir = Join-Path ([IO.Path]::GetTempPath()) "couchlight-comp-$PID"
try {
    Check (@(Read-OwnedRecords).Count -eq 0) 'No ownership file: nothing owned'
    Save-OwnedRecords @([pscustomobject]@{ Key = 'sunshine'; ProductCode = 'x' }, [pscustomobject]@{ Key = 'vdd'; InstanceId = 'ROOT\DISPLAY\0001'; InfName = 'oem12.inf'; FirstInstall = '20261213T114838Z' }, [pscustomobject]@{ Key = 'vdd'; InstanceId = 'ROOT\DISPLAY\0002'; InfName = 'oem13.inf' }, [pscustomobject]@{ Key = 'other'; ProductCode = '{00000000-0000-0000-0000-000000000000}' })
    $recs = @(Read-OwnedRecords)
    Check ((@($recs | Where-Object { Test-OwnedRecord $_ }).Key -join ',') -eq 'vdd') 'Malformed or unknown ownership records are ignored'
    Check (@(Get-OwnedComponents).Count -eq 0) 'Records of programs no longer present are not offered'
    $ps = New-ComponentCleanupScript @([pscustomobject]@{ Key = 'vigembus'; ProductCode = '{11111111-2222-3333-4444-555555555555}'; InstallDate = '20261213' }, [pscustomobject]@{ Key = 'vdd'; InstanceId = 'ROOT\DISPLAY\0001'; InfName = 'oem12.inf'; FirstInstall = '20261213T114838Z'; SettingsCreated = $false }) -WaitForProduct '{AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE}'
    $err = $null; [void][Management.Automation.Language.Parser]::ParseInput($ps, [ref]$null, [ref]$err)
    Check (!$err) 'Cleanup script parses'
    Check ($ps.Contains("`$code = '{11111111-2222-3333-4444-555555555555}'") -and $ps.Contains("`$inst = 'ROOT\DISPLAY\0001'; `$inf = 'oem12.inf'; `$first = '20261213T114838Z'") -and ([regex]::Matches($ps, 'msiexec\.exe|pnputil\.exe /remove-device')).Count -eq 2) 'Cleanup removes exactly the recorded items'
    Check ($ps.Contains("`$hw -contains 'Root\MttVDD' -and `$bound -eq `$inf -and `$fd -eq `$first") -and $ps.Contains("(Get-ProductState `$code) -eq 5 -and (!`$date -or `$info -eq `$date)")) 'Cleanup checks each program is still the one Couchlight installed'
    Check ($ps.Contains('$failed += ') -and $ps.Contains('if ($failed.Count) { exit 1 }') -and $ps.Contains('$forget -notcontains')) 'A failed removal keeps its record and is reported'
    Check ($ps.Contains('if (!$others.Count)')) 'The VDD driver package is kept while another device uses it'
    Check (!$ps.Contains('VirtualDisplayDriver')) 'Cleanup keeps a VDD settings folder Couchlight did not create'
    Check ($ps.Contains("`$me = '{AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE}'") -and $ps.Contains('exit 1602') -and $ps.Contains('Global\_MSIExecute') -and $ps.Contains('-Verb RunAs')) 'Cleanup waits for Couchlight''s uninstall to finish, then asks for approval'
    $ps51 = Join-Path $script:homeDir 'parse51.ps1'; [void][IO.Directory]::CreateDirectory($script:homeDir); [IO.File]::WriteAllText($ps51, $ps, [Text.UTF8Encoding]::new($true))
    $out51 = & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -Command "`$e = `$null; [void][Management.Automation.Language.Parser]::ParseFile('$ps51', [ref]`$null, [ref]`$e); `$e.Count"
    Check ("$out51".Trim() -eq '0') 'Cleanup script parses in Windows PowerShell 5.1'

    # Waiting pairing requests the watcher shares with the control panel and the PIN window
    $savedPending = $script:pendingFile; $script:pendingFile = Join-Path $script:homeDir 'pairing-pending.json'
    [void][IO.Directory]::CreateDirectory($script:homeDir)
    Check (@(Read-PendingPairingFile).Count -eq 0) 'No pending file: nothing waiting'
    Set-Content $script:pendingFile '[{"id":"0123456789abcdef0123456789abcdef","name":"roth","address":"192.168.50.183","firstSeenUnix":1797000000},{"id":"bad","name":"x"}]'
    $p = @(Read-PendingPairingFile)
    Check ($p.Count -eq 1 -and $p[0].name -eq 'roth' -and [long]$p[0].firstSeenUnix -eq 1797000000) 'Pending file read, malformed ids dropped'
    (Get-Item $script:pendingFile).LastWriteTimeUtc = [DateTime]::UtcNow.AddMinutes(-2)
    Check (@(Read-PendingPairingFile).Count -eq 0) 'A pending file the watcher stopped updating is ignored'
    Set-Content $script:pendingFile 'not json'
    Check (@(Read-PendingPairingFile).Count -eq 0) 'A broken pending file is ignored'
    $script:pendingFile = $savedPending
    Check ((Test-ClientPaused ([pscustomobject]@{ name = 'TV'; enabled = $false })) -and !(Test-ClientPaused ([pscustomobject]@{ name = 'TV'; enabled = $true })) -and !(Test-ClientPaused ([pscustomobject]@{ name = 'TV' }))) 'Paused clients; older Sunshine has no enabled field'
    $blocked = $false; try { Deny-PairingRequest 'xyz' } catch { $blocked = $true }; Check $blocked 'Deny refuses a malformed request id before calling Sunshine'
} finally { Remove-Item $script:homeDir -Recurse -Force -ErrorAction SilentlyContinue; $script:homeDir = $savedHome }
if (Test-Path $csc) {
    $dll = Join-Path ([IO.Path]::GetTempPath()) "couchlight-devsetup-$PID.dll"
    $null = & $csc /nologo /target:library "/out:$dll" (Join-Path $root 'src\DeviceSetup.cs')
    Check ($LASTEXITCODE -eq 0) 'DeviceSetup compiles'
    Remove-Item $dll -ErrorAction SilentlyContinue
}
# The control panel's command helper: success without error output is not an error
$ast=[Management.Automation.Language.Parser]::ParseFile("$root\src\App.ps1",[ref]$null,[ref]$null)
$cli=$ast.Find({param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Invoke-BridgeCli'},$true).Extent.Text
$stub=Join-Path ([IO.Path]::GetTempPath()) "couchlight-cli-$PID.ps1"
try {
    Set-Content $stub 'param($Action,$ProfileDir) if ($Action -eq "bad") {throw "broken"}; if ($Action -eq "say") {"hello"}'
    $run={
        function Get-PwshPath {Join-Path $PSHOME 'pwsh.exe'}
        $script:Entry=$stub; $script:homeDir='C:\Demo'
        Add-Type -AssemblyName System.Windows.Forms
        . ([scriptblock]::Create($cli))
        foreach ($a in 'quiet','say','bad') {Invoke-BridgeCli @($a)}
    }
    $saved=$script:Entry,$script:homeDir
    $r=@(& $run)
    $script:Entry,$script:homeDir=$saved
    Check ($r[0].Ok -and $r[0].Err -eq '' -and $r[1].Ok -and "$($r[1].Out)".Trim() -eq 'hello') 'Successful command is not reported as an error'
    Check (!$r[2].Ok -and $r[2].Err -match 'broken') 'Failed command is reported'
    # The real entry script hands over just its message, in any language
    $run={
        function Get-PwshPath {Join-Path $PSHOME 'pwsh.exe'}
        $script:Entry=Join-Path $root 'Couchlight.ps1'; $script:homeDir=Join-Path ([IO.Path]::GetTempPath()) "couchlight-cli-$PID"
        . ([scriptblock]::Create($cli))
        Invoke-BridgeCli @('components-install','-Only','錯誤')
    }
    $r=& $run
    $script:Entry,$script:homeDir=$saved
    Check (!$r.Ok -and $r.Err -ceq 'Unknown component: 錯誤') "Failure message is exact: $($r.Err)"
    # A noted restart is dropped once Windows has restarted, and kept while it is still pending
    $dir=Join-Path ([IO.Path]::GetTempPath()) "couchlight-cli-$PID"; [void][IO.Directory]::CreateDirectory($dir); $flag="$dir\components-restart.flag"
    try {
        $boot=(Get-CimInstance Win32_OperatingSystem).LastBootUpTime
        Set-Content $flag ''; (Get-Item $flag).LastWriteTime=$boot.AddSeconds(5); [void](& $run); $script:Entry,$script:homeDir=$saved
        Check (Test-Path $flag) 'A pending restart stays noted'
        (Get-Item $flag).LastWriteTime=$boot.AddSeconds(-5); [void](& $run); $script:Entry,$script:homeDir=$saved
        Check (!(Test-Path $flag)) 'A restart that has happened is forgotten'
    } finally {Remove-Item $dir -Recurse -Force -ErrorAction SilentlyContinue}
    Check (!$env:COUCHLIGHT_ERROR_FILE) 'The error file is not passed on to other programs'
} finally {Remove-Item $stub -ErrorAction SilentlyContinue}

# Pairing window: never move to another device by itself once the selected request is gone
$pairing=foreach ($n in 'Update-PendingList','Select-PendingRequest','Update-PendingCard') {
    $ast.Find({param($x) $x -is [Management.Automation.Language.FunctionDefinitionAst] -and $x.Name -eq $n},$true).Extent.Text
}
$savedDlg,$savedUi=$script:Dlg,$script:Ui
& {
    function T([string]$Key) {$Key}
    function Get-PendingPairings {$script:waiting}
    function Read-PendingPairingFile {}
    . ([scriptblock]::Create($pairing -join "`n"))
    $script:Ui=@{Green=[Drawing.Color]::Green;Amber=[Drawing.Color]::Orange;Red=[Drawing.Color]::Red;Gray=[Drawing.Color]::Gray}
    $a,$b,$c='a','b','c' | ForEach-Object {[pscustomobject]@{id=$_*32;name="TV $_";address='192.168.1.5'}}
    function Open-Window([string]$Want) {
        $script:Dlg=@{Want=$Want;Seen=@{};Error='';Note='';Lost=$false;Ended='';NameEdited=$false;Filling=$false}
        $script:Dlg.Pending=[Windows.Forms.ComboBox]@{DropDownStyle='DropDownList';DisplayMember='Label'}
        foreach ($k in 'Pair','Deny') {$script:Dlg[$k]=[Windows.Forms.Button]::new()}
        foreach ($k in 'Card','Who','Where','Warn','Status') {$script:Dlg[$k]=[Windows.Forms.Label]::new()}
        foreach ($k in 'Pin','Name') {$script:Dlg[$k]=[Windows.Forms.TextBox]::new()}
        $script:Dlg.Pending.Add_SelectedIndexChanged({Select-PendingRequest})
    }
    function Show-Waiting {$script:waiting=$args; Update-PendingList}
    function Get-Chosen {"$($script:Dlg.Pending.SelectedItem.Name)"}

    Open-Window; Show-Waiting $a; $script:Dlg.Pin.Text='1234'
    Check ((Get-Chosen) -eq 'TV a') 'The first waiting device is selected'
    Show-Waiting $a $b
    Check ((Get-Chosen) -eq 'TV a' -and $script:Dlg.Pin.Text -eq '1234') 'A second request keeps the selection and the PIN'
    Show-Waiting $b
    Check (!(Get-Chosen) -and $script:Dlg.Pin.Text -eq '' -and !$script:Dlg.Pair.Enabled) 'Selected request replaced: nothing selected, PIN cleared'
    Check ($script:Dlg.Status.Text -eq "pair_already_gone`npair_choose") 'The window says why and what to do'
    Show-Waiting $b $c
    Check (!(Get-Chosen)) 'Still nothing selected after another refresh'
    $script:Dlg.Pending.SelectedIndex=0
    Check ((Get-Chosen) -eq 'TV b' -and $script:Dlg.Status.Text -eq '') 'The user can choose the next device'

    Open-Window; Show-Waiting $a; $script:Dlg.Pin.Text='1234'; Show-Waiting
    Check ($script:Dlg.Pin.Text -eq '' -and $script:Dlg.Status.Text -eq 'pair_already_gone') 'Selected request gone, none left: PIN cleared'
    Show-Waiting $b
    Check (!(Get-Chosen)) 'A device that arrives later is not selected by itself'

    Open-Window $a.id; Show-Waiting $a $b; $script:Dlg.Pending.SelectedIndex=1; Show-Waiting $a; Show-Waiting $a $c
    Check (!(Get-Chosen)) 'The device the window was opened for is not reselected by itself either'

    Open-Window; Show-Waiting $a $b; $script:Dlg.Ended=$a.id; $script:Dlg.Note='denied'; Show-Waiting $b
    Check (!(Get-Chosen) -and $script:Dlg.Status.Text -eq "denied`npair_choose") 'Deny keeps its confirmation'
    Open-Window; Show-Waiting $a; $script:Dlg.Ended=$a.id; Show-Waiting; $script:Dlg.Pin.Text='5678'; Show-Waiting $b
    Check ((Get-Chosen) -eq 'TV b' -and $script:Dlg.Pin.Text -eq '') 'After a wrong PIN with nothing else waiting, the retry is selected with an empty PIN box'
    Open-Window; Show-Waiting; $script:Dlg.Pin.Text='1234'; Show-Waiting $b
    Check ((Get-Chosen) -eq 'TV b' -and $script:Dlg.Pin.Text -eq '') 'A PIN typed before any request does not stay for the first one'
    Open-Window $a.id; Show-Waiting $b
    Check (!(Get-Chosen) -and $script:Dlg.Status.Text -eq "pair_already_gone`npair_choose") 'Opened for a request that is already gone: nothing selected'
}
$script:Dlg,$script:Ui=$savedDlg,$savedUi

# Installing required programs: errors and the restart note survive a later failure (nothing is really installed)
& {
    $script:homeDir=Join-Path ([IO.Path]::GetTempPath()) "couchlight-inst-$PID"
    $savedWin=$env:WINDIR
    try {
        [void][IO.Directory]::CreateDirectory("$($script:homeDir)\Temp")
        foreach ($k in 'sunshine','vigembus') {Set-Content (Join-Path $script:homeDir $script:Components[$k].File) 'x'}
        function Get-DownloadDir {$script:homeDir}
        function Test-ComponentInstalled {$false}
        function Test-ComponentFile {}
        function Get-UninstallEntries {}
        function Get-MsiProductCode {'{11111111-2222-3333-4444-555555555555}'}
        function Get-MsiInstallDate {'20261226'}
        function Restart-Service {throw 'must not be reached'}
        function Reset-SunshineCredential {throw 'login failed'}
        function Invoke-Installer([string]$Name) {if ($Name -like '*ViGEm*') {throw 'vigem failed'}; $true}
        $flag=Join-Path $script:homeDir 'restart.flag'
        $env:WINDIR=$script:homeDir
        $message=try {Install-ComponentsAndLogin @('sunshine','vigembus') $flag 'x.log'; ''} catch {$_.Exception.Message}
        Check ($message -eq "vigem failed`nlogin failed") "Both failures are reported: $message"
        Check (Test-Path $flag) 'A needed restart is remembered when a later program fails'
    } finally {$env:WINDIR=$savedWin; Remove-Item $script:homeDir -Recurse -Force -ErrorAction SilentlyContinue; $script:homeDir=$savedHome}
}
"PASS: $script:checks offline checks"
