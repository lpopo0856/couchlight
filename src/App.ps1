# Control panel and setup wizard. Started with: Bridge.ps1 ui
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Path "$PSScriptRoot\DesktopTools.cs"
Add-Type -Path "$PSScriptRoot\Endpoint.cs"

$script:zh = (Get-UICulture).Name -like 'zh*'
function T([string]$Zh, [string]$En) { if ($script:zh) { $Zh } else { $En } }

$script:Ui = @{
    Font   = [Drawing.Font]::new($(if ($script:zh) { 'Microsoft JhengHei UI' } else { 'Segoe UI' }), 10)
    Bold   = [Drawing.Font]::new($(if ($script:zh) { 'Microsoft JhengHei UI' } else { 'Segoe UI' }), 10, [Drawing.FontStyle]::Bold)
    Title  = [Drawing.Font]::new($(if ($script:zh) { 'Microsoft JhengHei UI' } else { 'Segoe UI' }), 14, [Drawing.FontStyle]::Bold)
    Mono   = [Drawing.Font]::new('Consolas', 9)
    Green  = [Drawing.Color]::FromArgb(22, 128, 60)
    Red    = [Drawing.Color]::FromArgb(190, 40, 40)
    Gray   = [Drawing.Color]::FromArgb(110, 110, 110)
    Amber  = [Drawing.Color]::FromArgb(176, 110, 0)
}

function Show-Message([string]$Text, [string]$Kind = 'Information', [string]$Buttons = 'OK') {
    [Windows.Forms.MessageBox]::Show($Text, 'LivingRoom Bridge', $Buttons, $Kind)
}

