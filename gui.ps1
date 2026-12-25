Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()
$ErrorActionPreference = 'Stop'

function Invoke-SafeCallback([string]$Name, [scriptblock]$Callback, [object[]]$Arguments = @()) {
    if ($null -eq $Callback) {
        $detail = "Callback not initialized: $Name"
        try {
            $logRoot = Get-DefaultLogRoot
            $logPath = Join-Path $logRoot 'startup_errors.log'
            New-Item -ItemType Directory -Path (Split-Path -Parent $logPath) -Force | Out-Null
            Add-Content -LiteralPath $logPath -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz') $detail" -Encoding UTF8
        } catch {}
        [void][Windows.Forms.MessageBox]::Show($detail, 'GUI callback error')
        return
    }

    try {
        if ($Arguments.Count -gt 0) {
            & $Callback @Arguments
        } else {
            & $Callback
        }
    } catch {
        $detail = "$Name`: $($_.Exception.Message)"
        try {
            $logPath = Join-Path $PSScriptRoot 'logs\startup_errors.log'
            New-Item -ItemType Directory -Path (Split-Path -Parent $logPath) -Force | Out-Null
            $entry = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz')`r`n$($_ | Format-List * -Force | Out-String)`r`n"
            Add-Content -LiteralPath $logPath -Value $entry -Encoding UTF8
        } catch {}
        [void][Windows.Forms.MessageBox]::Show($detail, 'GUI callback error')
    }
}

. (Join-Path $PSScriptRoot 'i18n_data.ps1')
. (Join-Path $PSScriptRoot 'i18n.ps1')
. (Join-Path $PSScriptRoot 'log.ps1')
. (Join-Path $PSScriptRoot 'atomic_io.ps1')
. (Join-Path $PSScriptRoot 'profile_store.ps1')
. (Join-Path $PSScriptRoot 'ribbon_icons.ps1')
. (Join-Path $PSScriptRoot 'hover_help.ps1')
. (Join-Path $PSScriptRoot 'theme.ps1')
. (Join-Path $PSScriptRoot 'nav_layout.ps1')
. (Join-Path $PSScriptRoot 'list_helpers.ps1')
. (Join-Path $PSScriptRoot 'backup_views.ps1')
. (Join-Path $PSScriptRoot 'schedule_view.ps1')
. (Join-Path $PSScriptRoot 'restore_views.ps1')
. (Join-Path $PSScriptRoot 'dashboard_views.ps1')
. (Join-Path $PSScriptRoot 'help_dialog.ps1')

$profilePath = Join-Path $PSScriptRoot 'backup_profile.json'
$savedProfile = Load-BackupProfile $profilePath
$configuredLogRoot = if ($null -ne $savedProfile -and $savedProfile.PSObject.Properties['logRoot']) {
    [string]$savedProfile.logRoot
} else { $null }
$logRoot = Resolve-LogRoot $configuredLogRoot (Join-Path $PSScriptRoot 'logs')
$script:logRoot = $logRoot
if ($null -ne $savedProfile -and $null -ne $savedProfile.PSObject.Properties['language'] -and $savedProfile.language) {
    Set-UiLanguage ([string]$savedProfile.language)
}

$script:AppVersion = '0.5.0'
$form = New-Object Windows.Forms.Form
$form.Text = (T 'app_title') + " v$script:AppVersion"
$form.Size = New-Object Drawing.Size(1024, 768)
$form.MinimumSize = New-Object Drawing.Size(1024, 768)
$form.StartPosition = 'CenterScreen'
$form.KeyPreview = $true
$form.Font = New-Object Drawing.Font('Malgun Gothic', 9)

$shell = Initialize-NavShell $form
$themes = Get-DarkThemes
$script:currentTheme = '다크'
Set-HoverHintLabel $shell.HintLabel { $themes[$script:currentTheme] }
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

$script:suppressProfileSave = $false
$script:lastSaveError = ''

