Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'i18n_data.ps1')
. (Join-Path $PSScriptRoot 'i18n.ps1')
. (Join-Path $PSScriptRoot 'log.ps1')
. (Join-Path $PSScriptRoot 'atomic_io.ps1')
. (Join-Path $PSScriptRoot 'profile_store.ps1')
. (Join-Path $PSScriptRoot 'theme.ps1')
. (Join-Path $PSScriptRoot 'nav_layout.ps1')
. (Join-Path $PSScriptRoot 'list_helpers.ps1')
. (Join-Path $PSScriptRoot 'backup_views.ps1')
. (Join-Path $PSScriptRoot 'schedule_view.ps1')
. (Join-Path $PSScriptRoot 'restore_views.ps1')
. (Join-Path $PSScriptRoot 'dashboard_views.ps1')
. (Join-Path $PSScriptRoot 'help_dialog.ps1')

$dataRoot = if ($env:PROJECT_BACKUP_DATA_DIR) { $env:PROJECT_BACKUP_DATA_DIR } else { $PSScriptRoot }
$logRoot = Join-Path $dataRoot 'logs'
$profilePath = Join-Path $dataRoot 'backup_profile.json'
$savedProfile = Load-BackupProfile $profilePath
if ($null -ne $savedProfile -and $null -ne $savedProfile.PSObject.Properties['language'] -and $savedProfile.language) {
    Set-UiLanguage ([string]$savedProfile.language)
}

$script:AppVersion = '0.2'
$form = New-Object Windows.Forms.Form
$form.Text = (T 'app_title') + " v$script:AppVersion"
$form.Size = New-Object Drawing.Size(760, 520)
$form.MinimumSize = New-Object Drawing.Size(640, 460)
$form.StartPosition = 'CenterScreen'
$form.KeyPreview = $true
$form.Font = New-Object Drawing.Font('Malgun Gothic', 9)

$shell = Initialize-NavShell $form
$themes = Get-DarkThemes
$script:currentTheme = '다크'
$script:activeMain = 'dashboard'
$script:activeSub = 'summary'
$script:isFullScreen = $false
$script:prevBounds = $form.Bounds
$script:prevState = $form.WindowState
$script:prevBorder = $form.FormBorderStyle

$toggleFullScreen = {
    if (-not $script:isFullScreen) {
        $script:prevState = $form.WindowState
        $script:prevBorder = $form.FormBorderStyle
        if ($form.WindowState -eq 'Normal') { $script:prevBounds = $form.Bounds }
        $form.FormBorderStyle = 'None'; $form.WindowState = 'Maximized'
        $script:isFullScreen = $true
    } else {
        $form.FormBorderStyle = $script:prevBorder
        $form.WindowState = 'Normal'; $form.Bounds = $script:prevBounds
        if ($script:prevState -eq 'Maximized') { $form.WindowState = 'Maximized' }
        $script:isFullScreen = $false
    }
}

$saveCurrentProfile = {
    if ($null -eq $script:backupCtrls) { return }
    try {
        $data = & $script:backupCtrls.ExportState
        $data.theme = $script:currentTheme
        $data.language = Get-UiLanguage
        if ($script:scheduleCtrls) { $data.schedule = & $script:scheduleCtrls.ExportSchedule }
        Save-BackupProfile $profilePath $data
    } catch {}
}

$exportAllSettings = {
    Export-FullSettingsDialog $form $script:backupCtrls $script:scheduleCtrls $script:currentTheme
}

$importAllSettings = {
    Import-FullSettingsDialog $form $script:backupCtrls $script:scheduleCtrls $themes $selectTheme $selectLanguage $updateSummary
}

$resetAllSettings = {
    Reset-AllSettings $form $profilePath $script:backupCtrls $script:scheduleCtrls $selectTheme $selectLanguage $updateSummary
}

$selectTheme = {
    param([string]$Name)
    if ($themes.Contains($Name)) {
        $script:currentTheme = $Name
        Apply-ControlTheme $form $themes[$Name]
        & $saveCurrentProfile
    }
}