# Runs Bridge.ps1 in a hidden child process and keeps the window responsive.
function Invoke-BridgeCli([string[]]$Arguments) {
    $out = [IO.Path]::GetTempFileName(); $err = [IO.Path]::GetTempFileName()
    try {
        $argList = @('-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$($script:Entry)`"") + $Arguments
        if ($script:homeDir -ne (Join-Path $env:LOCALAPPDATA 'LivingRoomBridge')) { $argList += @('-ProfileDir', "`"$($script:homeDir)`"") }
        $p = Start-Process (Get-PwshPath) -ArgumentList $argList -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
        while (!$p.HasExited) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
        $p.WaitForExit()
        $e = (Get-Content $err -Raw) -replace '\x1b\[[0-9;]*m', ''
        [pscustomobject]@{ Ok = $p.ExitCode -eq 0 -and !$e; Out = (Get-Content $out -Raw); Err = ($e -replace '(?m)^.*Bridge\.ps1:\s*', '').Trim() }
    } finally { Remove-Item $out, $err -ErrorAction SilentlyContinue }
}

function Invoke-WithWait([scriptblock]$Work) {
    $script:Form.UseWaitCursor = $true; $script:Form.Enabled = $false
    try { & $Work } catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
    finally { $script:Form.Enabled = $true; $script:Form.UseWaitCursor = $false; Update-BridgeStatus }
}

function Test-VirtualActive($Config) {
    if (!$Config) { return $false }
    $list = foreach ($d in [VScreen]::List()) { [pscustomobject]@{ Id = [MonitorMap]::Info($d.name) } }
    try { [bool](Select-StreamMonitor $list $Config.displayCode) } catch { $true }
}

function New-Label([string]$Text, $Font = $script:Ui.Font) {
    [Windows.Forms.Label]@{ Text = $Text; AutoSize = $true; Font = $Font; Margin = [Windows.Forms.Padding]::new(0, 5, 18, 5) }
}

function New-Button([string]$Text, [scriptblock]$OnClick, $Parent) {
    $b = [Windows.Forms.Button]@{ Text = $Text; AutoSize = $true; Padding = [Windows.Forms.Padding]::new(8, 3, 8, 3); Margin = [Windows.Forms.Padding]::new(0, 0, 8, 8) }
    $b.Add_Click($OnClick); $Parent.Controls.Add($b); $b
}

# ---------------------------------------------------------------- setup wizard
function Show-SetupDialog {
    $cfg = try { Read-Profile } catch { $null }
    $log = if ($cfg) { $cfg.log } else { "$env:ProgramFiles\Sunshine\config\sunshine.log" }
    try { $devices = @(Get-Devices $log) }
    catch { Show-Message ((T '找不到 Sunshine 的螢幕清單。請先安裝 Sunshine、建立虛擬螢幕並重新啟動 Sunshine。' 'Sunshine''s display list was not found. Install Sunshine, create a virtual display and restart Sunshine.') + "`n`n$($_.Exception.Message)") 'Warning' | Out-Null; return }
    if (!$devices.Count) { Show-Message (T 'Sunshine 沒有列出任何支援 EDID 的螢幕。' 'Sunshine lists no EDID-capable displays.') 'Warning' | Out-Null; return }
    $outputs = @(Get-Outputs | Where-Object { !$_.Microphone } | Sort-Object { !$_.Suggested }, Name)

    $dlg = [Windows.Forms.Form]@{
        Text = T 'LivingRoom Bridge 設定' 'LivingRoom Bridge setup'; Font = $script:Ui.Font; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
        FormBorderStyle = 'FixedDialog'; MaximizeBox = $false; MinimizeBox = $false; StartPosition = 'CenterParent'; Padding = [Windows.Forms.Padding]::new(14)
    }
    if (Test-Path $script:IconFile) { $dlg.Icon = [Drawing.Icon]::new($script:IconFile) }
    $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2; Dock = 'Fill' }
    $dlg.Controls.Add($grid)
    function Add-Row([string]$Label, $Control, [string]$Hint) {
        $grid.Controls.Add((New-Label $Label))
        if ($Hint) {
            $stack = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; FlowDirection = 'TopDown'; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0) }
            $stack.Controls.Add($Control)
            $h = New-Label $Hint; $h.ForeColor = $script:Ui.Gray; $h.MaximumSize = [Drawing.Size]::new(430, 0); $h.Margin = [Windows.Forms.Padding]::new(0, 0, 0, 6)
            $stack.Controls.Add($h); $grid.Controls.Add($stack)
        } else { $grid.Controls.Add($Control) }
    }

    $displayBox = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 430 }
    foreach ($d in $devices) {
        $state = if ($d.display_name) { T '使用中' 'active' } else { T '未啟用' 'inactive' }
        [void]$displayBox.Items.Add("$($d.friendly_name)  [$(Get-DisplayCode $d)]  ($state)")
    }
    $pick = if ($cfg) { $devices | Where-Object device_id -eq $cfg.displayId | Select-Object -First 1 } else { Select-LikelyVirtual $devices }
    $displayBox.SelectedIndex = if ($pick) { [array]::IndexOf($devices, $pick) } else { 0 }
    Add-Row (T '虛擬螢幕' 'Virtual display') $displayBox (T '選擇 Sunshine 要串流的虛擬螢幕，不要選實體螢幕。' 'Pick the virtual display Sunshine should stream. Never pick a physical monitor.')

    $mode = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0) }
    function New-Number([int]$Min, [int]$Max, [int]$Width, [int]$Value) {
        $n = [Windows.Forms.NumericUpDown]::new(); $n.Width = $Width
        $n.Maximum = $Max; $n.Minimum = $Min; $n.Value = [Math]::Min($Max, [Math]::Max($Min, $Value)); $n
    }
    $w = New-Number 320 16384 80 $(if ($cfg) { $cfg.width } else { 1920 })
    $h = New-Number 200 16384 80 $(if ($cfg) { $cfg.height } else { 1080 })
    $hz = New-Number 1 500 60 $(if ($cfg) { $cfg.hz } else { 60 })
    $mode.Controls.AddRange(@($w, (New-Label '×'), $h, (New-Label '@'), $hz, (New-Label 'Hz')))
    Add-Row (T '解析度' 'Resolution') $mode (T '和 Moonlight 用戶端設定相同。' 'Match your Moonlight client settings.')

    $focus = [Windows.Forms.CheckBox]@{ Text = T '遊戲啟動時自動切換焦點（讓手把有反應）' 'Bring games to the front at launch (controller input)'; AutoSize = $true; Checked = $(if ($cfg) { $cfg.focus } else { $true }) }
    Add-Row (T '焦點' 'Focus') $focus ''

    $audioStack = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; FlowDirection = 'TopDown'; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0) }
    $audio = [Windows.Forms.CheckBox]@{ Text = T '遊戲聲音送到電視，PC 其他聲音留在本機' 'Send game audio to the TV, keep other PC audio local'; AutoSize = $true; Checked = $(if ($cfg) { $cfg.audio } else { $false }) }
    $sinkBox = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 430 }
    foreach ($o in $outputs) { [void]$sinkBox.Items.Add("$($o.Name) — $($o.Label)$(if ($o.Suggested) { T '（建議）' ' (suggested)' })") }
    if ($outputs.Count) {
        $sel = if ($cfg -and $cfg.sink) { [array]::IndexOf(@($outputs.Id), $cfg.sink) } else { 0 }
        $sinkBox.SelectedIndex = [Math]::Max(0, $sel)
    }
    $sinkBox.Enabled = $audio.Checked
    $audio.Add_CheckedChanged({ $sinkBox.Enabled = $audio.Checked })
    $audioStack.Controls.AddRange(@($audio, $sinkBox))
    Add-Row (T '音訊分流' 'Audio routing') $audioStack (T '選 Sunshine 專用的虛擬喇叭（通常是 Steam Streaming Speakers）。Moonlight 要開啟「在主機播放音訊」。使用未公開的 Windows 介面，預設關閉。' 'Pick a virtual speaker dedicated to Sunshine (usually Steam Streaming Speakers). Enable "Play audio on host PC" in Moonlight. Uses undocumented Windows interfaces; off by default.')

    $ex = [Windows.Forms.TextBox]@{ Multiline = $true; Width = 430; Height = 70; ScrollBars = 'Vertical'
        Text = (@(if ($cfg -and $null -ne $cfg.excludes) { $cfg.excludes } else { $script:DefaultExcludes }) -join "`r`n") }
    Add-Row (T '不當成遊戲' 'Not games') $ex (T '一行一個：Steam 遊戲庫裡的資料夾名稱，或完整路徑。這些程式不會被搬到電視或改音訊。' 'One per line: a folder name in a Steam library, or a full path. These programs are never moved or rerouted.')

    $buttons = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; Dock = 'Fill'; Margin = [Windows.Forms.Padding]::new(0, 10, 0, 0) }
    $grid.Controls.Add([Windows.Forms.Label]@{ AutoSize = $true }); $grid.Controls.Add($buttons)
    $save = New-Button (T '儲存' 'Save') {} $buttons
    $cancel = New-Button (T '取消' 'Cancel') { $dlg.DialogResult = 'Cancel' } $buttons
    if (Test-Path $script:originalConf) {
        New-Button (T '還原 Sunshine 原本設定' 'Restore original Sunshine settings') {
            if ((Show-Message (T '會把 Sunshine 的螢幕和音訊設定還原成第一次套用前的樣子，並重新啟動 Sunshine（會中斷串流，需要管理員權限）。繼續？' 'Restores Sunshine''s display and audio settings to how they were before the first apply, then restarts Sunshine (ends any stream, needs administrator approval). Continue?') 'Warning' 'OKCancel') -ne 'OK') { return }
            $r = Invoke-BridgeCli @('unapply')
            if ($r.Ok) { Show-Message (T '已還原 Sunshine 原本設定。' 'Original Sunshine settings restored.') | Out-Null; $dlg.DialogResult = 'Cancel' } else { Show-Message $r.Err 'Error' | Out-Null }
        } $buttons | Out-Null
    }
    $dlg.AcceptButton = $save; $dlg.CancelButton = $cancel

    $save.Add_Click({
        try {
            $sink = if ($audio.Checked -and $sinkBox.SelectedIndex -ge 0) { $outputs[$sinkBox.SelectedIndex].Id } else { '' }
            if ($audio.Checked -and !$sink) { throw (T '找不到可用的播放裝置。' 'No playback device available.') }
            if ($sink) {
                foreach ($role in 0, 1, 2) { if ([LivingRoom]::Endpoint($role) -eq $sink) { throw (T '這個裝置目前是 Windows 預設喇叭。請先斷線，並在 Windows 音效設定把預設改回你自己的喇叭或耳機。' 'That device is currently the Windows default. Disconnect first and set your own speakers or headphones as the default in Windows Sound settings.') } }
            }
            $journal = Read-Journal
            if ($journal.Count -and $cfg -and $cfg.sink -and $sink -ne $cfg.sink) { throw (T '還有遊戲音訊等待還原，暫時不能更換音訊裝置。請先在未串流時開啟那些遊戲一次。' 'Some game audio is still waiting to be restored, so the audio device cannot change yet. Open those games once while not streaming.') }
            $new = New-BridgeProfile -Device $devices[$displayBox.SelectedIndex] -Log $log -Steam (Get-SteamPath) `
                -Width ([int]$w.Value) -Height ([int]$h.Value) -Hz ([int]$hz.Value) -Audio $audio.Checked -Sink $sink -Focus $focus.Checked `
                -Excludes @($ex.Lines | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -ExtraRoots @(if ($cfg) { $cfg.extraRoots }) `
                -DisplaySafety $(if ($cfg -and $null -ne $cfg.displaySafety) { $cfg.displaySafety } else { $true })
            $script:SetupResult = $new
            $dlg.DialogResult = 'OK'
        } catch { Show-Message $_.Exception.Message 'Warning' | Out-Null }
    })

    $script:SetupResult = $null
    if ($dlg.ShowDialog($script:Form) -ne 'OK' -or !$script:SetupResult) { return }
    $new = $script:SetupResult
    Invoke-WithWait {
        $wasRunning = Test-Running
        if ($wasRunning) { Stop-Bridge }
        Save-BridgeProfile $new
        if ((Get-ApplyState ([pscustomobject]$new)) -ne 'applied') {
            if ((Show-Message (T '設定已儲存。現在要把螢幕設定寫入 Sunshine 嗎？會先備份原本設定、重新啟動 Sunshine（會中斷串流），並要求管理員權限。' 'Settings saved. Write the display settings to Sunshine now? The original settings are backed up first, Sunshine restarts (ending any stream) and administrator approval is required.') 'Question' 'YesNo') -eq 'Yes') {
                $r = Invoke-BridgeCli @('apply'); if (!$r.Ok) { throw $r.Err }
            }
        }
        if ($wasRunning -or (Show-Message (T '要現在啟動監控，並在每次登入 Windows 時自動啟動嗎？' 'Start the watcher now and at every Windows sign-in?') 'Question' 'YesNo') -eq 'Yes') {
            if (!(Test-Path $script:LinkFile)) { New-BridgeShortcut $script:LinkFile 'run' }
            if (!(Start-BridgeBackground)) { throw ((T '監控沒有啟動，請看紀錄檔：' 'The watcher did not start. See the log: ') + $script:eventsFile) }
        }
    }
}

# ---------------------------------------------------------------- main window
function Update-BridgeStatus {
    $s = $script:Rows; $c = $script:Ui
    function Set-Row($Key, $Text, $Color) { $s[$Key].Text = $Text; $s[$Key].ForeColor = $Color }
    try {
        $cfg = try { Read-Profile } catch { $script:ProfileError = $_.Exception.Message; $null }
        $running = Test-Running
        $script:BtnToggle.Enabled = [bool]$cfg -or $running
        $script:BtnToggle.Text = if ($running) { T '停止監控' 'Stop watcher' } else { T '啟動監控' 'Start watcher' }
        $script:BtnSetup.Font = if ($cfg) { $c.Font } else { $c.Bold }

        if (!$cfg) {
            $script:Hint.Text = if ($script:ProfileError -and (Test-Path $script:profileFile)) { (T '設定檔有問題，請按「設定」重新設定：' 'The profile is invalid. Click Setup to recreate it: ') + $script:ProfileError } else { T '尚未設定。按「設定…」開始，大約一分鐘。' 'Not set up yet. Click "Setup…" to begin; it takes about a minute.' }
            $script:Hint.ForeColor = $c.Amber
        } else { $script:Hint.Text = '' }
        $script:Hint.Visible = [bool]$script:Hint.Text

        if ($running) { Set-Row 'watch' (T '執行中' 'Running') $c.Green } else { Set-Row 'watch' (T '已停止' 'Stopped') $(if ($cfg) { $c.Red } else { $c.Gray }) }

        $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
        $proc = [bool](Get-Process sunshine -ErrorAction SilentlyContinue)
        if ($proc) { Set-Row 'sun' (T '執行中' 'Running') $c.Green }
        elseif ($svc) { Set-Row 'sun' "$($svc.Status)" $c.Red }
        else { Set-Row 'sun' (T '找不到' 'Not found') $c.Red }

        $script:BtnApply.Visible = $false
        if ($cfg) {
            switch (Get-ApplyState $cfg) {
                'applied' { Set-Row 'conf' (T '已套用' 'Applied') $c.Green }
                'pending' { Set-Row 'conf' (T '尚未套用' 'Not applied') $c.Amber; $script:BtnApply.Visible = $true }
                default   { Set-Row 'conf' (T '找不到 sunshine.conf' 'sunshine.conf not found') $c.Red }
            }
        } else { Set-Row 'conf' '—' $c.Gray }

        $vdd = Test-VirtualActive $cfg
        Set-Row 'vdd' $(if (!$cfg) { '—' } elseif ($vdd) { T '啟用' 'Active' } else { T '未啟用' 'Inactive' }) $(if ($vdd) { $c.Green } else { $c.Gray })

        $streaming = Test-Path $script:sessionFlag
        if ($streaming -and $running) { Set-Row 'stream' (T '串流中' 'Streaming') $c.Green }
        elseif ($streaming) { Set-Row 'stream' (T '上次串流未正常結束' 'Last stream did not end cleanly') $c.Amber }
        else { Set-Row 'stream' (T '未串流（本機模式）' 'Not streaming (local)') $c.Gray }

        $j = Read-Journal
        if ($cfg -and !$cfg.audio) { Set-Row 'audio' (T '未啟用' 'Off') $c.Gray }
        elseif (!$j.Count) { Set-Row 'audio' (T '無待還原' 'Nothing pending') $c.Gray }
        else {
            $names = ($j.Keys | ForEach-Object { [IO.Path]::GetFileNameWithoutExtension($_) }) -join ', '
            if ($streaming) { Set-Row 'audio' ((T '送到電視：' 'On TV: ') + $names) $c.Gray }
            else { Set-Row 'audio' ((T '待還原（下次開啟時）：' 'Pending (next launch): ') + $names) $c.Amber }
        }

        $auto = Test-Path $script:LinkFile
        Set-Row 'auto' $(if ($auto) { T '開啟' 'On' } else { T '關閉' 'Off' }) $(if ($auto) { $c.Green } else { $c.Gray })
        $script:BtnAuto.Text = if ($auto) { T '關閉開機自動啟動' 'Disable start at sign-in' } else { T '開啟開機自動啟動' 'Enable start at sign-in' }
        $script:BtnAuto.Enabled = [bool]$cfg

        $problem = if (Test-Path $script:healthFile) { (Get-Content $script:healthFile -Raw).Trim() } else { '' }
        if ($problem) { Set-Row 'health' $problem $c.Red } else { Set-Row 'health' (T '無' 'None') $c.Gray }

        $lines = if (Test-Path $script:eventsFile) { Get-Content $script:eventsFile -Tail 14 } else { @() }
        $text = ($lines | ForEach-Object { $_ -replace '^(\d{4}-\d\d-\d\d)T', '$1 ' }) -join "`r`n"
        if ($script:LogBox.Text -ne $text) { $script:LogBox.Text = $text; $script:LogBox.SelectionStart = $script:LogBox.TextLength; $script:LogBox.ScrollToCaret() }
    } catch { $script:Hint.Text = $_.Exception.Message; $script:Hint.ForeColor = $c.Red }
}

function New-BridgeWindow {
    $c = $script:Ui
    $form = [Windows.Forms.Form]@{
        Text = 'LivingRoom Bridge'; Font = $c.Font; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
        FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; StartPosition = 'CenterScreen'; Padding = [Windows.Forms.Padding]::new(14)
    }
    if (Test-Path $script:IconFile) { $form.Icon = [Drawing.Icon]::new($script:IconFile) }
    $script:Form = $form
    $root = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 1; Dock = 'Fill' }
    $form.Controls.Add($root)

    $head = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0, 0, 0, 6) }
    $head.Controls.Add((New-Label 'LivingRoom Bridge' $c.Title))
    $ver = New-Label "v$BridgeVersion"; $ver.ForeColor = $c.Gray; $ver.Margin = [Windows.Forms.Padding]::new(0, 10, 0, 0)
    $head.Controls.Add($ver); $root.Controls.Add($head)

    $script:Hint = New-Label ''; $script:Hint.MaximumSize = [Drawing.Size]::new(600, 0); $root.Controls.Add($script:Hint)

    $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2; Margin = [Windows.Forms.Padding]::new(0, 0, 0, 10) }
    $root.Controls.Add($grid)
    $script:Rows = [ordered]@{}
    foreach ($row in @(
        @('watch', (T '監控程式' 'Watcher')), @('sun', 'Sunshine'), @('conf', (T 'Sunshine 設定' 'Sunshine settings')),
        @('stream', (T '串流' 'Streaming')), @('vdd', (T '虛擬螢幕' 'Virtual display')), @('audio', (T '遊戲音訊' 'Game audio')),
        @('auto', (T '開機自動啟動' 'Start at sign-in')), @('health', (T '問題' 'Problems')))) {
        $grid.Controls.Add((New-Label $row[1]))
        $v = New-Label '…' $c.Bold; $v.MaximumSize = [Drawing.Size]::new(440, 0)
        $grid.Controls.Add($v); $script:Rows[$row[0]] = $v
    }

    $bar = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; MaximumSize = [Drawing.Size]::new(620, 0) }
    $root.Controls.Add($bar)
    $script:BtnToggle = New-Button '…' {
        Invoke-WithWait {
            if (Test-Running) {
                $msg = if (Test-Path $script:sessionFlag) { T '正在串流。停止監控會把遊戲聲音改回 PC，但不會中斷串流。確定停止？' 'A stream is active. Stopping returns game audio to the PC but keeps the stream running. Stop?' } else { T '停止監控並還原音訊設定？' 'Stop the watcher and restore audio settings?' }
                if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
                Stop-Bridge
            } elseif (!(Start-BridgeBackground)) { throw ((T '監控沒有啟動，請看紀錄檔：' 'The watcher did not start. See the log: ') + $script:eventsFile) }
        }
    } $bar
    $script:BtnSetup = New-Button (T '設定…' 'Setup…') { Show-SetupDialog; Update-BridgeStatus } $bar
    $script:BtnApply = New-Button (T '套用到 Sunshine' 'Apply to Sunshine') {
        if ((Show-Message (T '會備份並修改 Sunshine 設定、重新啟動 Sunshine（會中斷串流），需要管理員權限。繼續？' 'Backs up and updates Sunshine''s settings, then restarts Sunshine (ends any stream). Needs administrator approval. Continue?') 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @('apply'); if (!$r.Ok) { throw $r.Err } }
    } $bar
    $script:BtnAuto = New-Button '…' {
        Invoke-WithWait {
            if (Test-Path $script:LinkFile) {
                if (!(Test-OwnShortcut $script:LinkFile)) { throw (T '開機捷徑指向其他位置的 LivingRoom Bridge，未變更。' 'The sign-in shortcut points to another copy of LivingRoom Bridge; left unchanged.') }
                Remove-Item -LiteralPath $script:LinkFile
            } else { New-BridgeShortcut $script:LinkFile 'run' }
        }
    } $bar
    New-Button (T '救援還原' 'Recover') {
        if ((Show-Message (T '會停止監控、還原遊戲音訊，並在虛擬螢幕仍啟用時還原本機螢幕排列。請先從 Moonlight 斷線。繼續？' 'Stops the watcher, restores game audio and, if the virtual display is still active, the local display layout. Disconnect Moonlight first. Continue?') 'Warning' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait {
            $r = Invoke-BridgeCli @('restore')
            if ($r.Ok) { Show-Message (T '已還原。監控已停止，按「啟動監控」可重新開始。' 'Restored. The watcher is stopped; click Start watcher to resume.') | Out-Null } else { throw $r.Err }
        }
    } $bar | Out-Null
    New-Button (T '建立桌面捷徑' 'Desktop shortcut') {
        Invoke-WithWait {
            $path = Join-Path ([Environment]::GetFolderPath('Desktop')) 'LivingRoom Bridge.lnk'
            New-BridgeShortcut $path 'ui'
            Show-Message ((T '已建立：' 'Created: ') + $path) | Out-Null
        }
    } $bar | Out-Null
    New-Button (T '紀錄檔' 'Log') { if (Test-Path $script:eventsFile) { Start-Process notepad.exe "`"$($script:eventsFile)`"" } } $bar | Out-Null
    New-Button (T '說明' 'Help') { Start-Process notepad.exe "`"$(Join-Path $script:AppRoot $(T 'README.zh-TW.md' 'README.md'))`"" } $bar | Out-Null

    $root.Controls.Add((New-Label (T '最近紀錄' 'Recent events')))
    $script:LogBox = [Windows.Forms.TextBox]@{ Multiline = $true; ReadOnly = $true; ScrollBars = 'Vertical'; WordWrap = $false; Font = $c.Mono; Size = [Drawing.Size]::new(600, 170) }
    $root.Controls.Add($script:LogBox)

    $script:Timer = [Windows.Forms.Timer]@{ Interval = 2000 }
    $script:Timer.Add_Tick({ if ($script:Form -and $script:Form.Enabled) { Update-BridgeStatus } })
    $form.Add_Shown({ Update-BridgeStatus; $script:Timer.Start() })
    $form.Add_FormClosed({ $script:Timer.Stop(); $script:Timer.Dispose() })
    $form
}

function Show-BridgeApp {
    $mutex = [Threading.Mutex]::new($false, 'Local\LivingRoomBridgeUI')
    if (!$mutex.WaitOne(0)) { return }
    try {
        [void][Windows.Forms.Application]::SetHighDpiMode([Windows.Forms.HighDpiMode]::PerMonitorV2)
        [Windows.Forms.Application]::EnableVisualStyles()
        $form = New-BridgeWindow
        [void]$form.ShowDialog()
    } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}