$saveCurrentProfile = {
    if ($null -eq $script:backupCtrls) { return $true }
    if ($script:suppressProfileSave) { return $true }
    try {
        $data = & $script:backupCtrls.ExportState
        $data.theme = $script:currentTheme
        $data.language = Get-UiLanguage
        $data.logRoot = $script:logRoot
        if ($script:scheduleCtrls) { $data.schedule = & $script:scheduleCtrls.ExportSchedule }
        Save-BackupProfile $profilePath $data
        $script:lastSaveError = ''
        return $true
    } catch {
        $script:lastSaveError = $_.Exception.Message
        try {
            $errLog = Join-Path $script:logRoot 'startup_errors.log'
            New-Item -ItemType Directory -Path (Split-Path -Parent $errLog) -Force | Out-Null
            Add-Content -LiteralPath $errLog -Value "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz') Profile save failed: $($_.Exception.Message)" -Encoding UTF8
        } catch {}
        return $false
    }
}

$exportAllSettings = {
    Export-FullSettingsDialog $form $script:backupCtrls $script:scheduleCtrls $script:currentTheme
}

$importAllSettings = {
    $script:suppressProfileSave = $true
    try {
        Import-FullSettingsDialog $form $script:backupCtrls $script:scheduleCtrls $themes $selectTheme $selectLanguage $updateSummary
    } finally {
        $script:suppressProfileSave = $false
    }
    [void](& $saveCurrentProfile)
}

$resetAllSettings = {
    $script:suppressProfileSave = $true
    try {
        Reset-AllSettings $form $profilePath $script:backupCtrls $script:scheduleCtrls $selectTheme $selectLanguage $updateSummary
    } finally {
        $script:suppressProfileSave = $false
    }
    [void](& $saveCurrentProfile)
}

