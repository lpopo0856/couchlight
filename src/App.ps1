# Control panel and setup wizard. Started with: Couchlight.ps1 ui
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Path "$PSScriptRoot\DesktopTools.cs"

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
    [Windows.Forms.MessageBox]::Show($Text, 'Couchlight', $Buttons, $Kind)
}

# Runs Couchlight.ps1 in a hidden child process and keeps the window responsive.
function Invoke-BridgeCli([string[]]$Arguments) {
    $out = [IO.Path]::GetTempFileName(); $err = [IO.Path]::GetTempFileName()
    try {
        $argList = @('-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$($script:Entry)`"") + $Arguments
        $argList += @('-ProfileDir', "`"$($script:homeDir)`"")
        $p = Start-Process (Get-PwshPath) -ArgumentList $argList -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
        while (!$p.HasExited) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
        $p.WaitForExit()
        $e = (Get-Content $err -Raw) -replace '\x1b\[[0-9;]*m', ''
        [pscustomobject]@{ Ok = $p.ExitCode -eq 0 -and !$e; Out = (Get-Content $out -Raw); Err = ($e -replace '(?m)^.*Couchlight\.ps1:\s*', '').Trim() }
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
        Text = T 'Couchlight 設定' 'Couchlight setup'; Font = $script:Ui.Font; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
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
    function New-Number([int]$Min, [int]$Max, [int]$Width, [decimal]$Value, [int]$Decimals = 0) {
        $n = [Windows.Forms.NumericUpDown]::new(); $n.Width = $Width; $n.DecimalPlaces = $Decimals
        $n.Maximum = $Max; $n.Minimum = $Min; $n.Value = [Math]::Min([decimal]$Max, [Math]::Max([decimal]$Min, $Value)); $n
    }
    $w = New-Number 320 16384 80 $(if ($cfg) { $cfg.width } else { 1920 })
    $h = New-Number 200 16384 80 $(if ($cfg) { $cfg.height } else { 1080 })
    $hz = New-Number 1 500 70 $(if ($cfg) { [decimal][double]$cfg.hz } else { 60 }) 2
    $mode.Controls.AddRange(@($w, (New-Label '×'), $h, (New-Label '@'), $hz, (New-Label 'Hz')))
    Add-Row (T '解析度' 'Resolution') $mode (T '和 Moonlight 用戶端設定相同。電視不是剛好 60 Hz 時（例如 59.95），填電視的實際更新率可避免週期性掉幀。' 'Match your Moonlight client settings. If the TV is not exactly 60 Hz (e.g. 59.95), enter its real rate to avoid periodic frame drops.')

    $focus = [Windows.Forms.CheckBox]@{ Text = T '遊戲啟動時自動切換焦點（讓手把有反應）' 'Bring games to the front at launch (controller input)'; AutoSize = $true; Checked = $(if ($cfg) { $cfg.focus } else { $true }) }
    Add-Row (T '焦點' 'Focus') $focus ''

    $primary = [Windows.Forms.CheckBox]@{ Text = T '串流時電視當主螢幕' 'Make the TV the main screen while streaming'; AutoSize = $true; Checked = $(if ($cfg) { $cfg.primary -eq $true } else { $false }) }
    Add-Row (T '主螢幕' 'Main screen') $primary (T '遊戲會讀到電視的解析度並直接開在電視上。串流期間工作列和新視窗也會出現在電視；斷線後改回原本的主螢幕。' 'Games see the TV resolution and open on the TV. While streaming, the taskbar and new windows also appear there; the original main screen comes back when you disconnect.')

    $codecs = @('auto', 'h264', 'hevc', 'av1')
    $codecBox = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 430 }
    $codecBox.Items.AddRange(@(
        (T '自動：提供顯示卡能編碼的全部格式，由 Moonlight 挑（建議）' 'Automatic: offer every codec the GPU can encode; Moonlight picks (recommended)'),
        (T '只用 H.264（相容性最好）' 'H.264 only (most compatible)'),
        (T 'HEVC（不提供 AV1）' 'HEVC (AV1 not offered)'),
        (T 'AV1（不提供 HEVC）' 'AV1 (HEVC not offered)')))
    $codecBox.SelectedIndex = [Math]::Max(0, [array]::IndexOf($codecs, $(if ($cfg -and $cfg.codec) { $cfg.codec } else { 'auto' })))
    Add-Row (T '影像編碼' 'Video codec') $codecBox (T 'Moonlight 會從 Sunshine 提供的格式中挑選，也可以在 Moonlight 設定裡指定。用戶端選了它無法硬體解碼的格式（畫面卡頓、解碼時間很長）時，在這裡限制格式。樹莓派 5 只能硬體解碼 HEVC。' 'Moonlight picks among the codecs Sunshine offers; you can also choose one in Moonlight''s settings. If a client picks a codec it cannot decode in hardware (stutter, long decode times), limit the codecs here. A Raspberry Pi 5 decodes only HEVC in hardware.')

    $sinkBox = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 430 }
    foreach ($o in $outputs) { [void]$sinkBox.Items.Add("$($o.Name) — $($o.Label)$(if ($o.Suggested) { T '（建議）' ' (suggested)' })") }
    [void]$sinkBox.Items.Add((T '不指定（由 Sunshine 決定）' "Don't set (Sunshine decides)"))
    $sel = if ($cfg -and $cfg.sink) { [array]::IndexOf(@($outputs.Id), $cfg.sink) } elseif ($cfg) { $outputs.Count } else { 0 }
    $sinkBox.SelectedIndex = if ($sel -ge 0) { $sel } else { $outputs.Count }
    Add-Row (T '電視音訊' 'TV audio') $sinkBox (T '串流時 Sunshine 會把 PC 的聲音全部轉到這個虛擬喇叭送到電視，電腦喇叭靜音；斷線後切回原本的喇叭。通常選 Steam Streaming Speakers。' 'While streaming, Sunshine moves all PC audio to this virtual speaker and sends it to the TV, muting the PC; it switches back after you disconnect. Usually Steam Streaming Speakers.')

    $ex = [Windows.Forms.TextBox]@{ Multiline = $true; Width = 430; Height = 70; ScrollBars = 'Vertical'
        Text = (@(if ($cfg -and $null -ne $cfg.excludes) { $cfg.excludes } else { $script:DefaultExcludes }) -join "`r`n") }
    Add-Row (T '不當成遊戲' 'Not games') $ex (T '一行一個：Steam 遊戲庫裡的資料夾名稱，或完整路徑。這些程式不會被搬到電視。' 'One per line: a folder name in a Steam library, or a full path. These programs are never moved to the TV.')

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
            $sink = if ($sinkBox.SelectedIndex -ge 0 -and $sinkBox.SelectedIndex -lt $outputs.Count) { $outputs[$sinkBox.SelectedIndex].Id } else { '' }
            $new = New-BridgeProfile -Device $devices[$displayBox.SelectedIndex] -Log $log -Steam (Get-SteamPath) `
                -Width ([int]$w.Value) -Height ([int]$h.Value) -Hz ([decimal]$hz.Value) -Sink $sink -Focus $focus.Checked `
                -Excludes @($ex.Lines | ForEach-Object { $_.Trim() } | Where-Object { $_ }) -ExtraRoots @(if ($cfg) { $cfg.extraRoots }) `
                -DisplaySafety $(if ($cfg -and $null -ne $cfg.displaySafety) { $cfg.displaySafety } else { $true }) -Primary $primary.Checked -Codec $codecs[$codecBox.SelectedIndex]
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
        $applyError = $null
        try {
            Save-BridgeProfile $new
            if ((Get-ApplyState ([pscustomobject]$new)) -ne 'applied') {
                if ((Show-Message (T '設定已儲存。現在要寫入 Sunshine 嗎？會先備份原本設定、重新啟動 Sunshine（會中斷串流），並要求管理員權限。' 'Settings saved. Write them to Sunshine now? The original settings are backed up first, Sunshine restarts (ending any stream) and administrator approval is required.') 'Question' 'YesNo') -eq 'Yes') {
                    $r = Invoke-BridgeCli @('apply'); if (!$r.Ok) { $applyError = $r.Err }
                }
            }
        } finally {
            # Always bring a previously running watcher back, even if saving or applying failed.
            if ($wasRunning -or (Show-Message (T '要現在啟動 Couchlight，並開啟開機自動啟動嗎？' 'Start Couchlight now and turn on start with Windows?') 'Question' 'YesNo') -eq 'Yes') {
                if (!(Test-Path $script:LinkFile)) { New-BridgeShortcut $script:LinkFile 'run' }
                if (!(Start-BridgeBackground)) { throw ((T '監控沒有啟動，請看紀錄檔：' 'The watcher did not start. See the log: ') + $script:eventsFile) }
            }
        }
        if ($applyError) { throw $applyError }
    }
}

# ---------------------------------------------------------------- Sunshine account and pairing
function New-Dialog([string]$Title) {
    $d = [Windows.Forms.Form]@{ Text = $Title; Font = $script:Ui.Font; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'; FormBorderStyle = 'FixedDialog'
        MaximizeBox = $false; MinimizeBox = $false; ShowInTaskbar = $false; StartPosition = 'CenterParent'; Padding = [Windows.Forms.Padding]::new(14) }
    $d.Tag = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 1; Dock = 'Fill' }
    $d.Controls.Add($d.Tag); $d
}
function New-Flow { [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0, 2, 0, 6) } }

