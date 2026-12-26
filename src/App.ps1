# SPDX-License-Identifier: GPL-3.0-or-later
# Control panel and setup wizard. Started with: Couchlight.ps1 ui
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Path "$PSScriptRoot\DesktopTools.cs"

# Text comes from T 'key' (src\I18n.ps1). Fonts follow the language, so they are rebuilt when it changes.
function Initialize-UiTheme {
    Initialize-Language
    $face = Get-UiFontName
    $script:Ui = @{
    Font   = [Drawing.Font]::new($face, 10)
    Bold   = [Drawing.Font]::new($face, 10, [Drawing.FontStyle]::Bold)
    Title  = [Drawing.Font]::new($face, 14, [Drawing.FontStyle]::Bold)
    Mono   = [Drawing.Font]::new('Consolas', 9)
    Green  = [Drawing.Color]::FromArgb(22, 128, 60)
    Red    = [Drawing.Color]::FromArgb(190, 40, 40)
    Gray   = [Drawing.Color]::FromArgb(110, 110, 110)
    Amber  = [Drawing.Color]::FromArgb(176, 110, 0)
    }
}
Initialize-UiTheme

# Globe button: a picture everyone recognises, with "Language" in all five languages as its tooltip.
# Choosing a language saves it for every Couchlight window and rebuilds this one.
function New-LanguageButton([scriptblock]$OnChanged) {
    $b = [Windows.Forms.Button]@{ Text = [string][char]0xE774; Font = [Drawing.Font]::new((Get-GlobeFontName), 13); AutoSize = $true
        FlatStyle = 'Flat'; Padding = [Windows.Forms.Padding]::new(2); Margin = [Windows.Forms.Padding]::new(0, 4, 0, 0); Cursor = [Windows.Forms.Cursors]::Hand
        AccessibleName = Get-LanguageTooltip }
    $b.FlatAppearance.BorderSize = 0
    $tip = [Windows.Forms.ToolTip]::new(); $tip.SetToolTip($b, (Get-LanguageTooltip))
    $menu = [Windows.Forms.ContextMenuStrip]@{ Font = $script:Ui.Font }
    $current = Get-LanguageChoice
    $items = [ordered]@{ 'auto' = (T 'language_auto') }
    foreach ($code in $script:Languages.Keys) { $items[$code] = $script:Languages[$code] }
    foreach ($code in $items.Keys) {
        $item = [Windows.Forms.ToolStripMenuItem]@{ Text = $items[$code]; Tag = $code; Checked = ($code -eq $current) }
        if ($code -ne 'auto') { $item.Font = [Drawing.Font]::new((Resolve-LanguageFont $code), 10) }
        $item.Add_Click({ param($s) if ($s.Tag -ne (Get-LanguageChoice)) { Set-LanguageChoice $s.Tag; & $script:OnLanguageChanged } })
        [void]$menu.Items.Add($item)
        if ($code -eq 'auto') { [void]$menu.Items.Add('-') }
    }
    $script:OnLanguageChanged = $OnChanged
    $b.Add_Click({ param($s) $s.Tag.Show($s, [Drawing.Point]::new(0, $s.Height)) })
    $b.Tag = $menu
    $b
}

function Resolve-LanguageFont([string]$Code) {
    switch ($Code) { 'zh-TW' { 'Microsoft JhengHei UI' } 'zh-CN' { 'Microsoft YaHei UI' } 'ja' { 'Yu Gothic UI' } 'ko' { 'Malgun Gothic' } default { 'Segoe UI' } }
}

function Show-Message([string]$Text, [string]$Kind = 'Information', [string]$Buttons = 'OK') {
    [Windows.Forms.MessageBox]::Show($Text, 'Couchlight', $Buttons, $Kind)
}

