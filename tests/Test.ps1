#requires -Version 7.4
$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot -Parent
. "$root\src\Core.ps1"
$script:checks=0
function Check($condition,$description) {
    if (!$condition) {throw "FAIL: $description"}
    $script:checks++
}
foreach ($file in Get-ChildItem -LiteralPath $root -File -Filter *.ps1 -Recurse) {
    [void][scriptblock]::Create((Get-Content -LiteralPath $file.FullName -Raw))
    Check $true $file.Name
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
Check ((Get-SessionEvent @('CLIENT DISCONNECTED','Info: CLIENT CONNECTED','other')) -eq 'CONNECTED') 'Resume'
Check ((Get-SessionEvent @('bad')) -eq 'UNKNOWN') 'Unknown session'
$roots=@(Get-Libraries '"path" "D:\\Games"' 'C:\Steam')
Check ($roots.Count -eq 2) 'Multiple libraries'
Check (Test-GamePath 'd:\games\steamapps\common\Demo\app.exe' $roots) 'Case insensitive'
Check (!(Test-GamePath 'D:\Games\steamapps\common-extra\app.exe' $roots)) 'Directory boundary'
Check ((Get-RouteDecision '' '' 'tv' $true) -eq 'apply') 'Apply route'
Check ((Get-RouteDecision 'tv' '' 'tv' $false) -eq 'restore') 'Return to default'
Check ((Get-RouteDecision 'headphones' '' 'tv' $false) -eq 'keep') 'Keep manual change'
$cfg=@{schema=1;displayId=$catalog.device_id;displayCode='ABC0123';log='C:\Demo\sunshine.log';steam='C:\Steam';width=1920;height=1080;hz=60;audio=$false;focus=$false;extraRoots=@()}
$lines=Get-SunshineLines $cfg
Check ($lines -contains 'dd_configuration_option = ensure_active') 'Extended display'
Check ($lines -contains 'dd_manual_resolution = 1920x1080') 'Custom resolution'
Check (!($lines -match 'audio_sink')) 'Audio opt-in'
$cfg.audio=$true
$cfg.sink='{0.0.0.00000000}.{00000000-0000-0000-0000-000000000002}'
Check ((Get-SunshineLines $cfg) -contains "audio_sink = $($cfg.sink)") 'Explicit endpoint'
$cfg.hz="60" + [char]10 + 'invalid'
$blocked=$false
try {Test-Settings $cfg} catch {$blocked=$true}
Check $blocked 'No config injection'
# Test local fixture setup and rollback without changing real Windows settings.
if ($IsWindows) {
    $tmp=Join-Path ([IO.Path]::GetTempPath()) ("bridge-test-"+[guid]::NewGuid().ToString('N'))
    $before=$env:LOCALAPPDATA
    $env:LOCALAPPDATA=$tmp
    try {
        [void][IO.Directory]::CreateDirectory($tmp)
        New-Item -ItemType File -Path "$tmp\steam.exe" | Out-Null
        $sample | Set-Content "$tmp\sunshine.log"
        function Read-Host($Prompt) { if ($Prompt -like 'Save local*') {return 'YES'}; '0' }
        & "$root\Bridge.ps1" setup -SunshineLog "$tmp\sunshine.log" -SteamPath $tmp -Width 1920 -Height 1080 6>$null | Out-Null
        $preview=& "$root\Bridge.ps1" preview
        Check ($preview -contains 'dd_manual_resolution = 1920x1080') 'Setup and preview'
        Check ((Get-Content "$tmp\sunshine.log" -Raw).Trim() -eq $sample.Trim()) 'Source untouched'
    } finally {
        $env:LOCALAPPDATA=$before
        foreach ($f in 'steam.exe','sunshine.log','LivingRoomBridge\settings.json','LivingRoomBridge\sunshine-snippet.txt') {
            $path=Join-Path $tmp $f
            if (Test-Path -LiteralPath $path) {Remove-Item -LiteralPath $path}
        }
        if (Test-Path "$tmp\LivingRoomBridge") {[IO.Directory]::Delete("$tmp\LivingRoomBridge")}
        [IO.Directory]::Delete($tmp)
    }
}
"PASS: $script:checks offline checks"


