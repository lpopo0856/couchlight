# Runs in the signed-in user's session. Never changes the display topology.
Add-Type -Path "$PSScriptRoot\DesktopTools.cs"
[void][DesktopTools]::SetThreadDpiAwarenessContext([IntPtr](-4))
$saved=@{}
if ($cfg.audio) {
    foreach ($file in 'Endpoint','Route') {Add-Type -Path "$PSScriptRoot\$file.cs"}
    $target='\\?\SWD#MMDEVAPI#'+$cfg.sink+'#{e6327cad-dcec-4949-ae8a-991e976a79d2}'
    if (Test-Path $journal) {$saved=Get-Content $journal -Raw | ConvertFrom-Json -AsHashtable}
}
function Write-Status($Message) {
    $file="$homeDir\events.log"
    if ((Test-Path $file) -and (Get-Item $file).Length -gt 1MB) {Move-Item $file "$file.old" -Force}
    Add-Content $file "$(Get-Date -Format s) $Message"
}
function Read-Outputs {foreach ($role in 0,1,2) {[LivingRoom]::Endpoint($role)}}
function Reset-LocalOutputs {
    if (!(Test-Path $normal)) {return}
    $baseline=Get-Content $normal -Raw | ConvertFrom-Json
    foreach ($role in 0,1,2) {
        if ([LivingRoom]::Endpoint($role) -eq $cfg.sink -and $baseline[$role] -and $baseline[$role] -ne $cfg.sink) {
            [DesktopTools]::Default($baseline[$role],$role)
        }
    }
}
function Set-AppRoute($ProcessInfo,[bool]$Enable) {
    $path=$ProcessInfo.Path
    if (!$path -or $ProcessInfo.HasExited) {throw 'Process unavailable'}
    if ($Enable -and !$saved.ContainsKey($path)) {
        $saved[$path]=@([Route]::Get($ProcessInfo.Id,0),[Route]::Get($ProcessInfo.Id,1))
        try { Save-Json $saved $journal } catch { $saved.Remove($path); throw }
    }
    foreach ($role in 0,1) {
        $old=$saved[$path][$role]
        $current=[Route]::Get($ProcessInfo.Id,$role)
        $decision=Get-RouteDecision $current $old $target $Enable
        if ($decision -eq 'keep') {continue}
        $value=if ($Enable) {$target} else {$old}
        [Route]::Set($ProcessInfo.Id,$role,$value)
        if ([Route]::Get($ProcessInfo.Id,$role) -ne $value) {throw 'Endpoint verification failed'}
    }
    if (!$Enable) {$saved.Remove($path); Save-Json $saved $journal}
}
function Restore-Routes {
    if (!$cfg.audio) {return}
    foreach ($path in @($saved.Keys)) {
        $name=[IO.Path]::GetFileNameWithoutExtension($path)
        $candidates=Get-Process -Name $name -ErrorAction SilentlyContinue | Where-Object Path -eq $path
        foreach ($pr in $candidates) {
            try {Set-AppRoute $pr $false; break} catch {continue}
        }
    }
    if (Test-Path $normal) {
        Reset-LocalOutputs
        if (@(Read-Outputs) -notcontains $cfg.sink) {Remove-Item -LiteralPath $normal}
    }
}
function Move-Game($pr,$bounds){
    $h=$pr.MainWindowHandle
    if(!$h -or ($pr.Name -eq 'steamwebhelper' -and $pr.MainWindowTitle -notlike '*Big Picture*')){return}
    $r=[DesktopTools+Rect]::new()
    if(![DesktopTools]::GetWindowRect($h,[ref]$r) -or $r.l -lt -30000){return}
    $cx=($r.l+$r.r)/2; $cy=($r.t+$r.b)/2
    if($cx -ge $bounds.l -and $cx -lt $bounds.r -and $cy -ge $bounds.t -and $cy -lt $bounds.b){return}
    if($moves["$h"] -ge 3){return}
    if([DesktopTools]::SetWindowPos($h,[IntPtr]::Zero,$bounds.l,$bounds.t,$bounds.r-$bounds.l,$bounds.b-$bounds.t,0x4014)){
        $moves["$h"]++; Write-Status 'Window moved'
    }
}