$selectTheme = {
    param([string]$Name)
    if ($themes.Contains($Name)) {
        $script:currentTheme = $Name
        Apply-ControlTheme $form $themes[$Name]
        if ($script:dashCtrls -and $script:dashCtrls.PSObject.Properties['RefreshThemeSelection']) {
            & $script:dashCtrls.RefreshThemeSelection $Name $themes[$Name]
        }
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
    $recent = @(Get-RecentJobLogs $script:logRoot 1)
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
    & $updateSleepGuardDisplay
}

$script:backupCtrls = New-BackupViews $form { param($cfg) Start-JobProcess $cfg } $updateSummary {
    param($ctrl) Apply-ControlTheme $ctrl $themes[$script:currentTheme]
}
$script:scheduleCtrls = New-ScheduleView $script:backupCtrls.ExportState $saveCurrentProfile
$script:restoreCtrls = New-RestoreViews $form { param($cfg) Start-JobProcess $cfg }
$script:helpCtrls = New-HelpView
$selectLogRoot = {
    param([string]$NewRoot)
    $NewRoot = [string]$NewRoot
    if ([string]::IsNullOrWhiteSpace($NewRoot)) { return }
    New-Item -ItemType Directory -Path $NewRoot -Force | Out-Null
    $logRoot = $NewRoot
    $script:logRoot = $NewRoot
    & $script:dashCtrls.SetLogRoot $NewRoot
    & $saveCurrentProfile
}
$script:dashCtrls = New-DashboardAndLogViews $logRoot @($themes.Keys) `
    { param($m, $s) & $navigateTo $m $s } $selectTheme { param($code) & $selectLanguage $code } `
    $exportAllSettings $importAllSettings $resetAllSettings $selectLogRoot

$subDefs = @{
    dashboard = @(
        @{ Key = 'summary'; TextKey = 'sub_summary'; Icon = 'summary'; Hint = 'hint_summary'; Width = 96; View = $script:dashCtrls.Views.summary }
    )
    backup = @(
        @{ Key = 'sources';  TextKey = 'sub_sources';  Icon = 'sources';  Hint = 'hint_set_sources'; Width = 116; View = $script:backupCtrls.Views.sources },
        @{ Key = 'excludes'; TextKey = 'sub_excludes'; Icon = 'excludes'; Hint = 'hint_tab_backup';  Width = 96;  View = $script:backupCtrls.Views.excludes },
        @{ Key = 'drive';    TextKey = 'sub_drive';    Icon = 'drive';    Hint = 'hint_set_drive';   Width = 108; View = $script:backupCtrls.Views.drive }
    )
    schedule = @(
        @{ Key = 'settings'; TextKey = 'sub_schedule'; Icon = 'schedule'; Hint = 'hint_sched_chk'; Width = 108; View = $script:scheduleCtrls.Panel }
    )
    theme = @(
        @{ Key = 'settings'; TextKey = 'sub_theme'; Icon = 'theme'; Hint = 'hint_theme_view'; Width = 116; View = $script:dashCtrls.Views.theme }
    )
    language = @(
        @{ Key = 'settings'; TextKey = 'nav_language'; Icon = 'language'; Hint = 'hint_lang'; Width = 116; View = $script:dashCtrls.Views.language }
    )
    help = @(
        @{ Key = 'guide'; TextKey = 'nav_help'; Icon = 'help'; Hint = 'hint_help'; Width = 116; View = $script:helpCtrls.Panel }
    )
    restore = @(
        @{ Key = 'folder';  TextKey = 'sub_restore_folder'; Icon = 'restore'; Hint = 'hint_restore_view'; Width = 120; View = $script:restoreCtrls.Views.folder },
        @{ Key = 'install'; TextKey = 'sub_install';        Icon = 'install'; Hint = 'hint_install_view'; Width = 128; View = $script:restoreCtrls.Views.install }
    )
    logs = @(
        @{ Key = 'logs'; TextKey = 'sub_logs'; Icon = 'logs'; Hint = 'hint_logs_view'; Width = 116; View = $script:dashCtrls.Views.logs }
    )
}

$script:subStartBtn = $null
$script:ribbonRestoreBtn = $null
$script:ribbonInstallBtn = $null
$script:jobRunning = $false

$selectLanguage = {
    param([string]$Code)
    Set-UiLanguage $Code
    $form.Text = (T 'app_title') + " v$script:AppVersion"
    $shell.MainButtons['dashboard'].Text = T 'nav_dashboard'
    $shell.MainButtons['backup'].Text = T 'nav_backup'
    $shell.MainButtons['schedule'].Text = T 'sub_schedule'
    $shell.MainButtons['theme'].Text = T 'nav_theme'
    $shell.MainButtons['language'].Text = 'Language'
    $shell.MainButtons['help'].Text = 'Help'
    $shell.MainButtons['restore'].Text = T 'nav_restore'
    $shell.MainButtons['logs'].Text = T 'nav_logs'
    if (-not $script:jobRunning) {
        $shell.StatusLabel.Text = T 'status_ready'
    }
    & $script:dashCtrls.ApplyLanguage
    & $script:backupCtrls.ApplyLanguage
    & $script:restoreCtrls.ApplyLanguage
    & $script:scheduleCtrls.ApplyLanguage
    & $script:helpCtrls.ApplyLanguage
    & $navigateTo $script:activeMain $script:activeSub
    & $saveCurrentProfile
}

$navigateTo = {
    param([string]$MainKey, [string]$SubKey = '')
    $backupCtrls = $script:backupCtrls
    $scheduleCtrls = $script:scheduleCtrls
    $restoreCtrls = $script:restoreCtrls
    $dashCtrls = $script:dashCtrls
    $script:activeMain = $MainKey
    $defs = $subDefs[$MainKey]
    if (-not $SubKey -or -not ($defs | Where-Object { $_.Key -eq $SubKey })) {
        $SubKey = $defs[0].Key
    }
    $script:activeSub = $SubKey

    foreach ($k in $shell.MainButtons.Keys) {
        $shell.MainButtons[$k].Tag = if ($k -eq $MainKey) { 'ribbon_tab_active' } else { 'ribbon_tab' }
    }
    Set-ActiveRibbonTab $shell.MainButtons[$MainKey]
    $shell.SubBar.Controls.Clear()
    $script:subStartBtn = $null
    $script:ribbonRestoreBtn = $null
    $script:ribbonInstallBtn = $null
    $targetView = $null
    $actionBtns = @()
    foreach ($def in $defs) {
        $w = if ($def.Width) { [int]$def.Width } else { 88 }
        $subBtn = New-RibbonActionButton (T $def.TextKey) $w $def.Icon
        if ($def.Key -eq $SubKey) {
            $subBtn.Tag = 'ribbon_action_active'
            $targetView = $def.View
        }
        $m = $MainKey; $s = $def.Key
        $subBtn.Add_Click({ Invoke-SafeCallback 'navigation.sub' $navigateTo @($m, $s) }.GetNewClosure())
        if ($def.Hint) { Register-HoverHelp $subBtn $def.Hint }
        $actionBtns += $subBtn
    }
    $mainGroupTitle = if ($MainKey -eq 'schedule') { T 'sub_schedule' } else { T ("nav_$MainKey") }
    [void]$shell.SubBar.Controls.Add((New-RibbonGroup $mainGroupTitle $actionBtns))

    if ($MainKey -eq 'dashboard') {
        [void]$shell.SubBar.Controls.Add((New-RibbonSeparator))
        $b1 = New-RibbonActionButton (T 'btn_set_sources') 92 'sources'
        $b1.Add_Click({ Invoke-SafeCallback 'dash.src' $navigateTo @('backup', 'sources') }.GetNewClosure())
        Register-HoverHelp $b1 'hint_set_sources'
        $b2 = New-RibbonActionButton (T 'btn_set_drive') 84 'drive'
        $b2.Add_Click({ Invoke-SafeCallback 'dash.drv' $navigateTo @('backup', 'drive') }.GetNewClosure())
        Register-HoverHelp $b2 'hint_set_drive'
        $b3 = New-RibbonActionButton (T 'btn_export_all') 84 'export'
        $b3.Add_Click({ Invoke-SafeCallback 'dash.exp' $exportAllSettings }.GetNewClosure())
        Register-HoverHelp $b3 'hint_export_all'
        $b4 = New-RibbonActionButton (T 'btn_import_all') 84 'load'
        $b4.Add_Click({ Invoke-SafeCallback 'dash.imp' $importAllSettings }.GetNewClosure())
        Register-HoverHelp $b4 'hint_import_all'
        $b5 = New-RibbonActionButton (T 'btn_reset_all') 80 'reset'
        $b5.Add_Click({ Invoke-SafeCallback 'dash.rst' $resetAllSettings }.GetNewClosure())
        Register-HoverHelp $b5 'hint_reset_all' $true
        [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T 'btn_save_cfg') @($b1, $b2, $b3, $b4, $b5)))
    } elseif ($MainKey -eq 'backup') {
        $ctxBtns = @()
        if ($SubKey -eq 'sources') {
            $ba = New-RibbonActionButton (T 'btn_add_folder') 74 'add'
            $ba.Add_Click({ Invoke-SafeCallback 'bak.addsrc' $backupCtrls.Actions.AddSource }.GetNewClosure())
            Register-HoverHelp $ba 'hint_add_folder'
            $bd = New-RibbonActionButton (T 'btn_del_sel') 74 'delete'
            $bd.Add_Click({ Invoke-SafeCallback 'bak.delsrc' $backupCtrls.Actions.DelSource }.GetNewClosure())
            Register-HoverHelp $bd 'hint_del_sel' $true
            $isInc = & $backupCtrls.IsIncremental
            $bf = New-RibbonActionButton (T 'btn_mode_full') 74 'full'
            if (-not $isInc) { $bf.Tag = 'ribbon_action_active' }
            $bf.Add_Click({ Invoke-SafeCallback 'bak.full' $backupCtrls.Actions.SetFull; & $navigateTo 'backup' 'sources' }.GetNewClosure())
            Register-HoverHelp $bf 'hint_mode_full'
            $bi = New-RibbonActionButton (T 'btn_mode_inc') 74 'refresh'
            if ($isInc) { $bi.Tag = 'ribbon_action_active' }
            $bi.Add_Click({ Invoke-SafeCallback 'bak.inc' $backupCtrls.Actions.SetInc; & $navigateTo 'backup' 'sources' }.GetNewClosure())
            Register-HoverHelp $bi 'hint_mode_inc'
            $ctxBtns = @($ba, $bd, $bf, $bi)
        } elseif ($SubKey -eq 'excludes') {
            $bs = New-RibbonActionButton (T 'btn_save_cfg') 80 'save'
            $bs.Add_Click({ Invoke-SafeCallback 'bak.save' $backupCtrls.Actions.SaveCfg }.GetNewClosure())
            Register-HoverHelp $bs 'hint_save_cfg'
            $bl = New-RibbonActionButton (T 'btn_load_cfg') 80 'load'
            $bl.Add_Click({ Invoke-SafeCallback 'bak.load' $backupCtrls.Actions.LoadCfg }.GetNewClosure())
            Register-HoverHelp $bl 'hint_load_cfg'
            $ctxBtns = @($bs, $bl)
        } elseif ($SubKey -eq 'drive') {
            $ba = New-RibbonActionButton (T 'btn_add_drive') 88 'add'
            $ba.Add_Click({ Invoke-SafeCallback 'bak.adddst' $backupCtrls.Actions.AddDest }.GetNewClosure())
            Register-HoverHelp $ba 'hint_add_drive'
            $bd = New-RibbonActionButton (T 'btn_del_sel') 78 'delete'
            $bd.Add_Click({ Invoke-SafeCallback 'bak.deldst' $backupCtrls.Actions.DelDest }.GetNewClosure())
            Register-HoverHelp $bd 'hint_del_sel' $true
            $ctxBtns = @($ba, $bd)
        }
        if ($ctxBtns.Count -gt 0) {
            [void]$shell.SubBar.Controls.Add((New-RibbonSeparator))
            [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T $defs[0].TextKey) $ctxBtns))
        }
        [void]$shell.SubBar.Controls.Add((New-RibbonSeparator))
        $btnText = if ($script:jobRunning) { (T 'btn_stop_backup').TrimStart('■ ') } else { (T 'btn_start_backup').TrimStart('▶ ') }
        $btnIcon = if ($script:jobRunning) { 'stop' } else { 'start' }
        $startBtn = New-RibbonActionButton $btnText 96 $btnIcon
        $startBtn.Tag = 'primary'
        $startBtn.Font = New-Object Drawing.Font('Malgun Gothic', 8.5, [Drawing.FontStyle]::Bold)
        $startBtn.Add_Click({
            if ($script:jobRunning) {
                if ($script:jobDir -and ([Windows.Forms.MessageBox]::Show(
                    (T 'msg_stop_confirm'), (T 'title_stop_confirm'), 'YesNo', 'Warning') -eq 'Yes')) {
                    [IO.File]::WriteAllText((Join-Path $script:jobDir 'stop.flag'), 'stop')
                    if ($script:subStartBtn) { $script:subStartBtn.Enabled = $false }
                }
            } else {
                Invoke-SafeCallback 'backup.start' $backupCtrls.StartBackup
            }
        }.GetNewClosure())
        if ($script:jobRunning) { Register-HoverHelp $startBtn 'hint_stop_backup' $true }
        else { Register-HoverHelp $startBtn 'hint_start_backup' }
        [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T 'nav_backup') @($startBtn)))
        $script:subStartBtn = $startBtn
    } elseif ($MainKey -eq 'schedule') {
        [void]$shell.SubBar.Controls.Add((New-RibbonSeparator))
        $br = New-RibbonActionButton (T 'btn_sched_reg') 96 'save'
        $br.Add_Click({ Invoke-SafeCallback 'sch.reg' $scheduleCtrls.Actions.Register }.GetNewClosure())
        Register-HoverHelp $br 'hint_sched_reg'
        $bd = New-RibbonActionButton (T 'btn_sched_del') 78 'delete'
        $bd.Add_Click({ Invoke-SafeCallback 'sch.del' $scheduleCtrls.Actions.Delete }.GetNewClosure())
        Register-HoverHelp $bd 'hint_sched_del' $true
        $bc = New-RibbonActionButton (T 'btn_sched_chk') 88 'refresh'
        $bc.Add_Click({ Invoke-SafeCallback 'sch.chk' $scheduleCtrls.Actions.Refresh }.GetNewClosure())
        Register-HoverHelp $bc 'hint_sched_chk'
        [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T 'sub_schedule') @($br, $bd, $bc)))
    } elseif ($MainKey -eq 'restore') {
        [void]$shell.SubBar.Controls.Add((New-RibbonSeparator))
        if ($SubKey -eq 'folder') {
            $rb = New-RibbonActionButton ((T 'btn_start_restore').TrimStart('▶ ')) 104 'start'
            $rb.Tag = 'primary'; $rb.Enabled = (-not $script:jobRunning)
            $rb.Font = New-Object Drawing.Font('Malgun Gothic', 8.5, [Drawing.FontStyle]::Bold)
            $rb.Add_Click({ Invoke-SafeCallback 'res.start' $restoreCtrls.Actions.StartRestore }.GetNewClosure())
            Register-HoverHelp $rb 'hint_start_restore'
            [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T 'nav_restore') @($rb)))
            $script:ribbonRestoreBtn = $rb
        } else {
            $sa = New-RibbonActionButton (T 'btn_sel_all') 80 'check'
            $sa.Add_Click({ Invoke-SafeCallback 'inst.all' $restoreCtrls.Actions.SelectAll }.GetNewClosure())
            Register-HoverHelp $sa 'hint_sel_all'
            $sn = New-RibbonActionButton (T 'btn_sel_none') 80 'delete'
            $sn.Add_Click({ Invoke-SafeCallback 'inst.none' $restoreCtrls.Actions.SelectNone }.GetNewClosure())
            Register-HoverHelp $sn 'hint_sel_none'
            $ib = New-RibbonActionButton ((T 'btn_start_install').TrimStart('▶ ')) 112 'install'
            $ib.Tag = 'primary'; $ib.Enabled = (-not $script:jobRunning)
            $ib.Font = New-Object Drawing.Font('Malgun Gothic', 8.5, [Drawing.FontStyle]::Bold)
            $ib.Add_Click({ Invoke-SafeCallback 'inst.start' $restoreCtrls.Actions.StartInstall }.GetNewClosure())
            Register-HoverHelp $ib 'hint_start_install'
            [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T 'nav_restore') @($sa, $sn, $ib)))
            $script:ribbonInstallBtn = $ib
        }
    } elseif ($MainKey -eq 'logs') {
        [void]$shell.SubBar.Controls.Add((New-RibbonSeparator))
        $lr = New-RibbonActionButton (T 'btn_refresh_hist') 88 'refresh'
        $lr.Add_Click({ Invoke-SafeCallback 'log.ref' $dashCtrls.LogActions.Refresh }.GetNewClosure())
        Register-HoverHelp $lr 'hint_refresh_hist'
        $lo = New-RibbonActionButton (T 'btn_open_log_file') 88 'logs'
        $lo.Add_Click({ Invoke-SafeCallback 'log.file' $dashCtrls.LogActions.OpenFile }.GetNewClosure())
        Register-HoverHelp $lo 'hint_open_log_file'
        $ld = New-RibbonActionButton (T 'btn_open_log_dir') 88 'folder_open'
        $ld.Add_Click({ Invoke-SafeCallback 'log.dir' $dashCtrls.LogActions.OpenDir }.GetNewClosure())
        Register-HoverHelp $ld 'hint_open_log_dir'
        $le = New-RibbonActionButton (T 'btn_export_log') 88 'export'
        $le.Add_Click({ Invoke-SafeCallback 'log.exp' $dashCtrls.LogActions.Export }.GetNewClosure())
        Register-HoverHelp $le 'hint_export_log'
        $lp = New-RibbonActionButton (T 'btn_select_log_root') 88 'sources'
        $lp.Add_Click({ Invoke-SafeCallback 'log.root' $dashCtrls.LogActions.SelectRoot }.GetNewClosure())
        Register-HoverHelp $lp 'hint_select_log_root'
        [void]$shell.SubBar.Controls.Add((New-RibbonGroup (T 'nav_logs') @($lr, $lo, $ld, $le, $lp)))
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
    $hintKey = if ($k -eq 'schedule') {
        'hint_sched_chk'
    } elseif ($k -eq 'theme') {
        'hint_theme'
    } elseif ($k -eq 'language') {
        'hint_lang'
    } elseif ($k -eq 'help') {
        'hint_help'
    } else {
        "hint_tab_$k"
    }
    Register-HoverHelp $shell.MainButtons[$k] $hintKey
}
Register-HoverHelp $shell.FullScreenButton 'hint_fs'

