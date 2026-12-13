# Runs in the signed-in user's session. Sunshine owns display activation and rollback;
# the watcher only restores a saved layout if Sunshine disappears while the virtual display is active.
Add-Type -Path "$PSScriptRoot\DesktopTools.cs"
Add-Type -Path "$PSScriptRoot\Display.cs"
[void][DesktopTools]::SetThreadDpiAwarenessContext([IntPtr](-4))
$saved=@{}
if ($cfg.audio) {
    foreach ($file in 'Endpoint','Route') {Add-Type -Path "$PSScriptRoot\$file.cs"}
    $target='\\?\SWD#MMDEVAPI#'+$cfg.sink+'#{e6327cad-dcec-4949-ae8a-991e976a79d2}'
    $saved=Read-Journal
}
$layoutPaths=Join-Path $homeDir 'layout-paths.bin'
$layoutModes=Join-Path $homeDir 'layout-modes.bin'
$excludes=@(if ($null -ne $cfg.excludes) {$cfg.excludes} else {$DefaultExcludes})

function Write-Status($Message) {
    [IO.Directory]::CreateDirectory($homeDir) | Out-Null
    if ((Test-Path $eventsFile) -and (Get-Item $eventsFile).Length -gt 1MB) {Move-Item $eventsFile "$eventsFile.old" -Force}
    Add-Content $eventsFile "$(Get-Date -Format s) $Message"
}
function Set-Health([string]$Message) {
    if ($Message) { $Message | Set-Content -LiteralPath $healthFile }
    elseif (Test-Path $healthFile) { Remove-Item -LiteralPath $healthFile }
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
        Write-Status "Audio routed: $([IO.Path]::GetFileNameWithoutExtension($path))"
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
    if (!$Enable) {
        $saved.Remove($path); Save-Json $saved $journal
        Write-Status "Audio restored: $([IO.Path]::GetFileNameWithoutExtension($path))"
    }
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
        $moves["$h"]++; Write-Status "Window moved: $($pr.Name)"
    }
}

function Get-StreamDisplay {
    $list=foreach ($display in [VScreen]::List()) {
        [pscustomobject]@{Id=[MonitorMap]::Info($display.name);area=$display.area}
    }
    Select-StreamMonitor $list $cfg.displayCode
}

# Keep a copy of the local layout while the virtual display is inactive.
function Save-SafeLayout {
    $p=$null; $m=$null
    if ([DisplayLayout]::Capture([ref]$p,[ref]$m) -ne 0 -or !$p.Length) {return}
    $old=if (Test-Path $layoutPaths) {[IO.File]::ReadAllBytes($layoutPaths)} else {$null}
    if ($old -and [Convert]::ToBase64String($old) -eq [Convert]::ToBase64String($p)) {return}
    [IO.File]::WriteAllBytes($layoutModes,$m)
    [IO.File]::WriteAllBytes($layoutPaths,$p)
}
function Restore-SafeLayout([switch]$Force) {
    if (!(Get-StreamDisplay) -or !(Test-Path $layoutPaths) -or !(Test-Path $layoutModes)) {return $false}
    $p=[IO.File]::ReadAllBytes($layoutPaths); $m=[IO.File]::ReadAllBytes($layoutModes)
    $check=[DisplayLayout]::Restore($p,$m,$false)
    if ($check -ne 0) {Write-Status "Saved display layout no longer valid ($check). Use Windows Display settings."; return $false}
    $result=[DisplayLayout]::Restore($p,$m,$true)
    Write-Status "Restored local display layout ($result)"
    $result -eq 0
}