function Reset-SunshinePassword {
    if ((Show-Message (T '會產生新的隨機密碼（帳號 couchlight）並交給 Couchlight 保存，同時重新啟動 Sunshine（會中斷串流）。舊密碼會失效，已配對的裝置不受影響。需要管理員權限。繼續？' 'Creates a new random password (user couchlight) kept by Couchlight and restarts Sunshine (ends any stream). The old password stops working; paired devices are kept. Needs administrator approval. Continue?') 'Question' 'OKCancel') -ne 'OK') { return $false }
    $script:ResetOk = $false
    Invoke-WithWait { $r = Invoke-BridgeCli @('sunshine-password-reset'); if (!$r.Ok) { throw $r.Err }; $script:ResetOk = $true }
    $script:ResetOk
}

# Dialog controls live in $script:Dlg: the dialogs are modal, and event handlers run in script scope.
function Show-CredentialDialog {
    $d = New-Dialog (T 'Sunshine 管理帳號' 'Sunshine admin account'); $t = $d.Tag
    $script:Dlg = @{ Form = $d; Cred = $(try { Read-SunshineCredential } catch { $null }); Mask = '•' * 12 }
    $info = New-Label (T '開啟 Sunshine 管理頁需要這組帳號密碼。Couchlight 會自動帶入；需要時也可以自己用瀏覽器登入 https://localhost:47990。' 'Sunshine''s admin page needs this account. Couchlight fills it in for you; you can also sign in yourself at https://localhost:47990.')
    $info.MaximumSize = [Drawing.Size]::new(460, 0); $t.Controls.Add($info)
    if ($script:Dlg.Cred) {
        $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2 }
        $grid.Controls.Add((New-Label (T '帳號' 'Username'))); $grid.Controls.Add((New-Label $script:Dlg.Cred.user $script:Ui.Bold))
        $grid.Controls.Add((New-Label (T '密碼' 'Password')))
        $script:Dlg.Pw = New-Label $script:Dlg.Mask $script:Ui.Mono; $grid.Controls.Add($script:Dlg.Pw); $t.Controls.Add($grid)
        $row = New-Flow
        $script:Dlg.Hide = {
            $script:Dlg.Timer.Stop(); $script:Dlg.Pw.Text = $script:Dlg.Mask; $script:Dlg.Show.Text = T '顯示密碼' 'Show password'
        }
        $script:Dlg.Show = New-Button (T '顯示密碼' 'Show password') {
            if ($script:Dlg.Pw.Text -ne $script:Dlg.Mask) { & $script:Dlg.Hide; return }
            $script:Dlg.Pw.Text = $script:Dlg.Cred.password; $script:Dlg.Show.Text = T '隱藏密碼' 'Hide password'; $script:Dlg.Timer.Start()
        } $row
        New-Button (T '複製帳號' 'Copy username') { [Windows.Forms.Clipboard]::SetText($script:Dlg.Cred.user) } $row | Out-Null
        New-Button (T '複製密碼' 'Copy password') { [Windows.Forms.Clipboard]::SetText($script:Dlg.Cred.password) } $row | Out-Null
        $t.Controls.Add($row)
        # Hide the password again after 30 seconds.
        $script:Dlg.Timer = [Windows.Forms.Timer]@{ Interval = 30000 }
        $script:Dlg.Timer.Add_Tick({ & $script:Dlg.Hide })
        $d.Add_FormClosed({ $script:Dlg.Timer.Dispose() })
    } else {
        $warn = New-Label (T '密碼還沒交給 Couchlight 管理。可以重設成自動產生的密碼，或輸入你目前的 Sunshine 帳號密碼。' 'Couchlight does not manage the password yet. Reset it to a generated one, or enter your current Sunshine username and password.')
        $warn.ForeColor = $script:Ui.Amber; $warn.MaximumSize = [Drawing.Size]::new(460, 0); $t.Controls.Add($warn)
        $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2 }
        $script:Dlg.User = [Windows.Forms.TextBox]@{ Width = 220 }; $script:Dlg.Pass = [Windows.Forms.TextBox]@{ Width = 220; UseSystemPasswordChar = $true }
        $grid.Controls.Add((New-Label (T '目前帳號' 'Current username'))); $grid.Controls.Add($script:Dlg.User)
        $grid.Controls.Add((New-Label (T '目前密碼' 'Current password'))); $grid.Controls.Add($script:Dlg.Pass); $t.Controls.Add($grid)
        $row = New-Flow
        New-Button (T '用目前的密碼' 'Use current password') {
            $given = [pscustomobject]@{ user = $script:Dlg.User.Text; password = $script:Dlg.Pass.Text }
            if (!$given.user -or !$given.password) { return }
            Invoke-WithWait {
                if (!(Test-Path $script:pinFile)) { $r = Invoke-BridgeCli @('sunshine-trust'); if (!$r.Ok) { throw $r.Err } }
                Invoke-SunshineApi GET '/api/clients/list' $null $given | Out-Null
                Save-SunshineCredential $given.user $given.password
                Show-Message (T '已保存。之後開啟管理頁會自動帶入。' 'Saved. Couchlight now fills it in for you.') | Out-Null
            }
            if (Test-Path $script:credFile) { $script:Dlg.Form.Close() }
        } $row | Out-Null
        $t.Controls.Add($row)
    }
    $bottom = New-Flow
    New-Button (T '重設為新的隨機密碼' 'Reset to a new random password') { if (Reset-SunshinePassword) { $script:Dlg.Form.Close() } } $bottom | Out-Null
    $d.CancelButton = New-Button (T '關閉' 'Close') { $script:Dlg.Form.Close() } $bottom
    $t.Controls.Add($bottom)
    [void]$d.ShowDialog($script:Form)
}