$updateSummary = {
    if ($null -eq $script:backupCtrls) { return }
    & $saveCurrentProfile
    $s = & $script:backupCtrls.GetSummary
    $srcLines = if ($s.SourceCount -gt 0) { ($s.Sources | ForEach-Object { "  - $_" }) -join "`r`n" } else { (T 'sum_none') }
    $dstLines = if ($s.DestinationCount -gt 0) {
        ($s.Destinations | ForEach-Object {
            $r = [IO.Path]::GetPathRoot([string]$_)
            $st = if ($r -and (Test-Path -LiteralPath $r)) { (T 'sum_connected') } else { (T 'sum_disconnected') }
            "  - $_  [$st]"
        }) -join "`r`n"
    } else { (T 'sum_none') }
    $excText = if ($s.SkipExcludes) { (T 'sum_skip_excludes') } else { (T 'sum_exclude_counts' @($s.ExcludeDirCount, $s.ExcludeFileCount)) }
    $recent = @(Get-RecentJobLogs $logRoot 1)
    $lastRun = if ($recent.Count -gt 0) { $recent[0].Label } else { (T 'sum_no_history') }
    $script:dashCtrls.SummaryBox.Text = @(
        (T 'sum_sources_hdr' @($s.SourceCount)),
        $srcLines,
        '',
        (T 'sum_excludes_hdr' @($excText)),
        '',
        (T 'sum_dests_hdr' @($s.DestinationCount)),
        $dstLines,
        '',
        (T 'sum_last_run_hdr' @($lastRun))
    ) -join "`r`n"
}

