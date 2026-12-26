# SPDX-License-Identifier: GPL-3.0-or-later
# Runs in the signed-in user's session. Sunshine owns display activation and rollback;
# the watcher only restores a saved layout if Sunshine disappears while the virtual display is active.
# Audio is Sunshine's job too: with audio_sink set it moves all host audio to the TV while streaming.
Add-Type -Path "$PSScriptRoot\DesktopTools.cs"
Add-Type -Path "$PSScriptRoot\Display.cs"
[void][DesktopTools]::SetThreadDpiAwarenessContext([IntPtr](-4))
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
# Notification-area icon while the watcher runs: double-click opens the panel, right-click for common actions.
# The loop below pumps window messages while it waits, so the menu stays responsive.
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
function Start-ProfileProcess([string[]]$Arguments) { Start-CouchlightProcess ($Arguments + @('-ProfileDir', "`"$homeDir`"")) }
function New-TrayIcon {
    try {
        $menu = [Windows.Forms.ContextMenuStrip]::new()
        $open = $menu.Items.Add((T 'open_control_panel')); $open.Font = [Drawing.Font]::new($open.Font, [Drawing.FontStyle]::Bold)
        $open.Add_Click({ Start-ProfileProcess @('ui') })
        $menu.Items.Add((T 'pair_a_device_2')).Add_Click({ Start-ProfileProcess @('pair') })
        $menu.Items.Add((T 'open_sunshine_admin_page')).Add_Click({ Start-ProfileProcess @('admin') })
        # Language: globe picture plus the word in all five languages, so anyone can find it.
        $lang = [Windows.Forms.ToolStripMenuItem]@{ Text = (Get-LanguageTooltip); Image = (New-GlobeImage 16) }
        $choice = Get-LanguageChoice
        $names = [ordered]@{ 'auto' = (T 'language_auto') }; foreach ($k in $Languages.Keys) { $names[$k] = $Languages[$k] }
        foreach ($k in $names.Keys) {
            $sub = [Windows.Forms.ToolStripMenuItem]@{ Text = $names[$k]; Tag = $k; Checked = ($k -eq $choice) }
            $sub.Add_Click({ param($s) Set-LanguageChoice $s.Tag; $script:RebuildTray=$true })
            [void]$lang.DropDownItems.Add($sub)
        }
        [void]$menu.Items.Add($lang)
        [void]$menu.Items.Add('-')
        $menu.Items.Add((T 'stop_couchlight_2')).Add_Click({ New-Item -ItemType File -Path $stopFile -Force | Out-Null })
        $icon = [Windows.Forms.NotifyIcon]@{ Text = 'Couchlight'; ContextMenuStrip = $menu; Visible = $true }
        $icon.Icon = if (Test-Path $IconFile) { [Drawing.Icon]::new($IconFile) } else { [Drawing.SystemIcons]::Application }
        $icon.Add_MouseDoubleClick({ Start-ProfileProcess @('ui') })
        $icon
    } catch { Write-Status "Tray icon unavailable: $($_.Exception.Message)"; $null }
}
function Set-TrayText([string]$State) {
    if ($script:Tray) { $t = "Couchlight - $State"; if ($script:Tray.Text -ne $t) { $script:Tray.Text = $t.Substring(0, [Math]::Min(63, $t.Length)) } }
}
function Wait-Pumping([int]$Milliseconds) {
    $until = [DateTime]::UtcNow.AddMilliseconds($Milliseconds)
    while ([DateTime]::UtcNow -lt $until) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
}

# A Moonlight client waiting for its PIN shows up in Sunshine's pending list. Open the PIN window once per request,
# so nobody has to visit Sunshine's web page. Needs the password Couchlight manages; silent until it has one.
$script:PairPrompted=@{}
$script:PairError=''
function Watch-Pairing {
    if (!(Test-Path $credFile) -or !(Test-Path $pinFile)) {return}
    try {$pending=@(Get-PendingPairings); $script:PairError=''}
    catch {
        if ($script:PairError -ne $_.Exception.Message) {$script:PairError=$_.Exception.Message; Write-Status "Pairing check: $($script:PairError)"}
        return
    }
    $ids=@($pending | ForEach-Object {$_.id})
    foreach ($old in @($script:PairPrompted.Keys)) {if ($old -notin $ids) {$script:PairPrompted.Remove($old)}}
    foreach ($p in $pending) {
        if ($script:PairPrompted.ContainsKey($p.id) -or $p.id -notmatch '^[0-9a-fA-F]{32}$') {continue}
        $script:PairPrompted[$p.id]=[DateTime]::UtcNow
        Write-Status "Pairing request from $($p.name) ($($p.address), $(Get-AddressKind $p.address))"
        Start-ProfileProcess @('pair', '-PairingId', $p.id)
    }
    Write-PendingPairingFile @($pending | Where-Object {$script:PairPrompted.ContainsKey($_.id)})
}

# Rewritten on every check while something waits, so readers can tell a fresh list from a watcher that stopped.
function Write-PendingPairingFile($Pending) {
    if (!$Pending.Count) {
        if (Test-Path -LiteralPath $pendingFile) {Remove-Item -LiteralPath $pendingFile -ErrorAction SilentlyContinue}
        return
    }
    $rows=@($Pending | ForEach-Object {[ordered]@{id=$_.id; name="$($_.name)"; address="$($_.address)"; firstSeenUnix=[DateTimeOffset]::new($script:PairPrompted[$_.id]).ToUnixTimeSeconds()}})
    $tmp="$pendingFile.tmp"
    [IO.File]::WriteAllText($tmp, (ConvertTo-Json -InputObject $rows -Depth 3))
    [IO.File]::Move($tmp, $pendingFile, $true)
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
    if (!(Get-StreamDisplay)) {return $false}
    $p=$null; $m=$null
    if ((Test-Path $layoutPaths) -and (Test-Path $layoutModes)) {
        $p=[IO.File]::ReadAllBytes($layoutPaths); $m=[IO.File]::ReadAllBytes($layoutModes)
        $result=[DisplayLayout]::Restore($p,$m,$false)
        if ($result -eq 0) {
            $result=[DisplayLayout]::Restore($p,$m,$true)
            Write-Status "Restored local display layout ($result)"
            if ($result -eq 0) {return $true}
        } else {Write-Status "Saved display layout no longer valid ($result)"}
    }
    # A snapshot can stop matching after a restart. Turn off just the virtual display and keep the other screens.
    $result=[DisplayLayout]::TurnOff($cfg.displayCode,$p,$m)
    if ($result -eq 0) {Write-Status 'Turned off the virtual display'; return $true}
    Write-Status "Could not turn off the virtual display ($result). Use Windows Display settings."
    $false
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
    $orphanSince=$null
    $tick=0
    $script:Tray=New-TrayIcon
    Write-Status "Watcher ready ($BridgeVersion)"
    Set-Health ''
    try {
      while (!(Test-Path $stopFile)) {
       try {
        $v=Get-StreamDisplay
        $sunshine=[bool](Get-Process sunshine -ErrorAction SilentlyContinue)
        if ($sunshine -and (++$tick % 2) -eq 0) {Watch-Pairing}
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
            if (!$v -and $safety) {Save-SafeLayout}
        } else {
            if (!$active) {
                $moves=@{}; $previous=0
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
        # Another window changed the language: rebuild the tray menu in it.
        if ($script:RebuildTray -or (Test-LanguageChanged)) {
            $script:RebuildTray=$false
            Initialize-Language
            if ($script:Tray) {$script:Tray.Visible=$false; $script:Tray.Dispose()}
            $script:Tray=New-TrayIcon
        }
        Set-TrayText $(if ($active) {T 'streaming'} else {T 'ready'})
        if ($errorText) {$errorText=''; Set-Health ''}
       } catch {
           if ($errorText -ne $_.Exception.Message) {$errorText=$_.Exception.Message; Write-Status $errorText; Set-Health $errorText}
       } finally {Wait-Pumping 1500}
      }
    } finally {
        if ($script:Tray) {$script:Tray.Visible=$false; $script:Tray.Dispose()}
        Set-Health ''; Write-Status 'Watcher stopped'
        if (Test-Path -LiteralPath $pendingFile) {Remove-Item -LiteralPath $pendingFile -ErrorAction SilentlyContinue}
    }
}