function Update-PairLists {
    $g = $script:Dlg
    $g.Pending.Items.Clear(); $g.List.Items.Clear()
    try {
        foreach ($p in Get-PendingPairings) { [void]$g.Pending.Items.Add([pscustomobject]@{ Id = $p.id; Label = "$($p.name)  ($($p.address))" }) }
        foreach ($cl in Get-PairedClients) { [void]$g.List.Items.Add([pscustomobject]@{ Uuid = $cl.uuid; Label = $cl.name }) }
        $g.Status.Text = if ($g.Pending.Items.Count) { '' } else { T '還沒有裝置在等待。先在 Moonlight 選這台電腦，再按「重新整理」。' 'No device is waiting. Pick this PC in Moonlight, then click Refresh.' }
    } catch { $g.Status.Text = $_.Exception.Message }
    if ($g.Pending.Items.Count) {
        $want = @($g.Pending.Items | ForEach-Object { $_.Id }).IndexOf($g.Want)
        $g.Pending.SelectedIndex = [Math]::Max(0, $want)
    }
    $g.Pair.Enabled = [bool]$g.Pending.Items.Count
}

# Standalone PIN window started by the watcher. Only one pairing window at a time, also across processes.
function Show-PairPrompt([string]$PairingId) {
    [void][Windows.Forms.Application]::SetHighDpiMode([Windows.Forms.HighDpiMode]::PerMonitorV2)
    [Windows.Forms.Application]::EnableVisualStyles()
    Show-PairDialog -PairingId $PairingId -Standalone
}