# Runs Couchlight.ps1 in a hidden child process and keeps the window responsive.
function Invoke-BridgeCli([string[]]$Arguments) {
    $out = [IO.Path]::GetTempFileName(); $err = [IO.Path]::GetTempFileName(); $msg = [IO.Path]::GetTempFileName()
    try {
        $argList = @('-NoLogo', '-NoProfile', '-NonInteractive', '-ExecutionPolicy', 'Bypass', '-File', "`"$($script:Entry)`"") + $Arguments
        $argList += @('-ProfileDir', "`"$($script:homeDir)`"")
        $env:COUCHLIGHT_ERROR_FILE = $msg
        try { $p = Start-Process (Get-PwshPath) -ArgumentList $argList -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err }
        finally { $env:COUCHLIGHT_ERROR_FILE = $null }
        while (!$p.HasExited) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 100 }
        $p.WaitForExit()
        # [string]: an empty file gives $null, and $null -replace returns an empty array, which has no Trim().
        $e = [string](Get-Content $err -Raw) -replace '\x1b\[[0-9;]*m', ''
        # Couchlight.ps1 writes just the message there, as UTF-8. The error stream has PowerShell's source lines around
        # it and uses the console's code page, so it is only the fallback.
        $text = [string](Get-Content $msg -Raw)
        if (!$text) { $text = $e -replace '(?m)^.*Couchlight\.ps1:\s*', '' }
        [pscustomobject]@{ Ok = $p.ExitCode -eq 0 -and !$e; Out = (Get-Content $out -Raw); Err = $text.Trim() }
    } finally { Remove-Item $out, $err, $msg -ErrorAction SilentlyContinue }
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
    catch { Show-Message ((T 'sunshine_s_display_list_was_not') + "`n`n$($_.Exception.Message)") 'Warning' | Out-Null; return }
    if (!$devices.Count) { Show-Message (T 'sunshine_lists_no_edid_capable_displays') 'Warning' | Out-Null; return }
    $outputs = @(Get-Outputs | Where-Object { !$_.Microphone } | Sort-Object { !$_.Suggested }, Name)

    $dlg = [Windows.Forms.Form]@{
        Text = T 'couchlight_setup'; Font = $script:Ui.Font; AutoSize = $true; AutoSizeMode = 'GrowAndShrink'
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
        $state = if ($d.display_name) { T 'active' } else { T 'inactive' }
        [void]$displayBox.Items.Add("$($d.friendly_name)  [$(Get-DisplayCode $d)]  ($state)")
    }
    $pick = if ($cfg) { $devices | Where-Object device_id -eq $cfg.displayId | Select-Object -First 1 } else { Select-LikelyVirtual $devices }
    $displayBox.SelectedIndex = if ($pick) { [array]::IndexOf($devices, $pick) } else { 0 }
    Add-Row (T 'virtual_display') $displayBox (T 'pick_the_virtual_display_sunshine_should')

    $mode = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0) }
    function New-Number([int]$Min, [int]$Max, [int]$Width, [decimal]$Value, [int]$Decimals = 0) {
        $n = [Windows.Forms.NumericUpDown]::new(); $n.Width = $Width; $n.DecimalPlaces = $Decimals
        $n.Maximum = $Max; $n.Minimum = $Min; $n.Value = [Math]::Min([decimal]$Max, [Math]::Max([decimal]$Min, $Value)); $n
    }
    $w = New-Number 320 16384 80 $(if ($cfg) { $cfg.width } else { 1920 })
    $h = New-Number 200 16384 80 $(if ($cfg) { $cfg.height } else { 1080 })
    $hz = New-Number 1 500 70 $(if ($cfg) { [decimal][double]$cfg.hz } else { 60 }) 2
    $mode.Controls.AddRange(@($w, (New-Label '×'), $h, (New-Label '@'), $hz, (New-Label 'Hz')))
    Add-Row (T 'resolution') $mode (T 'match_your_moonlight_client_settings_if')

    $focus = [Windows.Forms.CheckBox]@{ Text = T 'bring_games_to_the_front_at'; AutoSize = $true; Checked = $(if ($cfg) { $cfg.focus } else { $true }) }
    Add-Row (T 'focus') $focus ''

    $primary = [Windows.Forms.CheckBox]@{ Text = T 'make_the_tv_the_main_screen'; AutoSize = $true; Checked = $(if ($cfg) { $cfg.primary -eq $true } else { $false }) }
    Add-Row (T 'main_screen') $primary (T 'games_see_the_tv_resolution_and')

    $codecs = @('auto', 'h264', 'hevc', 'av1')
    $codecBox = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 430 }
    $codecBox.Items.AddRange(@(
        (T 'automatic_offer_every_codec_the_gpu'),
        (T 'h_264_only_most_compatible'),
        (T 'hevc_av1_not_offered'),
        (T 'av1_hevc_not_offered')))
    $codecBox.SelectedIndex = [Math]::Max(0, [array]::IndexOf($codecs, $(if ($cfg -and $cfg.codec) { $cfg.codec } else { 'auto' })))
    Add-Row (T 'video_codec') $codecBox (T 'moonlight_picks_among_the_codecs_sunshin')

    $sinkBox = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 430 }
    foreach ($o in $outputs) { [void]$sinkBox.Items.Add("$($o.Name) — $($o.Label)$(if ($o.Suggested) { T 'suggested' })") }
    [void]$sinkBox.Items.Add((T 'audio_dont_set'))
    $sel = if ($cfg -and $cfg.sink) { [array]::IndexOf(@($outputs.Id), $cfg.sink) } elseif ($cfg) { $outputs.Count } else { 0 }
    $sinkBox.SelectedIndex = if ($sel -ge 0) { $sel } else { $outputs.Count }
    Add-Row (T 'tv_audio') $sinkBox (T 'while_streaming_sunshine_moves_all_pc')

    $ex = [Windows.Forms.TextBox]@{ Multiline = $true; Width = 430; Height = 70; ScrollBars = 'Vertical'
        Text = (@(if ($cfg -and $null -ne $cfg.excludes) { $cfg.excludes } else { $script:DefaultExcludes }) -join "`r`n") }
    Add-Row (T 'not_games') $ex (T 'one_per_line_a_folder_name')

    $buttons = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; Dock = 'Fill'; Margin = [Windows.Forms.Padding]::new(0, 10, 0, 0) }
    $grid.Controls.Add([Windows.Forms.Label]@{ AutoSize = $true }); $grid.Controls.Add($buttons)
    $save = New-Button (T 'save') {} $buttons
    $cancel = New-Button (T 'cancel') { $dlg.DialogResult = 'Cancel' } $buttons
    if (Test-Path $script:originalConf) {
        New-Button (T 'restore_original_sunshine_settings') {
            if ((Show-Message (T 'restores_sunshine_s_display_and_audio') 'Warning' 'OKCancel') -ne 'OK') { return }
            $r = Invoke-BridgeCli @('unapply')
            if ($r.Ok) { Show-Message (T 'original_sunshine_settings_restored') | Out-Null; $dlg.DialogResult = 'Cancel' } else { Show-Message $r.Err 'Error' | Out-Null }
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
                if ((Show-Message (T 'settings_saved_write_them_to_sunshine') 'Question' 'YesNo') -eq 'Yes') {
                    $r = Invoke-BridgeCli @('apply'); if (!$r.Ok) { $applyError = $r.Err }
                }
            }
        } finally {
            # Always bring a previously running watcher back, even if saving or applying failed.
            if ($wasRunning -or (Show-Message (T 'start_couchlight_now_and_turn_on') 'Question' 'YesNo') -eq 'Yes') {
                if (!(Test-Path $script:LinkFile)) { New-BridgeShortcut $script:LinkFile 'run' }
                if (!(Start-BridgeBackground)) { throw ((T 'the_watcher_did_not_start_see') + $script:eventsFile) }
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
    if ((Show-Message (T 'creates_a_new_random_password_user') 'Question' 'OKCancel') -ne 'OK') { return $false }
    $script:ResetOk = $false
    Invoke-WithWait { $r = Invoke-BridgeCli @('sunshine-password-reset'); if (!$r.Ok) { throw $r.Err }; $script:ResetOk = $true }
    $script:ResetOk
}

# Dialog controls live in $script:Dlg: the dialogs are modal, and event handlers run in script scope.
function Show-CredentialDialog {
    $d = New-Dialog (T 'sunshine_admin_account'); $t = $d.Tag
    $script:Dlg = @{ Form = $d; Cred = $(try { Read-SunshineCredential } catch { $null }); Mask = '•' * 12 }
    $info = New-Label (T 'sunshine_s_admin_page_needs_this')
    $info.MaximumSize = [Drawing.Size]::new(460, 0); $t.Controls.Add($info)
    if ($script:Dlg.Cred) {
        $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2 }
        $grid.Controls.Add((New-Label (T 'username'))); $grid.Controls.Add((New-Label $script:Dlg.Cred.user $script:Ui.Bold))
        $grid.Controls.Add((New-Label (T 'password')))
        $script:Dlg.Pw = New-Label $script:Dlg.Mask $script:Ui.Mono; $grid.Controls.Add($script:Dlg.Pw); $t.Controls.Add($grid)
        $row = New-Flow
        $script:Dlg.Hide = {
            $script:Dlg.Timer.Stop(); $script:Dlg.Pw.Text = $script:Dlg.Mask; $script:Dlg.Show.Text = T 'show_password'
        }
        $script:Dlg.Show = New-Button (T 'show_password') {
            if ($script:Dlg.Pw.Text -ne $script:Dlg.Mask) { & $script:Dlg.Hide; return }
            $script:Dlg.Pw.Text = $script:Dlg.Cred.password; $script:Dlg.Show.Text = T 'hide_password'; $script:Dlg.Timer.Start()
        } $row
        New-Button (T 'copy_username') { [Windows.Forms.Clipboard]::SetText($script:Dlg.Cred.user) } $row | Out-Null
        New-Button (T 'copy_password') { [Windows.Forms.Clipboard]::SetText($script:Dlg.Cred.password) } $row | Out-Null
        $t.Controls.Add($row)
        # Hide the password again after 30 seconds.
        $script:Dlg.Timer = [Windows.Forms.Timer]@{ Interval = 30000 }
        $script:Dlg.Timer.Add_Tick({ & $script:Dlg.Hide })
        $d.Add_FormClosed({ $script:Dlg.Timer.Dispose() })
    } else {
        $warn = New-Label (T 'couchlight_does_not_manage_the_password')
        $warn.ForeColor = $script:Ui.Amber; $warn.MaximumSize = [Drawing.Size]::new(460, 0); $t.Controls.Add($warn)
        $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2 }
        $script:Dlg.User = [Windows.Forms.TextBox]@{ Width = 220 }; $script:Dlg.Pass = [Windows.Forms.TextBox]@{ Width = 220; UseSystemPasswordChar = $true }
        $grid.Controls.Add((New-Label (T 'current_username'))); $grid.Controls.Add($script:Dlg.User)
        $grid.Controls.Add((New-Label (T 'current_password'))); $grid.Controls.Add($script:Dlg.Pass); $t.Controls.Add($grid)
        $row = New-Flow
        New-Button (T 'use_current_password') {
            $given = [pscustomobject]@{ user = $script:Dlg.User.Text; password = $script:Dlg.Pass.Text }
            if (!$given.user -or !$given.password) { return }
            Invoke-WithWait {
                if (!(Test-Path $script:pinFile)) { $r = Invoke-BridgeCli @('sunshine-trust'); if (!$r.Ok) { throw $r.Err } }
                Invoke-SunshineApi GET '/api/clients/list' $null $given | Out-Null
                Save-SunshineCredential $given.user $given.password
                Show-Message (T 'saved_couchlight_now_fills_it_in') | Out-Null
            }
            if (Test-Path $script:credFile) { $script:Dlg.Form.Close() }
        } $row | Out-Null
        $t.Controls.Add($row)
    }
    $bottom = New-Flow
    New-Button (T 'reset_to_a_new_random_password') { if (Reset-SunshinePassword) { $script:Dlg.Form.Close() } } $bottom | Out-Null
    $d.CancelButton = New-Button (T 'close') { $script:Dlg.Form.Close() } $bottom
    $t.Controls.Add($bottom)
    [void]$d.ShowDialog($script:Form)
}