$shell.FullScreenButton.Add_Click({ & $toggleFullScreen }.GetNewClosure())

$form.Add_KeyDown({
    param($sender, $e)
    if ($e.KeyCode -eq 'F11') {
        $e.Handled = $true; & $toggleFullScreen
    } elseif ($e.KeyCode -eq 'Escape' -and $script:isFullScreen) {
        $e.Handled = $true; & $toggleFullScreen
    }
})

$updateSleepGuardDisplay = {
    if ($null -eq $script:dashCtrls -or $null -eq $script:dashCtrls.SleepStatusLabel) { return }
    $state = 'normal'
    if ($script:jobRunning -and $script:runningJobAction -eq 'backup') {
        $state = 'pending'
        if ($script:jobDir) {
            $stateRaw = (Read-SharedLogText @((Join-Path $script:jobDir 'sleep_guard.status'))).Trim().ToLowerInvariant()
            if ($stateRaw) { $state = $stateRaw }
        }
    } elseif (-not $script:jobRunning -and $script:runningJobAction -eq 'backup' -and $script:jobDir) {
        $stateRaw = (Read-SharedLogText @((Join-Path $script:jobDir 'sleep_guard.status'))).Trim().ToLowerInvariant()
        if ($stateRaw -eq 'unavailable' -or $stateRaw -eq 'restore_failed') {
            $state = $stateRaw
        }
    }
    $stateKey = switch ($state) {
        'enabled' { 'sum_sleep_active' }
        'unavailable' { 'sum_sleep_failed' }
        'restore_failed' { 'sum_sleep_restore_failed' }
        'pending' { 'sum_sleep_pending' }
        default { 'sum_sleep_normal' }
    }
    $script:dashCtrls.SleepStatusLabel.Text = T 'sum_sleep_hdr' @((T $stateKey))
}