$script:backupCtrls = New-BackupViews $form { param($cfg) Start-JobProcess $cfg } $updateSummary {
    param($ctrl) Apply-ControlTheme $ctrl $themes[$script:currentTheme]
}
$script:scheduleCtrls = New-ScheduleView $script:backupCtrls.ExportState $saveCurrentProfile
$script:restoreCtrls = New-RestoreViews $form { param($cfg) Start-JobProcess $cfg }
$script:dashCtrls = New-DashboardAndLogViews $logRoot @($themes.Keys) `
    { param($m, $s) & $navigateTo $m $s } $selectTheme $toggleFullScreen $exportAllSettings $importAllSettings $resetAllSettings

$subDefs = @{
    dashboard = @(
        @{ Key = 'summary'; TextKey = 'sub_summary'; Width = 120; View = $script:dashCtrls.Views.summary },
        @{ Key = 'theme';   TextKey = 'sub_theme';   Width = 136; View = $script:dashCtrls.Views.theme }
    )
    backup = @(
        @{ Key = 'sources';  TextKey = 'sub_sources';  Width = 136; View = $script:backupCtrls.Views.sources },
        @{ Key = 'excludes'; TextKey = 'sub_excludes'; Width = 112; View = $script:backupCtrls.Views.excludes },
        @{ Key = 'drive';    TextKey = 'sub_drive';    Width = 128; View = $script:backupCtrls.Views.drive },
        @{ Key = 'schedule'; TextKey = 'sub_schedule'; Width = 112; View = $script:scheduleCtrls.Panel }
    )
    restore = @(
        @{ Key = 'folder';  TextKey = 'sub_restore_folder'; Width = 148; View = $script:restoreCtrls.Views.folder },
        @{ Key = 'install'; TextKey = 'sub_install';        Width = 160; View = $script:restoreCtrls.Views.install }
    )
    logs = @(
        @{ Key = 'logs'; TextKey = 'sub_logs'; Width = 150; View = $script:dashCtrls.Views.logs }
    )
}

$script:subStartBtn = $null
$script:jobRunning = $false

function Set-RtlRecursive($ctrl, [bool]$isRtl) {
    $ctrl.RightToLeft = if ($isRtl) {
        [System.Windows.Forms.RightToLeft]::Yes
    } else {
        [System.Windows.Forms.RightToLeft]::No
    }
    if ($null -ne $ctrl.PSObject.Properties['UseCompatibleTextRendering']) {
        $ctrl.UseCompatibleTextRendering = $isRtl
    }
    foreach ($child in $ctrl.Controls) {
        Set-RtlRecursive $child $isRtl
    }
}

$selectLanguage = {
    param([string]$Code)
    Set-UiLanguage $Code
    $form.RightToLeftLayout = $false
    Set-RtlRecursive $form ($Code -eq 'ar')
    $form.Text = (T 'app_title') + " v$script:AppVersion"
    $shell.MainButtons['dashboard'].Text = T 'nav_dashboard'
    $shell.MainButtons['backup'].Text = T 'nav_backup'
    $shell.MainButtons['restore'].Text = T 'nav_restore'
    $shell.MainButtons['logs'].Text = T 'nav_logs'
    $shell.LangButton.Text = (Get-UiLanguageName) + ' ▾'
    $shell.HelpButton.Text = T 'nav_help'
    if (-not $script:jobRunning) {
        $shell.StatusLabel.Text = T 'status_ready'
    }
    & $script:dashCtrls.ApplyLanguage
    & $script:backupCtrls.ApplyLanguage
    & $script:restoreCtrls.ApplyLanguage
    & $script:scheduleCtrls.ApplyLanguage
    & $navigateTo $script:activeMain $script:activeSub
    & $saveCurrentProfile
}

$navigateTo = {
    param([string]$MainKey, [string]$SubKey = '')
    $script:activeMain = $MainKey
    $defs = $subDefs[$MainKey]
    if (-not $SubKey -or -not ($defs | Where-Object { $_.Key -eq $SubKey })) {
        $SubKey = $defs[0].Key
    }
    $script:activeSub = $SubKey

    foreach ($k in $shell.MainButtons.Keys) {
        $shell.MainButtons[$k].Tag = if ($k -eq $MainKey) { 'active' } else { '' }
    }
    $shell.SubBar.Controls.Clear()
    $script:subStartBtn = $null
    $targetView = $null
    foreach ($def in $defs) {
        $w = if ($def.Width) { [int]$def.Width } else { 130 }
        $subBtn = New-NavButton (T $def.TextKey) $w 30
        if ($def.Key -eq $SubKey) {
            $subBtn.Tag = 'active'
            $targetView = $def.View
        }
        $m = $MainKey; $s = $def.Key
        $subBtn.Add_Click({ & $navigateTo $m $s }.GetNewClosure())
        [void]$shell.SubBar.Controls.Add($subBtn)
    }
    if ($MainKey -eq 'backup') {
        $btnText = if ($script:jobRunning) { T 'btn_stop_backup' } else { T 'btn_start_backup' }
        $startBtn = New-NavButton $btnText 140 30
        $startBtn.Tag = 'primary'
        $startBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9, [Drawing.FontStyle]::Bold)
        $startBtn.Add_Click({
            if ($script:jobRunning) {
                if ($script:jobDir -and ([Windows.Forms.MessageBox]::Show(
                    (T 'msg_stop_confirm'), (T 'title_stop_confirm'), 'YesNo', 'Warning') -eq 'Yes')) {
                    [IO.File]::WriteAllText((Join-Path $script:jobDir 'stop.flag'), 'stop')
                    if ($script:subStartBtn) { $script:subStartBtn.Enabled = $false }
                }
            } else {
                & $script:backupCtrls.StartBackup
            }
        }.GetNewClosure())
        [void]$shell.SubBar.Controls.Add($startBtn)
        $script:subStartBtn = $startBtn
    }

    $shell.ContentBox.Controls.Clear()
    if ($targetView) { [void]$shell.ContentBox.Controls.Add($targetView) }
    if ($MainKey -eq 'dashboard' -and $SubKey -eq 'summary') { & $updateSummary }
    if ($MainKey -eq 'logs') { & $script:dashCtrls.RefreshHistory }
    & $selectTheme $script:currentTheme
}

foreach ($k in $shell.MainButtons.Keys) {
    $mk = $k
    $shell.MainButtons[$k].Add_Click({ & $navigateTo $mk }.GetNewClosure())
}

$langMenu = New-Object Windows.Forms.ContextMenuStrip
foreach ($langItem in (Get-SupportedLanguages)) {
    $mi = New-Object Windows.Forms.ToolStripMenuItem($langItem.Name)
    $code = $langItem.Code
    $mi.Add_Click({ & $selectLanguage $code }.GetNewClosure())
    [void]$langMenu.Items.Add($mi)
}
$shell.LangButton.Add_Click({
    $curCode = Get-UiLanguage
    $langs = Get-SupportedLanguages
    for ($i = 0; $i -lt $langMenu.Items.Count; $i++) {
        $langMenu.Items[$i].Checked = ($langs[$i].Code -eq $curCode)
    }
    $langMenu.Show($shell.LangButton, (New-Object Drawing.Point(0, $shell.LangButton.Height)))
}.GetNewClosure())
$shell.HelpButton.Add_Click({
    Show-HelpDialog $form $themes[$script:currentTheme]
}.GetNewClosure())

$form.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq 'F11') {
        $e.Handled = $true; & $toggleFullScreen
    } elseif ($e.KeyCode -eq 'Escape' -and $script:isFullScreen) {
        $e.Handled = $true; & $toggleFullScreen
    }
})

$script:process = $null; $script:stdoutPath = $null
$script:stderrPath = $null; $script:jobDir = $null; $script:logReadErrorShown = $false
$script:timer = New-Object Windows.Forms.Timer; $script:timer.Interval = 700

function Update-Log {
    $selDir = & $script:dashCtrls.GetSelectedLogDir
    if ($selDir -and $script:jobDir -and ($selDir -ne $script:jobDir)) { return }
    $output = Read-SharedLogText @($script:stdoutPath, $script:stderrPath)
    $lb = $script:dashCtrls.LogBox
    if ($lb.Text -ne $output) {
        $lb.Text = $output; $lb.SelectionStart = $lb.TextLength; $lb.ScrollToCaret()
    }
}

function Set-ActionButtonsEnabled([bool]$Enabled) {
    $script:jobRunning = -not $Enabled
    if ($script:subStartBtn) {
        $script:subStartBtn.Text = if ($Enabled) { T 'btn_start_backup' } else { T 'btn_stop_backup' }
        $script:subStartBtn.Enabled = $true
    }
    $script:restoreCtrls.RestoreButton.Enabled = $Enabled
    $script:restoreCtrls.InstallButton.Enabled = $Enabled
}

function Start-JobProcess($Config) {
    $script:jobDir = $null; $script:logReadErrorShown = $false
    try {
        $script:jobDir = New-JobLogDirectory $logRoot $Config.action
        $configPath = Join-Path $script:jobDir 'config.json'
        $script:stdoutPath = Join-Path $script:jobDir 'output.log'
        $script:stderrPath = Join-Path $script:jobDir 'error.log'
        if (-not $Config.ContainsKey('language')) { $Config['language'] = Get-UiLanguage }
        $json = ConvertTo-Json -InputObject $Config -Depth 4
        [IO.File]::WriteAllText($configPath, $json, (New-Object Text.UTF8Encoding($true)))
        $worker = Join-Path $PSScriptRoot 'worker.ps1'
        $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$worker`"", '-ConfigPath', "`"$configPath`"")
        $script:process = Start-Process -FilePath 'powershell.exe' -ArgumentList $args `
            -WindowStyle Hidden -PassThru -RedirectStandardOutput $script:stdoutPath -RedirectStandardError $script:stderrPath
        $null = $script:process.Handle
        Set-ActionButtonsEnabled $false
        $script:runningActionLabel = Resolve-LogActionLabel ([string]$Config.action)
        if ($Config.action -eq 'backup') {
            $script:dashCtrls.ProgressBar.Style = 'Blocks'
            $script:dashCtrls.ProgressBar.Value = 0
        } else {
            $script:dashCtrls.ProgressBar.Style = 'Marquee'
            $script:dashCtrls.ProgressBar.MarqueeAnimationSpeed = 30
        }
        $script:dashCtrls.LogBox.Text = T 'log_job_starting'
        $shell.StatusLabel.Text = T 'status_running' @($script:runningActionLabel)
        & $navigateTo 'logs' 'logs'
        $script:timer.Start()
    } catch {
        $msg = $_.Exception.Message
        if ($script:jobDir) { try { Write-JobStatus $script:jobDir (T 'log_start_failed' @($msg)) } catch {} }
        [void][Windows.Forms.MessageBox]::Show($msg, (T 'err_job_start'))
    }
}