# Waiting requests, refreshed every 2 seconds without disturbing the selection or what the user typed.
function Update-PendingList {
    $g = $script:Dlg
    try { $items = @(Get-PendingPairings | Where-Object { $_.id -match '^[0-9a-fA-F]{32}$' }); $g.Error = '' }
    catch { $g.Error = $_.Exception.Message; $items = $null }
    if ($null -ne $items) {
        # The watcher saw most requests first; its time makes the countdown closer to Sunshine's 5 minutes.
        foreach ($f in Read-PendingPairingFile) {
            if (!$g.Seen.ContainsKey($f.id) -and $f.firstSeenUnix -as [long]) { $g.Seen[$f.id] = [DateTimeOffset]::FromUnixTimeSeconds([long]$f.firstSeenUnix).UtcDateTime }
        }
        foreach ($p in $items) { if (!$g.Seen.ContainsKey($p.id)) { $g.Seen[$p.id] = [DateTime]::UtcNow } }
        $selected = if ($g.Pending.SelectedItem) { $g.Pending.SelectedItem.Id }
        if ($selected -and $selected -notin @($items | ForEach-Object { $_.id })) {
            # The selected request is gone. A PIN typed for it must never go to another device, so from here on the user
            # picks the next one, unless they ended this one themselves (Deny, or a wrong PIN) and nothing else waits.
            $g.Pin.Text = ''; $g.Want = ''
            $byUser = $selected -eq $g.Ended
            $g.Lost = !$byUser -or $items.Count -gt 0
            if (!$byUser) { $g.Note = T 'pair_already_gone' }
        }
        elseif (!$selected -and $g.Want -and $g.Want -notin @($items | ForEach-Object { $_.id })) {
            # The window was opened for a request that is already gone.
            $g.Want = ''; $g.Lost = $true; $g.Note = T 'pair_already_gone'
        }
        $keep = if ($selected) { $selected } else { $g.Want }
        if ((@($items | ForEach-Object { $_.id }) -join ',') -ne (@($g.Pending.Items | ForEach-Object { $_.Id }) -join ',')) {
            $g.Pending.BeginUpdate(); $g.Pending.Items.Clear()
            foreach ($p in $items) {
                [void]$g.Pending.Items.Add([pscustomobject]@{ Id = $p.id; Name = "$($p.name)"; Address = "$($p.address)"
                    Kind = (Get-AddressKind "$($p.address)"); Label = "$($p.name)  ($($p.address))" })
            }
            $g.Pending.EndUpdate()
            $at = @($g.Pending.Items | ForEach-Object { $_.Id }).IndexOf($keep)
            if ($at -ge 0) { $g.Pending.SelectedIndex = $at }
            elseif (!$g.Lost -and $g.Pending.Items.Count) { $g.Pin.Text = ''; $g.Pending.SelectedIndex = 0 }   # a PIN typed before was not for it
        }
    }
    Update-PendingCard
}

# A request was selected, by the user or as the first one waiting.
function Select-PendingRequest {
    $g = $script:Dlg; $sel = $g.Pending.SelectedItem
    if ($sel) {
        $g.Lost = $false; $g.Note = ''
        if (!$g.NameEdited) { $g.Filling = $true; $g.Name.Text = Get-SuggestedClientName $sel.Name (T 'living_room_tv'); $g.Filling = $false }
    }
    Update-PendingCard
}

# Who is asking, from where, and for how long: the name is the client's own claim, the address is what Sunshine saw.
function Update-PendingCard {
    $g = $script:Dlg; $c = $script:Ui; $sel = $g.Pending.SelectedItem
    $g.Pair.Enabled = $g.Deny.Enabled = $g.Card.Visible = [bool]$sel
    if (!$sel) {
        $g.Status.Text = if ($g.Error) { $g.Error }
            elseif ($g.Pending.Items.Count) { "$($g.Note)`n$(T 'pair_choose')".Trim() }
            elseif ($g.Note) { $g.Note } else { T 'no_device_is_waiting_pick_this' }
        return
    }
    $near = $sel.Kind -in 'lan', 'local'
    $left = Get-PairingSecondsLeft $g.Seen[$sel.Id] ([DateTime]::UtcNow)
    $g.Who.Text = if ($sel.Name) { $sel.Name } else { T 'pair_no_name' }
    $g.Where.Text = (T 'pair_from' $sel.Address (T "pair_kind_$($sel.Kind)")) + '    ' + (T 'pair_time_left' (Format-Countdown $left))
    $g.Where.ForeColor = if ($near) { $c.Green } elseif ($sel.Kind -eq 'vpn') { $c.Amber } else { $c.Red }
    $g.Warn.Text = if ($near) { T 'pair_check_tv' } else { (T 'pair_check_tv') + "`n" + (T 'pair_not_lan') }
    $g.Warn.ForeColor = if ($near) { $c.Gray } else { $c.Red }
    $g.Status.Text = if ($g.Error) { $g.Error } else { "$($g.Note)" }
}