$script:process = $null; $script:stdoutPath = $null
$script:stderrPath = $null; $script:jobDir = $null; $script:logReadErrorShown = $false
$script:runningJobAction = $null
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
        $script:subStartBtn.Text = if ($Enabled) {
            (T 'btn_start_backup').TrimStart('▶ ')
        } else {
            (T 'btn_stop_backup').TrimStart('■ ')
        }
        $script:subStartBtn.AccessibleDescription = if ($Enabled) { 'start' } else { 'stop' }
        Apply-ControlTheme $script:subStartBtn $themes[$script:currentTheme]
        $script:subStartBtn.Enabled = $true
    }
    if ($script:ribbonRestoreBtn) { $script:ribbonRestoreBtn.Enabled = $Enabled }
    if ($script:ribbonInstallBtn) { $script:ribbonInstallBtn.Enabled = $Enabled }
}

function Format-BackupBytePair([long]$CopiedBytes, [long]$TotalBytes) {
    $culture = [Globalization.CultureInfo]::InvariantCulture
    if ($TotalBytes -ge 1GB) {
        return [string]::Format($culture, '{0:N1} / {1:N1} GB', ($CopiedBytes / 1GB), ($TotalBytes / 1GB))
    } elseif ($TotalBytes -ge 1MB) {
        return [string]::Format($culture, '{0:N1} / {1:N1} MB', ($CopiedBytes / 1MB), ($TotalBytes / 1MB))
    } elseif ($TotalBytes -ge 1KB) {
        return [string]::Format($culture, '{0:N1} / {1:N1} KB', ($CopiedBytes / 1KB), ($TotalBytes / 1KB))
    }
    return "$CopiedBytes / $TotalBytes B"
}