function Start-Bridge {
    $vdf=Join-Path $cfg.steam 'steamapps\libraryfolders.vdf'
    $text=if (Test-Path $vdf) {Get-Content $vdf -Raw} else {''}
    $roots=@(Get-Libraries $text $cfg.steam)+@($cfg.extraRoots)
    $safety=$cfg.displaySafety -ne $false
    $active=$false
    $last='UNKNOWN'
    $seen=$null
    $errorText=''
    $prior=@()
    $orphanSince=$null
    $lastBaseline=''
    Write-Status "Watcher ready ($BridgeVersion)"
    Set-Health ''
    try {
      while (!(Test-Path $stopFile)) {
       try {
        $v=Get-StreamDisplay
        $sunshine=[bool](Get-Process sunshine -ErrorAction SilentlyContinue)
        $online=$false
        if ($v -and $sunshine -and (Test-Path -LiteralPath $cfg.log)) {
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
            if ($safety -and $v -and !$sunshine -and (Test-Path $sessionFlag)) {
                # Sunshine vanished mid-session and could not roll the display back.
                if (!$orphanSince) {$orphanSince=Get-Date; Write-Status 'Sunshine stopped while streaming'}
                elseif (((Get-Date)-$orphanSince).TotalSeconds -gt 15) {
                    if (Restore-SafeLayout) {Remove-Item -LiteralPath $sessionFlag}
                    $orphanSince=$null
                }
            } else {
                $orphanSince=$null
                if (Test-Path $sessionFlag) {Remove-Item -LiteralPath $sessionFlag}
            }
            if (!$v) {
                if ($safety) {Save-SafeLayout}
                if ($cfg.audio) {
                    $now=@(Read-Outputs)
                    if ($now.Count -eq 3 -and $now -notcontains $cfg.sink) {
                        $prior=$now
                        if (($prior -join ';') -ne $lastBaseline) {
                            Save-Json $prior "$homeDir\baseline.json"
                            $lastBaseline=$prior -join ';'
                        }
                    }
                }
            }
        } else {
            if (!$active) {
                $moves=@{}; $previous=0
                if ($cfg.audio -and !(Test-Path $normal)) {
                    if (!$prior.Count -and (Test-Path "$homeDir\baseline.json")) {
                        $prior=@(Get-Content "$homeDir\baseline.json" -Raw | ConvertFrom-Json)
                    }
                    if ($prior.Count -ne 3) {
                        $now=@(Read-Outputs)
                        if ($now.Count -eq 3 -and $now -notcontains $cfg.sink) {$prior=$now}
                    }
                    if ($prior.Count -ne 3) {throw 'Audio routing needs to know your normal speakers. Disconnect, wait 5 seconds and reconnect.'}
                    if (@(Get-Outputs).Id -notcontains $cfg.sink) {throw 'The selected streaming audio device is unavailable. Run setup again.'}
                    Save-Json $prior $normal
                }
                New-Item -ItemType File -Path $sessionFlag -Force | Out-Null
                Write-Status 'Connected'
                $active=$true
            }
            $games=@(Get-Process | Where-Object {
                $_.MainWindowHandle -ne 0 -and (Test-GamePath $_.Path $roots $excludes)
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
                # Right after connecting, Sunshine is still switching displays; keep trying for a minute,
                # then leave focus alone so the PC stays usable.
                if($previous -ne $handle){$previous=$handle;$focusUntil=(Get-Date).AddSeconds(60);$focusState='trying'}
                if($focusState -eq 'trying'){
                    if([FocusCheck]::IsIconic($handle)){[void][FocusCheck]::ShowWindowAsync($handle,9)}
                    if([FocusCheck]::Force($handle)){Write-Status "Focus acquired: $($dest.Name)";$focusState='done'}
                    elseif((Get-Date) -gt $focusUntil){
                        $fgName=(Get-Process -Id ([FocusCheck]::ForegroundProcessId()) -ErrorAction SilentlyContinue).Name
                        Write-Status "Windows declined focus (foreground: $(if($fgName){$fgName}else{'unknown'}))"
                        $focusState='declined'
                    }
                }
            }
        }
        if ($errorText) {$errorText=''; Set-Health ''}
       } catch {
           if ($errorText -ne $_.Exception.Message) {$errorText=$_.Exception.Message; Write-Status $errorText; Set-Health $errorText}
       } finally {Start-Sleep -Milliseconds 1500}
      }
    } finally {Restore-Routes; Set-Health ''; Write-Status 'Watcher stopped'}
}