function Update-ClientList {
    $g = $script:Dlg
    $g.List.BeginUpdate(); $g.List.Items.Clear()
    try {
        foreach ($cl in Get-PairedClients) {
            $paused = [bool](Test-ClientPaused $cl)
            [void]$g.List.Items.Add([pscustomobject]@{ Uuid = $cl.uuid; Name = "$($cl.name)"; Paused = $paused
                CanPause = [bool]$cl.PSObject.Properties['enabled']; Label = "$($cl.name)" + $(if ($paused) { T 'client_paused_suffix' }) })
        }
    } catch { $g.Error = $_.Exception.Message }
    $g.List.EndUpdate()
    Update-ClientButtons
}

function Update-ClientButtons {
    $g = $script:Dlg; $sel = $g.List.SelectedItem
    $g.Unpair.Enabled = [bool]$sel
    $g.Toggle.Enabled = [bool]($sel -and $sel.CanPause)
    $g.Toggle.Text = if ($sel -and $sel.Paused) { T 'resume_device' } else { T 'pause_device' }
}

# Standalone PIN window started by the watcher. Only one pairing window at a time, also across processes.
function Show-PairPrompt([string]$PairingId) {
    [void][Windows.Forms.Application]::SetHighDpiMode([Windows.Forms.HighDpiMode]::PerMonitorV2)
    [Windows.Forms.Application]::EnableVisualStyles()
    Show-PairDialog -PairingId $PairingId -Standalone
}

function Show-PairDialog([string]$PairingId, [switch]$Standalone) {
    $mutex = [Threading.Mutex]::new($false, 'Local\CouchlightPair')
    if (!$mutex.WaitOne(0)) { $mutex.Dispose(); if (!$Standalone) { Show-Message (T 'the_pairing_window_is_already_open') | Out-Null }; return }
    try { Show-PairDialogCore $PairingId $Standalone } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}

function Show-PairDialogCore([string]$PairingId, [bool]$Standalone) {
    if (!(Read-SunshineCredential)) { Show-Message (T 'first_click_password_so_couchlight_manag') 'Warning' | Out-Null; return }
    $d = New-Dialog (T 'pair_a_device'); $t = $d.Tag
    $g = $script:Dlg = @{ Form = $d; Want = $PairingId; Seen = @{}; Error = ''; Note = ''; Lost = $false; Ended = ''; NameEdited = $false; Filling = $false; Tick = 0 }
    if ($Standalone) { $d.TopMost = $true; $d.StartPosition = 'CenterScreen'; $d.ShowInTaskbar = $true; if (Test-Path $script:IconFile) { $d.Icon = [Drawing.Icon]::new($script:IconFile) } }
    $steps = New-Label (T 'pair_steps')
    $steps.MaximumSize = [Drawing.Size]::new(480, 0); $t.Controls.Add($steps)
    $g.Pending = [Windows.Forms.ComboBox]@{ DropDownStyle = 'DropDownList'; Width = 460; DisplayMember = 'Label' }
    $t.Controls.Add((New-Label (T 'waiting_to_pair'))); $t.Controls.Add($g.Pending)

    $g.Card = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; FlowDirection = 'TopDown'; WrapContents = $false; Margin = [Windows.Forms.Padding]::new(0, 4, 0, 4); Visible = $false }
    $g.Who = New-Label '' $script:Ui.Title; $g.Who.Margin = [Windows.Forms.Padding]::new(0, 2, 0, 0)
    $g.Where = New-Label '' $script:Ui.Bold; $g.Where.Margin = [Windows.Forms.Padding]::new(0, 2, 0, 2)
    $g.Warn = New-Label ''; $g.Warn.MaximumSize = [Drawing.Size]::new(480, 0); $g.Warn.Margin = [Windows.Forms.Padding]::new(0, 2, 0, 4)
    $g.Card.Controls.AddRange(@($g.Who, $g.Where, $g.Warn)); $t.Controls.Add($g.Card)

    $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 2 }
    $g.Pin = [Windows.Forms.TextBox]@{ Width = 80; MaxLength = 4 }
    $g.Name = [Windows.Forms.TextBox]@{ Width = 220; Text = (T 'living_room_tv') }
    $grid.Controls.Add((New-Label 'PIN')); $grid.Controls.Add($g.Pin)
    $grid.Controls.Add((New-Label (T 'device_name'))); $grid.Controls.Add($g.Name); $t.Controls.Add($grid)
    $g.Status = New-Label ''; $g.Status.ForeColor = $script:Ui.Amber; $g.Status.MaximumSize = [Drawing.Size]::new(480, 0); $t.Controls.Add($g.Status)

    # Suggest the name the device reported until the user types their own.
    $g.Name.Add_TextChanged({ if (!$script:Dlg.Filling) { $script:Dlg.NameEdited = $true } })
    $g.Pending.Add_SelectedIndexChanged({ Select-PendingRequest })

    $row = New-Flow
    $g.Pair = New-Button (T 'pair') {
        $g = $script:Dlg; $sel = $g.Pending.SelectedItem; if (!$sel) { return }
        $pin = $g.Pin.Text.Trim(); $name = $g.Name.Text.Trim()
        try {
            Test-PairingInput $sel.Id $pin $name
            $g.Form.UseWaitCursor = $true
            try { $ok = Submit-PairingPin $sel.Id $pin $name } finally { $g.Form.UseWaitCursor = $false }
            if ($ok) { Show-Message ((T 'paired') + $name) | Out-Null; $g.Form.Close() }
            else { $g.Pin.Text = ''; $g.Ended = $sel.Id; Show-Message (T 'pairing_failed_wrong_pin_or_it') 'Warning' | Out-Null; Update-PendingList }
        } catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
    } $row
    $g.Deny = New-Button (T 'deny') {
        $g = $script:Dlg; $sel = $g.Pending.SelectedItem; if (!$sel) { return }
        try { $ok = Deny-PairingRequest $sel.Id } catch { Show-Message $_.Exception.Message 'Error' | Out-Null; return }
        $g.Note = if ($ok) { T 'pair_denied' $(if ($sel.Name) { $sel.Name } else { $sel.Address }) } else { T 'pair_already_gone' }
        $g.Ended = $sel.Id
        Update-PendingList
    } $row
    $d.CancelButton = New-Button (T 'close') { $script:Dlg.Form.Close() } $row
    $d.AcceptButton = $g.Pair
    $t.Controls.Add($row)

    $t.Controls.Add((New-Label (T 'paired_devices') $script:Ui.Bold))
    $g.List = [Windows.Forms.ListBox]@{ Width = 460; Height = 90; DisplayMember = 'Label' }
    $g.List.Add_SelectedIndexChanged({ Update-ClientButtons })
    $t.Controls.Add($g.List)
    $row2 = New-Flow
    $g.Toggle = New-Button (T 'pause_device') {
        $g = $script:Dlg; $sel = $g.List.SelectedItem; if (!$sel) { return }
        if (!$sel.Paused -and (Show-Message (T 'pause_device_ask' $sel.Name) 'Question' 'OKCancel') -ne 'OK') { return }
        try { if (!(Set-PairedClientEnabled $sel.Uuid $sel.Paused)) { Show-Message (T 'pause_failed') 'Warning' | Out-Null } }
        catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
        Update-ClientList
    } $row2
    $g.Unpair = New-Button (T 'unpair_selected') {
        $sel = $script:Dlg.List.SelectedItem; if (!$sel) { return }
        if ((Show-Message ((T 'unpair') + $sel.Name + (T 'that_device_must_pair_again_before')) 'Question' 'OKCancel') -ne 'OK') { return }
        try { [void](Remove-PairedClient $sel.Uuid) } catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
        Update-ClientList
    } $row2
    $t.Controls.Add($row2)

    # Countdown every second, Sunshine's list every other second (its own PIN page polls every 2 seconds too).
    $g.Timer = [Windows.Forms.Timer]@{ Interval = 1000 }
    $g.Timer.Add_Tick({ $g = $script:Dlg; if ((++$g.Tick % 2) -eq 0) { Update-PendingList } else { Update-PendingCard } })
    $d.Add_FormClosed({ $script:Dlg.Timer.Stop(); $script:Dlg.Timer.Dispose() })
    $d.Add_Shown({ Update-PendingList; Update-ClientList; $script:Dlg.Timer.Start(); $script:Dlg.Pin.Focus(); $script:Dlg.Form.Activate(); [Media.SystemSounds]::Asterisk.Play() })
    [void]$d.ShowDialog($(if ($Standalone) { $null } else { $script:Form }))
}