function Format-BackupDuration([int]$Seconds) {
    $Seconds = [Math]::Max(0, $Seconds)
    $hours = [Math]::Floor($Seconds / 3600)
    $minutes = [Math]::Floor(($Seconds % 3600) / 60)
    if ($hours -gt 0) { return (T 'duration_hours_minutes' @($hours, $minutes)) }
    if ($minutes -gt 0) { return (T 'duration_minutes' @($minutes)) }
    return (T 'duration_less_minute')
}

function Update-BackupStatusDetail([int]$FallbackPercent) {
    $detailPath = Join-Path $script:jobDir 'progress_detail.json'
    if (-not (Test-Path -LiteralPath $detailPath -PathType Leaf)) { return $false }
    try {
        $raw = Read-SharedLogText @($detailPath)
        if ([string]::IsNullOrWhiteSpace($raw)) { return $false }
        $detail = $raw | ConvertFrom-Json
        $pct = [Math]::Max(0, [Math]::Min(100, [int]$detail.percent))
        $copied = [Math]::Max(0, [long]$detail.copiedBytes)
        $total = [Math]::Max(0, [long]$detail.totalBytes)
        $elapsed = [Math]::Max(0, [int]$detail.elapsedSeconds)
        $remaining = 0
        if ($pct -gt 0 -and $pct -lt 100) {
            $remaining = [int][Math]::Ceiling(($elapsed * (100 - $pct)) / [double]$pct)
        }
        $byteText = Format-BackupBytePair $copied $total
        $currentPath = [string]$detail.currentPath
        if ([string]::IsNullOrWhiteSpace($currentPath)) { $currentPath = (T 'status_preparing_copy') }
        $shell.StatusLabel.Text = T 'status_backup_detail' @(
            $pct,
            $byteText,
            $currentPath,
            (Format-BackupDuration $elapsed),
            (Format-BackupDuration $remaining)
        )
        return $true
    } catch {
        return $false
    }
}