$script:timer.Add_Tick({
    $finished = $script:process.HasExited; $logError = $null
    try { Update-Log } catch { $logError = $_.Exception.Message }
    if (-not $finished -and $script:jobDir) {
        $progRaw = (Read-SharedLogText @((Join-Path $script:jobDir 'progress.txt'))).Trim()
        $pct = 0
        if ([int]::TryParse($progRaw, [ref]$pct)) {
            $pct = [Math]::Max(0, [Math]::Min(100, $pct))
            $script:dashCtrls.ProgressBar.Style = 'Blocks'
            $script:dashCtrls.ProgressBar.Value = $pct
            $shell.StatusLabel.Text = T 'status_running_pct' @($script:runningActionLabel, $pct)
        }
    }
    if ($finished) {
        $script:timer.Stop(); $script:process.WaitForExit(); $code = $script:process.ExitCode
        try { Update-Log } catch { $logError = $_.Exception.Message }
        try { Write-JobStatus $script:jobDir (T 'sched_exit_code' @($code)) } catch { $logError = $_.Exception.Message }
        Set-ActionButtonsEnabled $true
        $script:dashCtrls.ProgressBar.Style = 'Blocks'
        $script:dashCtrls.ProgressBar.Value = if ($code -eq 0) { 100 } else { 0 }
        & $script:dashCtrls.RefreshHistory
        $lb = $script:dashCtrls.LogBox
        if ($code -eq 0) {
            $lb.AppendText("`r`n" + (T 'log_job_done') + "`r`n")
            $shell.StatusLabel.Text = T 'status_done'
        } else {
            $lb.AppendText("`r`n" + (T 'log_job_failed' @($code)) + "`r`n")
            $shell.StatusLabel.Text = T 'status_failed' @($code)
        }
        $script:process.Dispose(); $script:process = $null
    }
    if ($logError -and (-not $script:logReadErrorShown -or $finished)) {
        [void][Windows.Forms.MessageBox]::Show($logError, (T 'err_log_io'))
        $script:logReadErrorShown = $true
    }
})