function Show-PairDialog([string]$PairingId, [switch]$Standalone) {
    $mutex = [Threading.Mutex]::new($false, 'Local\CouchlightPair')
    if (!$mutex.WaitOne(0)) { $mutex.Dispose(); if (!$Standalone) { Show-Message (T '配對視窗已經開著。' 'The pairing window is already open.') | Out-Null }; return }
    try { Show-PairDialogCore $PairingId $Standalone } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}

function Show-PairDialogCore([string]$PairingId, [bool]$Standalone) {
    if (!(Read-SunshineCredential)) { Show-Message (T '請先按「帳號密碼…」讓 Couchlight 管理 Sunshine 密碼。' 'First click "Password…" so Couchlight manages the Sunshine password.') 'Warning' | Out-Null; return }
    $d = New-Dialog (T '配對裝置' 'Pair a device'); $t = $d.Tag
    $g = $script:Dlg = @{ Form = $d; Want = $PairingId }
    if ($Standalone) { $d.TopMost = $true; $d.StartPosition = 'CenterScreen'; $d.ShowInTaskbar = $true; if (Test-Path $script:IconFile) { $d.Icon = [Drawing.Icon]::new($script:IconFile) } }
    $steps = New-Label (T "1. 在電視的 Moonlight 選這台電腦，畫面會出現 4 位數 PIN。`r`n2. 在下面選那個裝置、輸入 PIN，按「配對」。" "1. In Moonlight on the TV, pick this PC. It shows a 4-digit PIN.`r`n2. Pick that device below, type the PIN and click Pair.")
    $steps.MaximumSize = [Drawing.Size]::new(480, 0); $t.Controls.Add($steps)
    $g.Pending = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 460; DisplayMember = 'Label' }
    $t.Controls.Add((New-Label (T '等待配對的裝置' 'Waiting to pair'))); $t.Controls.Add($g.Pending)
    $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2 }
    $g.Pin = [Windows.Forms.TextBox]@{ Width = 80; MaxLength = 4 }
    $g.Name = [Windows.Forms.TextBox]@{ Width = 220; Text = (T '客廳電視' 'Living room TV') }
    $grid.Controls.Add((New-Label 'PIN')); $grid.Controls.Add($g.Pin)
    $grid.Controls.Add((New-Label (T '裝置名稱' 'Device name'))); $grid.Controls.Add($g.Name); $t.Controls.Add($grid)
    $g.Status = New-Label ''; $g.Status.ForeColor = $script:Ui.Amber; $g.Status.MaximumSize = [Drawing.Size]::new(480, 0); $t.Controls.Add($g.Status)
    $row = New-Flow
    $g.Pair = New-Button (T '配對' 'Pair') {
        $g = $script:Dlg; $sel = $g.Pending.SelectedItem; if (!$sel) { return }
        $pin = $g.Pin.Text.Trim(); $name = $g.Name.Text.Trim()
        try {
            Test-PairingInput $sel.Id $pin $name
            $g.Form.UseWaitCursor = $true
            try { $ok = Submit-PairingPin $sel.Id $pin $name } finally { $g.Form.UseWaitCursor = $false }
            if ($ok) { Show-Message ((T '配對成功：' 'Paired: ') + $name) | Out-Null; $g.Form.Close() }
            else { Show-Message (T '配對失敗：PIN 不對或等太久。請在 Moonlight 重新選這台電腦再試一次。' 'Pairing failed: wrong PIN or it timed out. Pick this PC in Moonlight again and retry.') 'Warning' | Out-Null; Update-PairLists }
        } catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
    } $row
    New-Button (T '重新整理' 'Refresh') { Update-PairLists } $row | Out-Null
    $d.CancelButton = New-Button (T '關閉' 'Close') { $script:Dlg.Form.Close() } $row
    $d.AcceptButton = $g.Pair
    $t.Controls.Add($row)

    $t.Controls.Add((New-Label (T '已配對的裝置' 'Paired devices') $script:Ui.Bold))
    $g.List = [Windows.Forms.ListBox]@{ Width = 460; Height = 90; DisplayMember = 'Label' }
    $t.Controls.Add($g.List)
    $row2 = New-Flow
    New-Button (T '取消配對所選裝置' 'Unpair selected') {
        $sel = $script:Dlg.List.SelectedItem; if (!$sel) { return }
        if ((Show-Message ((T '取消配對「' 'Unpair "') + $sel.Label + (T '」？之後那台裝置要重新配對才能串流。' '"? That device must pair again before it can stream.')) 'Question' 'OKCancel') -ne 'OK') { return }
        try { [void](Remove-PairedClient $sel.Uuid) } catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
        Update-PairLists
    } $row2 | Out-Null
    $t.Controls.Add($row2)
    $d.Add_Shown({ Update-PairLists; $script:Dlg.Pin.Focus(); $script:Dlg.Form.Activate(); [Media.SystemSounds]::Asterisk.Play() })
    [void]$d.ShowDialog($(if ($Standalone) { $null } else { $script:Form }))
}

