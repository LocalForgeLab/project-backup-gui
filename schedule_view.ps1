function Invoke-Schtasks([string[]]$Arguments) {
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & schtasks.exe @Arguments 2>&1
        return @{ Code = $LASTEXITCODE; Output = @($out | ForEach-Object { "$_" }) }
    } finally {
        $ErrorActionPreference = $prev
    }
}

function Get-TaskStatusText([string]$TaskName) {
    $res = Invoke-Schtasks @('/Query', '/TN', $TaskName, '/FO', 'LIST')
    if ($res.Code -ne 0) { return (T 'sched_none') }
    return ($res.Output | Where-Object { $_ -match 'Next Run Time|다음 실행 시간|Status|상태|Schedule|일정' }) -join "`r`n"
}

function New-ScheduleView([scriptblock]$GetCurrentConfig, [scriptblock]$OnSaveProfile) {
    $taskName = 'ProjectBackUP_AutoBackup'
    $panel = New-Object Windows.Forms.Panel; $panel.Dock = 'Fill'; $panel.Tag = 'card'
    $hdr = New-CardHeader (T 'sched_hdr_title') (T 'sched_hdr_sub')
    $body = New-Object Windows.Forms.Panel; $body.Dock = 'Fill'; $body.Tag = 'card'

    $lblFreq = New-Object Windows.Forms.Label; $lblFreq.Text = T 'lbl_freq'; $lblFreq.SetBounds(0, 12, 130, 20)
    $freqBox = New-Object Windows.Forms.ComboBox; $freqBox.DropDownStyle = 'DropDownList'
    $freqBox.SetBounds(0, 36, 140, 26)
    [void]$freqBox.Items.AddRange(@((T 'freq_daily'), (T 'freq_weekly')))
    $freqBox.SelectedIndex = 0

    $lblDay = New-Object Windows.Forms.Label; $lblDay.Text = T 'lbl_day'; $lblDay.SetBounds(160, 12, 140, 20)
    $dayBox = New-Object Windows.Forms.ComboBox; $dayBox.DropDownStyle = 'DropDownList'
    $dayBox.SetBounds(160, 36, 110, 26); $dayBox.Enabled = $false
    [void]$dayBox.Items.AddRange(@('MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'))
    $dayBox.SelectedIndex = 0

    $lblTime = New-Object Windows.Forms.Label; $lblTime.Text = T 'lbl_time'; $lblTime.SetBounds(290, 12, 120, 20)
    $timePicker = New-Object Windows.Forms.DateTimePicker
    $timePicker.Format = 'Time'; $timePicker.ShowUpDown = $true
    $timePicker.CustomFormat = 'HH:mm'; $timePicker.Format = 'Custom'
    $timePicker.SetBounds(290, 36, 110, 26)

    $fullMode = New-Object Windows.Forms.RadioButton
    $fullMode.Text = T 'btn_mode_full'
    $fullMode.SetBounds(420, 34, 110, 24)
    $incrementalMode = New-Object Windows.Forms.RadioButton
    $incrementalMode.Text = T 'btn_mode_inc'
    $incrementalMode.SetBounds(530, 34, 120, 24)
    $initialConfig = & $GetCurrentConfig
    $incrementalMode.Checked = ($null -ne $initialConfig -and [bool]$initialConfig.incremental)
    $fullMode.Checked = -not $incrementalMode.Checked

    $statusBox = New-Object Windows.Forms.TextBox
    $statusBox.Multiline = $true; $statusBox.ReadOnly = $true; $statusBox.ScrollBars = 'Vertical'
    $statusBox.SetBounds(0, 78, 620, 160); $statusBox.Anchor = 'Top, Bottom, Left, Right'
    $statusBox.Text = Get-TaskStatusText $taskName

    $body.Controls.AddRange(@(
        $lblFreq, $freqBox, $lblDay, $dayBox, $lblTime, $timePicker,
        $fullMode, $incrementalMode,
        $statusBox
    ))
    $panel.Controls.AddRange(@($body, $hdr))

    $freqBox.Add_SelectedIndexChanged({
        $dayBox.Enabled = ($freqBox.SelectedIndex -eq 1)
    }.GetNewClosure())

    $regAction = {
        $cfg = & $GetCurrentConfig
        if (@($cfg.sources).Count -eq 0 -or @($cfg.destinations).Count -eq 0) {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_sched_need_paths'), (T 'title_need_cfg'))
            return
        }
        $saveOk = & $OnSaveProfile
        if ($saveOk -eq $false) {
            $errMsg = T 'msg_sched_save_fail'
            if ($script:lastSaveError) { $errMsg += "`r`n$script:lastSaveError" }
            [void][Windows.Forms.MessageBox]::Show($errMsg, (T 'title_sched_fail'))
            return
        }
        $taskCmd = if ($env:PROJECT_BACKUP_EXE) {
            "`"$($env:PROJECT_BACKUP_EXE)`" --scheduled"
        } else {
            "wscript.exe `"$(Join-Path $PSScriptRoot 'Start_Scheduled.vbs')`""
        }
        $timeStr = $timePicker.Value.ToString('HH:mm')
        $scArgs = @('/Create', '/F', '/TN', $taskName, '/TR', $taskCmd, '/ST', $timeStr)
        if ($freqBox.SelectedIndex -eq 1) {
            $scArgs += @('/SC', 'WEEKLY', '/D', [string]$dayBox.SelectedItem)
        } else {
            $scArgs += @('/SC', 'DAILY')
        }
        $res = Invoke-Schtasks $scArgs
        if ($res.Code -ne 0) {
            [void][Windows.Forms.MessageBox]::Show(($res.Output -join "`r`n"), (T 'title_sched_fail'))
        } else {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_sched_ok' @($timeStr)), (T 'title_sched_ok'))
        }
        $statusBox.Text = Get-TaskStatusText $taskName
    }.GetNewClosure()

    $delAction = {
        $res = Invoke-Schtasks @('/Delete', '/F', '/TN', $taskName)
        if ($res.Code -ne 0) {
            [void][Windows.Forms.MessageBox]::Show(($res.Output -join "`r`n"), (T 'title_sched_del_info'))
        } else {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_sched_del_ok'), (T 'title_del_ok'))
        }
        $statusBox.Text = Get-TaskStatusText $taskName
    }.GetNewClosure()

    $chkAction = {
        $statusBox.Text = Get-TaskStatusText $taskName
    }.GetNewClosure()

    $exportSchedule = {
        @{
            frequency  = if ($freqBox.SelectedIndex -eq 1) { '매주' } else { '매일' }
            day        = [string]$dayBox.SelectedItem
            time       = $timePicker.Value.ToString('HH:mm')
            incremental = $incrementalMode.Checked
            registered = (Get-TaskStatusText $taskName)
        }
    }.GetNewClosure()

    $applySchedule = {
        param($Sched)
        if ($null -eq $Sched) { return }
        if ($null -ne $Sched.PSObject.Properties['frequency']) {
            $f = [string]$Sched.frequency
            $freqBox.SelectedIndex = if ($f -eq '매주' -or $f -ieq 'weekly') { 1 } else { 0 }
        }
        if ($null -ne $Sched.PSObject.Properties['day']) {
            $dIdx = $dayBox.Items.IndexOf([string]$Sched.day)
            if ($dIdx -ge 0) { $dayBox.SelectedIndex = $dIdx }
        }
        if ($null -ne $Sched.PSObject.Properties['time']) {
            try {
                $dt = [datetime]::ParseExact([string]$Sched.time, 'HH:mm', $null)
                $timePicker.Value = [datetime]::Today.Add($dt.TimeOfDay)
            } catch {}
        }
        if ($null -ne $Sched.PSObject.Properties['incremental']) {
            $incrementalMode.Checked = [bool]$Sched.incremental
            $fullMode.Checked = -not $incrementalMode.Checked
        }
    }.GetNewClosure()

    $applyLanguage = {
        Set-CardHeaderText $hdr (T 'sched_hdr_title') (T 'sched_hdr_sub')
        $lblFreq.Text = T 'lbl_freq'
        $curIdx = $freqBox.SelectedIndex
        $freqBox.Items.Clear()
        [void]$freqBox.Items.AddRange(@((T 'freq_daily'), (T 'freq_weekly')))
        $freqBox.SelectedIndex = if ($curIdx -eq 1) { 1 } else { 0 }
        $lblDay.Text = T 'lbl_day'
        $lblTime.Text = T 'lbl_time'
        $fullMode.Text = T 'btn_mode_full'
        $incrementalMode.Text = T 'btn_mode_inc'
        $statusBox.Text = Get-TaskStatusText $taskName
    }.GetNewClosure()

    return @{
        Panel          = $panel
        ExportSchedule = $exportSchedule
        ApplySchedule  = $applySchedule
        ApplyLanguage  = $applyLanguage
        Actions        = @{
            Register = $regAction
            Delete   = $delAction
            Refresh  = $chkAction
        }
    }
}