function Get-StreamDisplay {
    $list=foreach ($display in [VScreen]::List()) {
        [pscustomobject]@{Id=[MonitorMap]::Info($display.name);area=$display.area}
    }
    Select-StreamMonitor $list $cfg.displayCode
}
function Start-Bridge {
    $vdf=Join-Path $cfg.steam 'steamapps\libraryfolders.vdf'
    $text=if (Test-Path $vdf) {Get-Content $vdf -Raw} else {''}
    $roots=@(Get-Libraries $text $cfg.steam)+@($cfg.extraRoots)
    $active=$false
    $last='UNKNOWN'
    $seen=$null
    $errorText=''
    $prior=@()
    Write-Status 'Watcher ready'
    try {
      while (!(Test-Path $stopFile)) {
       try {
        $v=Get-StreamDisplay
        $online=$false
        if ($v -and (Get-Process sunshine -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath $cfg.log)) {
            $file=Get-Item -LiteralPath $cfg.log
            if ($seen -ne $file.LastWriteTimeUtc) {
                $last=Get-SessionEvent (Get-Content -LiteralPath $cfg.log -Tail 500)
                if ($last -eq 'UNKNOWN') {$last=Get-SessionEvent (Get-Content -LiteralPath $cfg.log)}
                $seen=$file.LastWriteTimeUtc
            }
            $online=$last -eq 'CONNECTED'
        }
        if (!$online) {
            if ($active) {Write-Status 'Disconnected'; $active=$false}
            Restore-Routes
            if (!$v -and $cfg.audio) {
                $now=@(Read-Outputs)
                if ($now.Count -eq 3 -and $now -notcontains $cfg.sink) {
                    $prior=$now
                    if (($prior -join ';') -ne $lastBaseline) {
                        Save-Json $prior "$homeDir\baseline.json"
                        $lastBaseline=$prior -join ';'
                    }
                }
            }
            continue
        }
        if (!$active) {
            $moves=@{}; $previous=0
            if ($cfg.audio -and !(Test-Path $normal)) {
                if (!$prior.Count -and (Test-Path "$homeDir\baseline.json")) {
                    $prior=@(Get-Content "$homeDir\baseline.json" -Raw | ConvertFrom-Json)
                }
                if ($prior.Count -ne 3) {throw 'Start the watcher once with the virtual display disconnected.'}
                if (@(Get-Outputs).Id -notcontains $cfg.sink) {throw 'Playback endpoint unavailable'}
                Save-Json $prior $normal
            }
            Write-Status 'Connected'
            $active=$true
        }
        $games=@(Get-Process | Where-Object {
            $_.MainWindowHandle -ne 0 -and (Test-GamePath $_.Path $roots)
        })
        $steamRoot=$cfg.steam.TrimEnd('\')+'\'
        $procs=@(Get-Process steam,steamwebhelper -ErrorAction SilentlyContinue | Where-Object {
            $_.Path -and $_.Path.StartsWith($steamRoot,[StringComparison]::OrdinalIgnoreCase)
        })+$games
        if ($cfg.audio) {
            foreach ($group in ($procs | Group-Object Path)) {
                $ok=$false
                foreach ($candidate in ($group.Group | Sort-Object StartTime,Id)) {
                    try {Set-AppRoute $candidate $true; $ok=$true; break} catch {continue}
                }
                if (!$ok -and !$warned) {Write-Status 'Some app routes unavailable'; $warned=$true}
            }
            Reset-LocalOutputs
        }
        foreach ($pr in $procs) {if ($pr.Name -ne 'steam') {Move-Game $pr $v.area}}
        $game=$games | Sort-Object StartTime -Descending | Select-Object -First 1
        $big=$procs | Where-Object {$_.Name -eq 'steamwebhelper' -and $_.MainWindowTitle -like '*Big Picture*'} | Select-Object -First 1
        $dest=if($game){$game}else{$big}
        if($cfg.focus -and $dest){
            $handle=$dest.MainWindowHandle
            if($previous -ne $handle){$previous=$handle;$tries=0}
            if($tries -lt 4){
                if([FocusCheck]::IsIconic($handle)){[void][FocusCheck]::ShowWindowAsync($handle,9)}
                if([FocusCheck]::GetForegroundWindow() -ne $handle){
                    [void][FocusCheck]::SetForegroundWindow($handle)
                    if([FocusCheck]::GetForegroundWindow() -ne $handle){
                        $ws=New-Object -ComObject WScript.Shell
                        [void]$ws.AppActivate([int]$dest.Id)
                    }
                }
                $tries++
                if([FocusCheck]::GetForegroundWindow() -eq $handle){Write-Status 'Focus acquired';$tries=4}
                elseif($tries -eq 4){Write-Status 'Windows declined focus'}
            }
        }

       } catch {
           if ($errorText -ne $_.Exception.Message) {$errorText=$_.Exception.Message; Write-Status $errorText}
       } finally {Start-Sleep -Milliseconds 1500}
      }
    } finally {Restore-Routes; Write-Status 'Watcher stopped'}
}