# Fallback when the built-in window cannot be used: the default browser, with the password on the clipboard.
function Open-SunshineAdminInBrowser([string]$Why) {
    $cred = try { Read-SunshineCredential } catch { $null }
    $text = if ($Why) { (T 'the_built_in_window_is_unavailable') + $Why + "`r`n`r`n" } else { '' }
    if ($cred) {
        [Windows.Forms.Clipboard]::SetText($cred.password)
        $text += (T 'admin_browser_fallback' $cred.user)
    }
    if ($text) { Show-Message $text | Out-Null }
    Start-Process $script:SunshineUrl
}

# Sunshine's admin page in Couchlight's own window, signed in automatically.
function Open-SunshineAdmin([switch]$Standalone) {
    if (!(Test-Path $script:credFile)) {
        Show-Message (T 'first_click_password_so_couchlight_manag_2') 'Warning' | Out-Null
        return
    }
    if ($script:AdminWindow -and !$script:AdminWindow.IsDisposed) { $script:AdminWindow.Activate(); return }
    if (!(Test-WebViewSdk)) {
        $ask = T 'admin_sdk_consent' $script:WebViewSdk.Version $script:sdkDir
        if ((Show-Message $ask 'Question' 'YesNo') -ne 'Yes') { Open-SunshineAdminInBrowser; return }
        try {
            if ($script:Form) { $script:Form.UseWaitCursor = $true }
            Install-WebViewSdk
        } catch { Open-SunshineAdminInBrowser $_.Exception.Message; return }
        finally { if ($script:Form) { $script:Form.UseWaitCursor = $false } }
    }
    try { $w = New-SunshineAdminWindow (T 'sunshine_admin_couchlight') }
    catch { Open-SunshineAdminInBrowser $_.Exception.Message; return }
    $script:AdminWindow = $w
    $w.Add_FormClosed({ if ($script:AdminWindow.LastError -match 'Initialization|WebView2|runtime') { Open-SunshineAdminInBrowser $script:AdminWindow.LastError } })
    if ($Standalone) {
        [void][Windows.Forms.Application]::SetHighDpiMode([Windows.Forms.HighDpiMode]::PerMonitorV2)
        [Windows.Forms.Application]::EnableVisualStyles()
        [Windows.Forms.Application]::Run($w)
    } else { $w.Show() }
}

# ---------------------------------------------------------------- required programs (src/Components.ps1)
# Checked at most every 30 seconds (it queries devices and installed programs); Reset clears the cache.
function Get-MissingComponentNames([switch]$Reset) {
    if ($Reset -or !$script:MissingAt -or ((Get-Date) - $script:MissingAt).TotalSeconds -ge 30) {
        $script:Missing = @(Get-ComponentState -SkipOwnership | Where-Object { !$_.Installed } | ForEach-Object { $script:Components[$_.Key].Name })
        $script:MissingAt = Get-Date
    }
    $script:Missing
}