# Fallback when the built-in window cannot be used: the default browser, with the password on the clipboard.
function Open-SunshineAdminInBrowser([string]$Why) {
    $cred = try { Read-SunshineCredential } catch { $null }
    $text = if ($Why) { (T '內建視窗無法使用：' 'The built-in window is unavailable: ') + $Why + "`r`n`r`n" } else { '' }
    if ($cred) {
        [Windows.Forms.Clipboard]::SetText($cred.password)
        $text += (T "改用瀏覽器開啟，密碼已複製到剪貼簿。瀏覽器若出現憑證警告，那是 Sunshine 的自簽憑證，可以繼續。`r`n帳號：" "Opening your browser instead; the password is on the clipboard. If the browser warns about the certificate, it is Sunshine's self-signed one; continue.`r`nUsername: ") + $cred.user
    }
    if ($text) { Show-Message $text | Out-Null }
    Start-Process $script:SunshineUrl
}

# Sunshine's admin page in Couchlight's own window, signed in automatically.
function Open-SunshineAdmin([switch]$Standalone) {
    if (!(Test-Path $script:credFile)) {
        Show-Message (T '請先按「帳號密碼…」讓 Couchlight 管理 Sunshine 密碼，之後開啟管理頁就會自動登入。' 'First click "Password…" so Couchlight manages the Sunshine password; the admin page then signs in by itself.') 'Warning' | Out-Null
        return
    }
    if ($script:AdminWindow -and !$script:AdminWindow.IsDisposed) { $script:AdminWindow.Activate(); return }
    if (!(Test-WebViewSdk)) {
        $ask = T "內建管理頁視窗需要 Microsoft 的 WebView2 SDK（約 10 MB），第一次使用時從 nuget.org 下載：`r`n`r`n  Microsoft.Web.WebView2 $($script:WebViewSdk.Version)`r`n  授權：Microsoft 的 BSD 式授權（下載後存於 $($script:sdkDir)\LICENSE.txt）`r`n`r`n下載後會核對雜湊值與 Microsoft 的數位簽章。要下載嗎？選「否」改用瀏覽器開啟。" "The built-in admin window needs Microsoft's WebView2 SDK (about 10 MB), downloaded once from nuget.org:`r`n`r`n  Microsoft.Web.WebView2 $($script:WebViewSdk.Version)`r`n  License: Microsoft's BSD-style license (saved as $($script:sdkDir)\LICENSE.txt)`r`n`r`nThe download is checked against its published hash and Microsoft's signature. Download now? Choose No to use your browser instead."
        if ((Show-Message $ask 'Question' 'YesNo') -ne 'Yes') { Open-SunshineAdminInBrowser; return }
        try {
            if ($script:Form) { $script:Form.UseWaitCursor = $true }
            Install-WebViewSdk
        } catch { Open-SunshineAdminInBrowser $_.Exception.Message; return }
        finally { if ($script:Form) { $script:Form.UseWaitCursor = $false } }
    }
    try { $w = New-SunshineAdminWindow (T 'Sunshine 管理頁 — Couchlight' 'Sunshine admin — Couchlight') }
    catch { Open-SunshineAdminInBrowser $_.Exception.Message; return }
    $script:AdminWindow = $w
    $w.Add_FormClosed({ if ($script:AdminWindow.LastError -match 'Initialization|WebView2|runtime') { Open-SunshineAdminInBrowser $script:AdminWindow.LastError } })
    if ($Standalone) {
        [void][Windows.Forms.Application]::SetHighDpiMode([Windows.Forms.HighDpiMode]::PerMonitorV2)
        [Windows.Forms.Application]::EnableVisualStyles()
        [Windows.Forms.Application]::Run($w)
    } else { $w.Show() }
}