function Start-JobProcess($Config) {
    $script:jobDir = $null; $script:logReadErrorShown = $false
    try {
        $script:jobDir = New-JobLogDirectory $script:logRoot $Config.action
        $configPath = Join-Path $script:jobDir 'config.json'
        $script:stdoutPath = Join-Path $script:jobDir 'output.log'
        $script:stderrPath = Join-Path $script:jobDir 'error.log'
        $script:runningJobAction = [string]$Config.action
        if ($script:runningJobAction -eq 'backup') {
            [IO.File]::WriteAllText(
                (Join-Path $script:jobDir 'sleep_guard.status'),
                'pending',
                (New-Object Text.UTF8Encoding($false))
            )
        }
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
        & $updateSleepGuardDisplay
        Invoke-SafeCallback 'job.navigate_logs' $navigateTo @('logs', 'logs')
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
            if ($script:runningJobAction -ne 'backup' -or -not (Update-BackupStatusDetail $pct)) {
                $shell.StatusLabel.Text = T 'status_running_pct' @($script:runningActionLabel, $pct)
            }
        }
    }
    if ($script:activeMain -eq 'dashboard' -and $script:activeSub -eq 'summary') {
        try { & $updateSleepGuardDisplay } catch {}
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
        & $updateSleepGuardDisplay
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
    $script:suppressProfileSave = $true
    try {
        & $script:backupCtrls.ApplyState $savedProfile
        if ($null -ne $savedProfile.PSObject.Properties['schedule']) {
            & $script:scheduleCtrls.ApplySchedule $savedProfile.schedule
        }
        if ($null -ne $savedProfile.PSObject.Properties['theme'] -and
            $themes.Contains([string]$savedProfile.theme)) {
            $script:currentTheme = [string]$savedProfile.theme
        }
    } finally {
        $script:suppressProfileSave = $false
    }
}
$form.Add_Shown({
    $recent = @(Get-RecentJobLogs $script:logRoot 1)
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