function Show-ComponentsDialog {
    $d = New-Dialog (T 'components_title'); $t = $d.Tag
    $script:Dlg = @{ Form = $d }
    $intro = New-Label (T 'components_intro'); $intro.MaximumSize = [Drawing.Size]::new(560, 0); $t.Controls.Add($intro)
    $grid = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 3; Margin = [Windows.Forms.Padding]::new(0, 8, 0, 8) }
    $state = @(Get-ComponentState)
    foreach ($st in $state) {
        $c = $script:Components[$st.Key]
        # The pinned version is what Couchlight installs; a copy the user installed may be another version.
        $name = New-Label $(if ($st.Installed -and !$st.Owned) { $c.Name } else { "$($c.Name) $($c.Version)" }) $script:Ui.Bold; $grid.Controls.Add($name)
        $status = New-Label $(if ($st.Owned) { T 'comp_installed_by_us' } elseif ($st.Installed) { T 'comp_installed' } else { T 'comp_missing' }) $script:Ui.Bold
        $status.ForeColor = if ($st.Installed) { $script:Ui.Green } else { $script:Ui.Amber }
        $grid.Controls.Add($status)
        $link = [Windows.Forms.LinkLabel]@{ Text = "$(T 'comp_source') · $($c.License)"; AutoSize = $true; Tag = $c.Source; Margin = [Windows.Forms.Padding]::new(3, 3, 3, 0) }
        $link.Add_LinkClicked({ param($sender) Start-Process $sender.Tag })
        $grid.Controls.Add($link)
        $role = New-Label (T "comp_role_$($st.Key)"); $role.ForeColor = $script:Ui.Gray; $role.Margin = [Windows.Forms.Padding]::new(3, 0, 3, 8)
        $grid.Controls.Add($role); $grid.SetColumnSpan($role, 3)
    }
    $t.Controls.Add($grid)
    $missing = @($state | Where-Object { !$_.Installed })
    $owned = @($state | Where-Object Owned)
    if ($missing) {
        $list = ($missing | ForEach-Object { $c = $script:Components[$_.Key]; "• $($c.Name) $($c.Version) ($($c.License))  $($c.Url)" }) -join "`n"
        $consent = New-Label (T 'components_consent' $list); $consent.MaximumSize = [Drawing.Size]::new(560, 0); $t.Controls.Add($consent)
    }
    $script:Dlg.Status = New-Label ''; $script:Dlg.Status.ForeColor = $script:Ui.Amber; $script:Dlg.Status.MaximumSize = [Drawing.Size]::new(560, 0); $t.Controls.Add($script:Dlg.Status)
    $row = New-Flow; $t.Controls.Add($row)
    if ($missing) {
        $script:Dlg.Keys = ($missing.Key) -join ','
        $install = New-Button (T 'install_missing') {
            $f = $script:Dlg.Form
            $script:Dlg.Status.Text = T 'components_downloading'
            $f.UseWaitCursor = $true; $f.Enabled = $false
            try {
                $r = Invoke-BridgeCli @('components-install', '-Only', $script:Dlg.Keys)
                if (!$r.Ok) {
                    $failed = $r.Err
                    if (Test-Path (Join-Path $script:homeDir 'components-restart.flag')) { $failed += "`n`n" + (T 'components_done_restart') }
                    throw $failed
                }
                $done = ($script:Dlg.Keys -split ',' | ForEach-Object { $script:Components[$_].Name }) -join ', '
                $msg = T 'components_done' $done
                if (Test-Path (Join-Path $script:homeDir 'components-restart.flag')) { $msg += "`n`n" + (T 'components_done_restart') }
                $msg += "`n`n" + (T 'components_next')
                Show-Message $msg | Out-Null
                $f.Close()
            } catch { $script:Dlg.Status.Text = ''; Show-Message $_.Exception.Message 'Error' | Out-Null }
            finally { if (!$f.IsDisposed) { $f.Enabled = $true; $f.UseWaitCursor = $false } }
        } $row
        $install.Font = $script:Ui.Bold
        $d.AcceptButton = $install
    }
    if ($owned) {
        New-Button (T 'remove_ours') {
            $names = (@(Get-OwnedComponents) | ForEach-Object { "• $($script:Components[$_.Key].Name) $($_.Version)" }) -join "`n"
            if (!$names) { return }
            if ((Show-Message (T 'components_remove_ask' $names) 'Warning' 'OKCancel') -ne 'OK') { return }
            $f = $script:Dlg.Form; $f.UseWaitCursor = $true; $f.Enabled = $false
            try {
                $r = Invoke-BridgeCli @('components-remove')
                if (!$r.Ok) { throw $r.Err }
                Show-Message (T 'components_removed' (($r.Out -replace '^Removed:\s*', '').Trim())) | Out-Null
                $f.Close()
            } catch { Show-Message $_.Exception.Message 'Error' | Out-Null }
            finally { if (!$f.IsDisposed) { $f.Enabled = $true; $f.UseWaitCursor = $false } }
        } $row | Out-Null
    }
    $d.CancelButton = New-Button (T 'close') { $script:Dlg.Form.Close() } $row
    [void]$d.ShowDialog($script:Form)
    $d.Dispose()
    # Opened automatically once when something is missing; after that only from the button.
    [IO.Directory]::CreateDirectory($script:homeDir) | Out-Null
    Set-Content -LiteralPath (Join-Path $script:homeDir 'components-seen.txt') -Value $BridgeVersion
}