# ---------------------------------------------------------------- main window
function Update-BridgeStatus {
    $s = $script:Rows; $c = $script:Ui
    function Set-Row($Key, $Text, $Color) { $s[$Key].Text = $Text; $s[$Key].ForeColor = $Color }
    try {
        $cfg = try { Read-Profile } catch { $script:ProfileError = $_.Exception.Message; $null }
        $running = Test-Running
        $script:BtnToggle.Enabled = [bool]$cfg -or $running
        $script:BtnToggle.Text = if ($running) { T '停止' 'Stop' } else { T '啟動' 'Start' }
        $script:BtnSetup.Font = [Drawing.Font]::new($script:BtnToggle.Font, $(if ($cfg) { [Drawing.FontStyle]::Regular } else { [Drawing.FontStyle]::Bold }))

        if (!$cfg) {
            $script:Hint.Text = if ($script:ProfileError -and (Test-Path $script:profileFile)) { (T '設定檔有問題，請按「設定」重新設定：' 'The profile is invalid. Click Setup to recreate it: ') + $script:ProfileError } else { T '尚未設定。按「設定…」開始，大約一分鐘。' 'Not set up yet. Click "Setup…" to begin; it takes about a minute.' }
            $script:Hint.ForeColor = $c.Amber
        } else { $script:Hint.Text = '' }
        $script:Hint.Visible = [bool]$script:Hint.Text

        if ($running) { Set-Row 'watch' (T '執行中' 'Running') $c.Green } else { Set-Row 'watch' (T '已停止' 'Stopped') $(if ($cfg) { $c.Red } else { $c.Gray }) }

        $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
        $proc = [bool](Get-Process sunshine -ErrorAction SilentlyContinue)
        if ($proc) { Set-Row 'sun' (T '執行中' 'Running') $c.Green }
        elseif ($svc -and $svc.Status -eq 'Stopped') { Set-Row 'sun' (T '已停止' 'Stopped') $(if ($svc.StartType -eq 'Automatic') { $c.Red } else { $c.Gray }) }
        elseif ($svc) { Set-Row 'sun' "$($svc.Status)" $c.Amber }
        else { Set-Row 'sun' (T '找不到' 'Not found') $c.Red }
        $script:BtnSun.Enabled = [bool]$svc; $script:BtnSunAuto.Enabled = [bool]$svc
        $script:BtnSun.Text = if ($proc -or ($svc -and $svc.Status -ne 'Stopped')) { T '停止' 'Stop' } else { T '啟動' 'Start' }
        $sunAuto = $svc -and $svc.StartType -eq 'Automatic'
        if ($svc) { Set-Row 'sunauto' $(if ($sunAuto) { T '開啟' 'On' } else { T '關閉（串流前請在 Sunshine 區按「啟動」）' 'Off (click Start in the Sunshine section before streaming)' }) $(if ($sunAuto) { $c.Green } else { $c.Gray }) } else { Set-Row 'sunauto' '—' $c.Gray }
        $script:BtnSunAuto.Text = if ($sunAuto) { T '關閉開機自動啟動' 'Turn off start with Windows' } else { T '開啟開機自動啟動' 'Turn on start with Windows' }

        $script:BtnApply.Visible = $false
        if ($cfg) {
            switch (Get-ApplyState $cfg) {
                'applied' { Set-Row 'conf' (T '已套用' 'Applied') $c.Green }
                'pending' { Set-Row 'conf' (T '尚未套用' 'Not applied') $c.Amber; $script:BtnApply.Visible = $true }
                default   { Set-Row 'conf' (T '找不到 sunshine.conf' 'sunshine.conf not found') $c.Red }
            }
        } else { Set-Row 'conf' '—' $c.Gray }

        $cred = try { Read-SunshineCredential } catch { $null }
        if ($cred) { Set-Row 'cred' "$($cred.user) / ••••••••" $c.Gray }
        else { Set-Row 'cred' (T '密碼還沒交給 Couchlight 管理，按「帳號密碼…」' 'Password not managed by Couchlight yet. Click "Password…"') $c.Amber }
        $script:BtnPair.Enabled = $script:BtnAdmin.Enabled = [bool]$proc
        # The paired list comes from Sunshine's API; refresh it every 30 seconds, not every tick.
        if (!$proc) { Set-Row 'clients' '—' $c.Gray; $script:ClientsAt = $null }
        elseif (!$cred) { Set-Row 'clients' '—' $c.Gray }
        elseif (!$script:ClientsAt -or ((Get-Date) - $script:ClientsAt).TotalSeconds -ge 30) {
            $script:ClientsAt = Get-Date
            try {
                $names = @(Get-PairedClients | ForEach-Object { $_.name })
                if ($names) { Set-Row 'clients' ($names -join '、') $c.Gray } else { Set-Row 'clients' (T '還沒有，按「配對裝置…」' 'None yet. Click "Pair a device…"') $c.Amber }
            } catch { Set-Row 'clients' $_.Exception.Message $c.Red }
        }

        $vdd = Test-VirtualActive $cfg
        Set-Row 'vdd' $(if (!$cfg) { '—' } elseif ($vdd) { T '啟用' 'Active' } else { T '未啟用' 'Inactive' }) $(if ($vdd) { $c.Green } else { $c.Gray })

        $streaming = Test-Path $script:sessionFlag
        if ($streaming -and $running) { Set-Row 'stream' (T '串流中' 'Streaming') $c.Green }
        elseif ($streaming) { Set-Row 'stream' (T '上次串流未正常結束' 'Last stream did not end cleanly') $c.Amber }
        else { Set-Row 'stream' (T '未串流（本機模式）' 'Not streaming (local)') $c.Gray }

        if (!$cfg) { Set-Row 'audio' '—' $c.Gray }
        elseif ($cfg.sink) {
            $name = (Get-Outputs | Where-Object Id -eq $cfg.sink | Select-Object -First 1).Name
            if ($name) { Set-Row 'audio' ((T '串流時全部轉到 ' 'All audio to ') + $name) $c.Gray }
            else { Set-Row 'audio' (T '選的虛擬喇叭不見了，請重新設定' 'The selected virtual speaker is missing. Run Setup.') $c.Amber }
        } else { Set-Row 'audio' (T '由 Sunshine 決定' 'Sunshine decides') $c.Gray }

        $auto = Test-Path $script:LinkFile
        Set-Row 'auto' $(if ($auto) { T '開啟' 'On' } else { T '關閉' 'Off' }) $(if ($auto) { $c.Green } else { $c.Gray })
        $script:BtnAuto.Text = if ($auto) { T '關閉開機自動啟動' 'Turn off start with Windows' } else { T '開啟開機自動啟動' 'Turn on start with Windows' }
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
        Text = 'Couchlight'; Font = $c.Font; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
        FormBorderStyle = 'FixedSingle'; MaximizeBox = $false; StartPosition = 'CenterScreen'; Padding = [Windows.Forms.Padding]::new(14)
    }
    if (Test-Path $script:IconFile) { $form.Icon = [Drawing.Icon]::new($script:IconFile) }
    $script:Form = $form
    $root = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 1; Dock = 'Fill' }
    $form.Controls.Add($root)

    $head = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0, 0, 0, 6) }
    $head.Controls.Add((New-Label 'Couchlight' $c.Title))
    $ver = New-Label "v$BridgeVersion"; $ver.ForeColor = $c.Gray; $ver.Margin = [Windows.Forms.Padding]::new(0, 10, 0, 0)
    $head.Controls.Add($ver); $root.Controls.Add($head)

    $script:Hint = New-Label ''; $script:Hint.MaximumSize = [Drawing.Size]::new(600, 0); $root.Controls.Add($script:Hint)

    # Two sections so Couchlight's own controls are never mixed up with Sunshine's.
    $script:Rows = [ordered]@{}
    function New-Section([string]$Title, [string]$Subtitle, $RowDefs) {
        $box = [Windows.Forms.GroupBox]@{ Text = $Title; Font = $c.Bold; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'; Padding = [Windows.Forms.Padding]::new(10, 6, 10, 4); Margin = [Windows.Forms.Padding]::new(0, 0, 0, 10); MinimumSize = [Drawing.Size]::new(620, 0) }
        $stack = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 1; Dock = 'Fill'; Font = $c.Font }
        $sub = New-Label $Subtitle; $sub.ForeColor = $c.Gray; $sub.MaximumSize = [Drawing.Size]::new(590, 0); $stack.Controls.Add($sub)
        $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2; Margin = [Windows.Forms.Padding]::new(0, 0, 0, 6) }
        foreach ($row in $RowDefs) {
            $grid.Controls.Add((New-Label $row[1]))
            $v = New-Label '…' $c.Bold; $v.MaximumSize = [Drawing.Size]::new(420, 0)
            $grid.Controls.Add($v); $script:Rows[$row[0]] = $v
        }
        $stack.Controls.Add($grid)
        $buttons = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; MaximumSize = [Drawing.Size]::new(600, 0) }
        $stack.Controls.Add($buttons)
        $box.Controls.Add($stack); $root.Controls.Add($box)
        $buttons
    }

    $cl = New-Section 'Couchlight' (T '把遊戲搬到電視、讓手把有反應、斷線後還原螢幕。' 'Moves games to the TV, brings them to the front, restores your screens afterwards.') @(
        @('watch', (T '狀態' 'Status')), @('auto', (T '開機自動啟動' 'Start with Windows')),
        @('stream', (T '串流' 'Streaming')), @('vdd', (T '虛擬螢幕' 'Virtual display')), @('health', (T '問題' 'Problems')))
    $script:BtnToggle = New-Button '…' {
        Invoke-WithWait {
            if (Test-Running) {
                $msg = if (Test-Path $script:sessionFlag) { T '正在串流。停止 Couchlight 不會中斷串流，但之後開的遊戲不會再自動移到電視。確定停止？' 'A stream is active. Stopping Couchlight keeps the stream running, but games launched afterwards are no longer moved to the TV. Stop?' } else { T '停止 Couchlight？' 'Stop Couchlight?' }
                if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
                Stop-Bridge
            } elseif (!(Start-BridgeBackground)) { throw ((T '監控沒有啟動，請看紀錄檔：' 'The watcher did not start. See the log: ') + $script:eventsFile) }
        }
    } $cl
    $script:BtnAuto = New-Button '…' {
        Invoke-WithWait {
            if (Test-Path $script:LinkFile) {
                if (!(Test-OwnShortcut $script:LinkFile)) { throw (T '開機捷徑指向其他位置的 Couchlight，未變更。' 'The sign-in shortcut points to another copy of Couchlight; left unchanged.') }
                Remove-Item -LiteralPath $script:LinkFile
            } else { New-BridgeShortcut $script:LinkFile 'run' }
        }
    } $cl
    $script:BtnSetup = New-Button (T '設定…' 'Setup…') { Show-SetupDialog; Update-BridgeStatus } $cl
    New-Button (T '救援還原' 'Recover') {
        if ((Show-Message (T '會停止 Couchlight，並在虛擬螢幕仍啟用時還原本機螢幕排列。請先從 Moonlight 斷線。繼續？' 'Stops Couchlight and, if the virtual display is still active, restores the local display layout. Disconnect Moonlight first. Continue?') 'Warning' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait {
            $r = Invoke-BridgeCli @('restore')
            if ($r.Ok) { Show-Message (T '已還原。Couchlight 已停止，在 Couchlight 區按「啟動」可重新開始。' 'Restored. Couchlight is stopped; click Start in the Couchlight section to resume.') | Out-Null } else { throw $r.Err }
        }
    } $cl | Out-Null

    $sn = New-Section 'Sunshine' (T '串流伺服器，Moonlight 連的就是它。啟動、停止、套用設定和重設密碼需要管理員權限。' 'The streaming server Moonlight connects to. Start, stop, apply and password reset need administrator approval.') @(
        @('sun', (T '狀態' 'Status')), @('sunauto', (T '開機自動啟動' 'Start with Windows')),
        @('conf', (T 'Couchlight 設定' 'Couchlight settings')), @('audio', (T '電視音訊' 'TV audio')),
        @('cred', (T '管理帳號' 'Admin account')), @('clients', (T '已配對裝置' 'Paired devices')))
    $script:BtnSun = New-Button '…' {
        $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
        $stop = [bool](Get-Process sunshine -ErrorAction SilentlyContinue) -or ($svc -and $svc.Status -ne 'Stopped')
        $msg = if (!$stop) { T '啟動 Sunshine？需要管理員權限。' 'Start Sunshine? Needs administrator approval.' }
               elseif (Test-Path $script:sessionFlag) { T '正在串流，停止 Sunshine 會中斷串流。需要管理員權限。確定停止？' 'A stream is active; stopping Sunshine ends it. Needs administrator approval. Stop?' }
               else { T '停止 Sunshine？之後 Moonlight 連不上，直到再次啟動。需要管理員權限。' 'Stop Sunshine? Moonlight cannot connect until it is started again. Needs administrator approval.' }
        if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @($(if ($stop) { 'sunshine-stop' } else { 'sunshine-start' })); if (!$r.Ok) { throw $r.Err } }
    } $sn
    $script:BtnSunAuto = New-Button '…' {
        $auto = (Get-Service SunshineService -ErrorAction SilentlyContinue).StartType -eq 'Automatic'
        $msg = if ($auto) { T '關閉 Sunshine 的開機自動啟動？之後要串流前，請先在 Sunshine 區按「啟動」，否則 Moonlight 連不上。需要管理員權限。' 'Turn off start with Windows for Sunshine? Before streaming, click Start in the Sunshine section, or Moonlight cannot connect. Needs administrator approval.' }
               else { T '開啟 Sunshine 的開機自動啟動？需要管理員權限。' 'Turn on start with Windows for Sunshine? Needs administrator approval.' }
        if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @($(if ($auto) { 'sunshine-autostart-off' } else { 'sunshine-autostart-on' })); if (!$r.Ok) { throw $r.Err } }
    } $sn
    $script:BtnApply = New-Button (T '套用 Couchlight 設定' 'Apply Couchlight settings') {
        if ((Show-Message (T '會備份並修改 Sunshine 設定、重新啟動 Sunshine（會中斷串流），需要管理員權限。繼續？' 'Backs up and updates Sunshine''s settings, then restarts Sunshine (ends any stream). Needs administrator approval. Continue?') 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @('apply'); if (!$r.Ok) { throw $r.Err } }
    } $sn
    $script:BtnPair = New-Button (T '配對裝置…' 'Pair a device…') { Show-PairDialog; $script:ClientsAt = $null; Update-BridgeStatus } $sn
    New-Button (T '帳號密碼…' 'Password…') { Show-CredentialDialog; $script:ClientsAt = $null; Update-BridgeStatus } $sn | Out-Null
    $script:BtnAdmin = New-Button (T '開啟管理頁' 'Open admin page') { Open-SunshineAdmin } $sn

    $foot = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; MaximumSize = [Drawing.Size]::new(620, 0) }
    $root.Controls.Add($foot)
    New-Button (T '建立桌面捷徑' 'Desktop shortcut') {
        Invoke-WithWait {
            $path = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Couchlight.lnk'
            New-BridgeShortcut $path 'ui'
            Show-Message ((T '已建立：' 'Created: ') + $path) | Out-Null
        }
    } $foot | Out-Null
    New-Button (T '紀錄檔' 'Log') { if (Test-Path $script:eventsFile) { Start-Process notepad.exe "`"$($script:eventsFile)`"" } } $foot | Out-Null
    New-Button (T '說明' 'Help') { Start-Process notepad.exe "`"$(Join-Path $script:AppRoot $(T 'README.zh-TW.md' 'README.md'))`"" } $foot | Out-Null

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
    $mutex = [Threading.Mutex]::new($false, 'Local\CouchlightUI')
    if (!$mutex.WaitOne(0)) {
        # Already open (for example from the tray icon): bring that window to the front instead.
        Add-Type -AssemblyName Microsoft.VisualBasic
        try { [Microsoft.VisualBasic.Interaction]::AppActivate('Couchlight') } catch {}
        return
    }
    try {
        [void][Windows.Forms.Application]::SetHighDpiMode([Windows.Forms.HighDpiMode]::PerMonitorV2)
        [Windows.Forms.Application]::EnableVisualStyles()
        $form = New-BridgeWindow
        [void]$form.ShowDialog()
    } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}