$form.Add_FormClosing({
    param($sender, $eventArgs)
    if ($script:process -and -not $script:process.HasExited) {
        [void][Windows.Forms.MessageBox]::Show((T 'msg_wait_finish'), (T 'title_job_running'))
        $eventArgs.Cancel = $true
    } else {
        & $saveCurrentProfile
    }
})

if ($null -ne $savedProfile) {
    & $script:backupCtrls.ApplyState $savedProfile
    if ($null -ne $savedProfile.PSObject.Properties['schedule']) {
        & $script:scheduleCtrls.ApplySchedule $savedProfile.schedule
    }
    if ($null -ne $savedProfile.PSObject.Properties['theme'] -and
        $themes.Contains([string]$savedProfile.theme)) {
        $script:currentTheme = [string]$savedProfile.theme
    }
}
$form.Add_Shown({
    $recent = @(Get-RecentJobLogs $logRoot 1)
    if ($recent.Count -gt 0) {
        $lockFile = Join-Path $recent[0].Dir 'running.lock'
        if (Test-Path -LiteralPath $lockFile -PathType Leaf) {
            Remove-Item -LiteralPath $lockFile -Force -ErrorAction SilentlyContinue
            if ([Windows.Forms.MessageBox]::Show((T 'msg_prev_aborted'), (T 'title_prev_aborted'), 'YesNo', 'Warning') -eq 'Yes') {
                & $navigateTo 'logs' 'logs'
            }
        }
    }
}.GetNewClosure())
& $navigateTo 'dashboard' 'summary'
[void]$form.ShowDialog()