# ---------------------------------------------------------------- main window
function Update-BridgeStatus {
    $s = $script:Rows; $c = $script:Ui
    function Set-Row($Key, $Text, $Color) { $s[$Key].Text = $Text; $s[$Key].ForeColor = $Color }
    try {
        $cfg = try { Read-Profile } catch { $script:ProfileError = $_.Exception.Message; $null }
        $running = Test-Running
        $script:BtnToggle.Enabled = [bool]$cfg -or $running
        $script:BtnToggle.Text = if ($running) { T 'stop' } else { T 'start' }
        $script:BtnSetup.Font = [Drawing.Font]::new($script:BtnToggle.Font, $(if ($cfg) { [Drawing.FontStyle]::Regular } else { [Drawing.FontStyle]::Bold }))

        # Missing programs matter until Couchlight is set up. A working setup may use another virtual display
        # driver or no controller driver at all, so it is not nagged; Required programs… stays available.
        $badProfile = !$cfg -and $script:ProfileError -and (Test-Path $script:profileFile)
        $missing = @(if (!$cfg -and !$badProfile) { Get-MissingComponentNames })
        $script:BtnComponents.Font = [Drawing.Font]::new($script:BtnToggle.Font, $(if ($missing) { [Drawing.FontStyle]::Bold } else { [Drawing.FontStyle]::Regular }))
        if ($badProfile) {
            $script:Hint.Text = (T 'the_profile_is_invalid_click_setup') + $script:ProfileError
            $script:Hint.ForeColor = $c.Amber
        } elseif ($missing) {
            $script:Hint.Text = T 'missing_components_hint' ($missing -join ', ')
            $script:Hint.ForeColor = $c.Amber
        } elseif (!$cfg) {
            $script:Hint.Text = T 'not_set_up_yet_click_setup'
            $script:Hint.ForeColor = $c.Amber
        } else { $script:Hint.Text = '' }
        $script:Hint.Visible = [bool]$script:Hint.Text

        if ($running) { Set-Row 'watch' (T 'running') $c.Green } else { Set-Row 'watch' (T 'stopped') $(if ($cfg) { $c.Red } else { $c.Gray }) }

        $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
        $proc = [bool](Get-Process sunshine -ErrorAction SilentlyContinue)
        if ($proc) { Set-Row 'sun' (T 'running') $c.Green }
        elseif ($svc -and $svc.Status -eq 'Stopped') { Set-Row 'sun' (T 'stopped') $(if ($svc.StartType -eq 'Automatic') { $c.Red } else { $c.Gray }) }
        elseif ($svc) { Set-Row 'sun' "$($svc.Status)" $c.Amber }
        else { Set-Row 'sun' (T 'not_found') $c.Red }
        $script:BtnSun.Enabled = [bool]$svc; $script:BtnSunAuto.Enabled = [bool]$svc
        $script:BtnSun.Text = if ($proc -or ($svc -and $svc.Status -ne 'Stopped')) { T 'stop' } else { T 'start' }
        $sunAuto = $svc -and $svc.StartType -eq 'Automatic'
        if ($svc) { Set-Row 'sunauto' $(if ($sunAuto) { T 'on' } else { T 'off_click_start_in_the_sunshine' }) $(if ($sunAuto) { $c.Green } else { $c.Gray }) } else { Set-Row 'sunauto' '—' $c.Gray }
        $script:BtnSunAuto.Text = if ($sunAuto) { T 'turn_off_start_with_windows' } else { T 'turn_on_start_with_windows' }

        $script:BtnApply.Visible = $false
        if ($cfg) {
            switch (Get-ApplyState $cfg) {
                'applied' { Set-Row 'conf' (T 'applied') $c.Green }
                'pending' { Set-Row 'conf' (T 'not_applied') $c.Amber; $script:BtnApply.Visible = $true }
                default   { Set-Row 'conf' (T 'sunshine_conf_not_found') $c.Red }
            }
        } else { Set-Row 'conf' '—' $c.Gray }

        $cred = try { Read-SunshineCredential } catch { $null }
        if ($cred) { Set-Row 'cred' "$($cred.user) / ••••••••" $c.Gray }
        else { Set-Row 'cred' (T 'password_not_managed_by_couchlight_yet') $c.Amber }
        $script:BtnPair.Enabled = $script:BtnAdmin.Enabled = [bool]$proc
        # The paired list comes from Sunshine's API; refresh it every 30 seconds, not every tick.
        # A device waiting for its PIN outranks the list, so a PIN window hidden behind others is not missed.
        $waiting = @(if ($proc -and $cred) { Read-PendingPairingFile })
        $script:BtnPair.Font = if ($waiting.Count) { $script:Ui.Bold } else { $script:Ui.Font }
        if (!$proc) { Set-Row 'clients' '—' $c.Gray; $script:ClientsAt = $null }
        elseif (!$cred) { Set-Row 'clients' '—' $c.Gray }
        elseif ($waiting.Count) { Set-Row 'clients' (T 'pairing_waiting_row' $waiting.Count) $c.Amber; $script:ClientsAt = $null }
        elseif (!$script:ClientsAt -or ((Get-Date) - $script:ClientsAt).TotalSeconds -ge 30) {
            $script:ClientsAt = Get-Date
            try {
                $names = @(Get-PairedClients | ForEach-Object { "$($_.name)" + $(if (Test-ClientPaused $_) { T 'client_paused_suffix' }) })
                if ($names) { Set-Row 'clients' ($names -join '、') $c.Gray } else { Set-Row 'clients' (T 'none_yet_click_pair_a_device') $c.Amber }
            } catch { Set-Row 'clients' $_.Exception.Message $c.Red }
        }

        $vdd = Test-VirtualActive $cfg
        Set-Row 'vdd' $(if (!$cfg) { '—' } elseif ($vdd) { T 'active_2' } else { T 'inactive_2' }) $(if ($vdd) { $c.Green } else { $c.Gray })

        $streaming = Test-Path $script:sessionFlag
        if ($streaming -and $running) { Set-Row 'stream' (T 'streaming') $c.Green }
        elseif ($streaming) { Set-Row 'stream' (T 'last_stream_did_not_end_cleanly') $c.Amber }
        else { Set-Row 'stream' (T 'not_streaming_local') $c.Gray }

        if (!$cfg) { Set-Row 'audio' '—' $c.Gray }
        elseif ($cfg.sink) {
            $name = (Get-Outputs | Where-Object Id -eq $cfg.sink | Select-Object -First 1).Name
            if ($name) { Set-Row 'audio' ((T 'all_audio_to') + $name) $c.Gray }
            else { Set-Row 'audio' (T 'the_selected_virtual_speaker_is_missing') $c.Amber }
        } else { Set-Row 'audio' (T 'sunshine_decides') $c.Gray }

        $auto = Test-Path $script:LinkFile
        Set-Row 'auto' $(if ($auto) { T 'on' } else { T 'off' }) $(if ($auto) { $c.Green } else { $c.Gray })
        $script:BtnAuto.Text = if ($auto) { T 'turn_off_start_with_windows' } else { T 'turn_on_start_with_windows' }
        $script:BtnAuto.Enabled = [bool]$cfg

        $problem = if (Test-Path $script:healthFile) { (Get-Content $script:healthFile -Raw).Trim() } else { '' }
        if ($problem) { Set-Row 'health' $problem $c.Red } else { Set-Row 'health' (T 'none') $c.Gray }

        $lines = if (Test-Path $script:eventsFile) { Get-Content $script:eventsFile -Tail 14 } else { @() }
        $text = ($lines | ForEach-Object { $_ -replace '^(\d{4}-\d\d-\d\d)T', '$1 ' }) -join "`r`n"
        # Same width for both sections, whichever language or status text makes one of them wider.
        $script:Form.PerformLayout()
        $wide = ($script:Sections | Measure-Object -Property Width -Maximum).Maximum
        foreach ($box in $script:Sections) { if ($box.MinimumSize.Width -lt $wide) { $box.MinimumSize = [Drawing.Size]::new($wide, 0) } }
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

    $head = [Windows.Forms.TableLayoutPanel]@{ AutoSize = $true; ColumnCount = 3; Dock = 'Fill'; Margin = [Windows.Forms.Padding]::new(0, 0, 0, 6) }
    [void]$head.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('AutoSize'))
    [void]$head.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('Percent', 100))
    [void]$head.ColumnStyles.Add([Windows.Forms.ColumnStyle]::new('AutoSize'))
    $head.Controls.Add((New-Label 'Couchlight' $c.Title))
    $ver = New-Label "v$BridgeVersion"; $ver.ForeColor = $c.Gray; $ver.Margin = [Windows.Forms.Padding]::new(0, 10, 0, 0)
    $head.Controls.Add($ver)
    $globe = New-LanguageButton { $script:Reopen = $true; $script:Form.Close() }
    $globe.Anchor = 'Top, Right'; $head.Controls.Add($globe)
    $root.Controls.Add($head)

    $script:Hint = New-Label ''; $script:Hint.MaximumSize = [Drawing.Size]::new(600, 0); $root.Controls.Add($script:Hint)

    # Two sections so Couchlight's own controls are never mixed up with Sunshine's.
    $script:Rows = [ordered]@{}
    $script:ClientsAt = $null; $script:MissingAt = $null
    $script:Sections = @()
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
        $box.Controls.Add($stack); $root.Controls.Add($box); $script:Sections += $box
        $buttons
    }

    $cl = New-Section 'Couchlight' (T 'moves_games_to_the_tv_brings') @(
        @('watch', (T 'status')), @('auto', (T 'start_with_windows')),
        @('stream', (T 'streaming_2')), @('vdd', (T 'virtual_display')), @('health', (T 'problems')))
    $script:BtnToggle = New-Button '…' {
        Invoke-WithWait {
            if (Test-Running) {
                $msg = if (Test-Path $script:sessionFlag) { T 'a_stream_is_active_stopping_couchlight' } else { T 'stop_couchlight' }
                if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
                Stop-Bridge
            } elseif (!(Start-BridgeBackground)) { throw ((T 'the_watcher_did_not_start_see') + $script:eventsFile) }
        }
    } $cl
    $script:BtnAuto = New-Button '…' {
        Invoke-WithWait {
            if (Test-Path $script:LinkFile) {
                if (!(Test-OwnShortcut $script:LinkFile)) { throw (T 'the_sign_in_shortcut_points_to') }
                Remove-Item -LiteralPath $script:LinkFile
            } else { New-BridgeShortcut $script:LinkFile 'run' }
        }
    } $cl
    $script:BtnSetup = New-Button (T 'setup') { Show-SetupDialog; Update-BridgeStatus } $cl
    New-Button (T 'recover') {
        if ((Show-Message (T 'stops_couchlight_and_if_the_virtual') 'Warning' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait {
            $r = Invoke-BridgeCli @('restore')
            if ($r.Ok) { Show-Message (T 'restored_couchlight_is_stopped_click_sta') | Out-Null } else { throw $r.Err }
        }
    } $cl | Out-Null

    $sn = New-Section 'Sunshine' (T 'the_streaming_server_moonlight_connects') @(
        @('sun', (T 'status')), @('sunauto', (T 'start_with_windows')),
        @('conf', (T 'couchlight_settings')), @('audio', (T 'tv_audio')),
        @('cred', (T 'admin_account')), @('clients', (T 'paired_devices_2')))
    $script:BtnSun = New-Button '…' {
        $svc = Get-Service SunshineService -ErrorAction SilentlyContinue
        $stop = [bool](Get-Process sunshine -ErrorAction SilentlyContinue) -or ($svc -and $svc.Status -ne 'Stopped')
        $msg = if (!$stop) { T 'start_sunshine_needs_administrator_appro' }
               elseif (Test-Path $script:sessionFlag) { T 'a_stream_is_active_stopping_sunshine' }
               else { T 'stop_sunshine_moonlight_cannot_connect_u' }
        if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @($(if ($stop) { 'sunshine-stop' } else { 'sunshine-start' })); if (!$r.Ok) { throw $r.Err } }
    } $sn
    $script:BtnSunAuto = New-Button '…' {
        $auto = (Get-Service SunshineService -ErrorAction SilentlyContinue).StartType -eq 'Automatic'
        $msg = if ($auto) { T 'turn_off_start_with_windows_for' }
               else { T 'turn_on_start_with_windows_for' }
        if ((Show-Message $msg 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @($(if ($auto) { 'sunshine-autostart-off' } else { 'sunshine-autostart-on' })); if (!$r.Ok) { throw $r.Err } }
    } $sn
    $script:BtnApply = New-Button (T 'apply_couchlight_settings') {
        if ((Show-Message (T 'backs_up_and_updates_sunshine_s') 'Question' 'OKCancel') -ne 'OK') { return }
        Invoke-WithWait { $r = Invoke-BridgeCli @('apply'); if (!$r.Ok) { throw $r.Err } }
    } $sn
    $script:BtnPair = New-Button (T 'pair_a_device_2') { Show-PairDialog; $script:ClientsAt = $null; Update-BridgeStatus } $sn
    New-Button (T 'password_2') { Show-CredentialDialog; $script:ClientsAt = $null; Update-BridgeStatus } $sn | Out-Null
    $script:BtnAdmin = New-Button (T 'open_admin_page') { Open-SunshineAdmin } $sn

    $foot = [Windows.Forms.FlowLayoutPanel]@{ AutoSize = $true; MaximumSize = [Drawing.Size]::new(620, 0) }
    $root.Controls.Add($foot)
    $script:BtnComponents = New-Button (T 'components') { Show-ComponentsDialog; [void](Get-MissingComponentNames -Reset); Update-BridgeStatus } $foot
    New-Button (T 'desktop_shortcut') {
        Invoke-WithWait {
            $path = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Couchlight.lnk'
            New-BridgeShortcut $path 'ui'
            Show-Message ((T 'created') + $path) | Out-Null
        }
    } $foot | Out-Null
    New-Button (T 'log') { if (Test-Path $script:eventsFile) { Start-Process notepad.exe "`"$($script:eventsFile)`"" } } $foot | Out-Null
    New-Button (T 'help') { Start-Process notepad.exe "`"$(Get-ReadmePath $script:AppRoot)`"" } $foot | Out-Null

    $root.Controls.Add((New-Label (T 'recent_events')))
    $script:LogBox = [Windows.Forms.TextBox]@{ Multiline = $true; ReadOnly = $true; ScrollBars = 'Vertical'; WordWrap = $false; Font = $c.Mono; Size = [Drawing.Size]::new(600, 170) }
    $root.Controls.Add($script:LogBox)

    $script:Timer = [Windows.Forms.Timer]@{ Interval = 2000 }
    $script:Timer.Add_Tick({
        # The language was changed from the tray icon: rebuild in the new language.
        if ((Test-LanguageChanged) -and $script:Form.Enabled -and $script:Form.Visible -and !$script:Form.OwnedForms.Count) { $script:Reopen = $true; $script:Form.Close(); return }
        if ($script:Form -and $script:Form.Enabled) { Update-BridgeStatus }
    })
    $form.Add_Shown({
        Update-BridgeStatus; $script:Timer.Start()
        # First run (no settings yet) with something missing: offer to install it. Upgrades from 0.7 are not interrupted.
        if (!(Test-Path $script:profileFile) -and !(Test-Path (Join-Path $script:homeDir 'components-seen.txt')) -and @(Get-MissingComponentNames).Count) {
            $script:Form.BeginInvoke([Action] { Show-ComponentsDialog; [void](Get-MissingComponentNames -Reset); Update-BridgeStatus }) | Out-Null
        }
    })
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
        # Changing the language closes the window and builds it again in the new language.
        do {
            $script:Reopen = $false
            Initialize-UiTheme
            $form = New-BridgeWindow
            if ($script:LastLocation) { $form.StartPosition = 'Manual'; $form.Location = $script:LastLocation }
            [void]$form.ShowDialog()
            $script:LastLocation = $form.Location
            $form.Dispose()
        } while ($script:Reopen)
    } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}
