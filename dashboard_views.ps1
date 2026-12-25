function New-DashboardAndLogViews([string]$LogRoot, [string[]]$ThemeNames,
    [scriptblock]$OnNavigate, [scriptblock]$OnSelectTheme, [scriptblock]$OnSelectLanguage,
    [scriptblock]$OnExportAll, [scriptblock]$OnImportAll, [scriptblock]$OnResetAll,
    [scriptblock]$OnSelectLogRoot = $null) {

    # 1) 대시보드 - 상태 요약
    $sumPanel = New-Object Windows.Forms.Panel; $sumPanel.Dock = 'Fill'; $sumPanel.Tag = 'card'
    $sumHdr = New-CardHeader (T 'dash_sum_title') (T 'dash_sum_sub')
    $sumBox = New-Object Windows.Forms.TextBox
    $sumBox.Dock = 'Fill'; $sumBox.Multiline = $true; $sumBox.ReadOnly = $true
    $sumBox.ScrollBars = 'Vertical'
    $sumBox.Font = New-Object Drawing.Font('Malgun Gothic', 10)
    $sleepBadge = New-Object Windows.Forms.Label
    $sleepBadge.Dock = 'Bottom'; $sleepBadge.Height = 34; $sleepBadge.Tag = 'card'
    $sleepBadge.AutoSize = $false; $sleepBadge.TextAlign = 'MiddleLeft'
    $sleepBadge.Padding = New-Object Windows.Forms.Padding(8, 4, 8, 4)
    $sleepBadge.Font = New-Object Drawing.Font('Malgun Gothic', 9, [Drawing.FontStyle]::Bold)
    $sumPanel.Controls.AddRange(@($sumBox, $sleepBadge, $sumHdr))

    # 2) 대시보드 - 테마 / 화면
    $thmPanel = New-Object Windows.Forms.Panel; $thmPanel.Dock = 'Fill'; $thmPanel.Tag = 'card'
    $thmHdr = New-CardHeader (T 'theme_hdr_title') (T 'theme_hdr_sub')
    $thmBody = New-Object Windows.Forms.FlowLayoutPanel
    $thmBody.Dock = 'Fill'; $thmBody.FlowDirection = 'TopDown'; $thmBody.Tag = 'card'
    $thmBody.Padding = New-Object Windows.Forms.Padding(0, 12, 0, 0)

    $tLbl = New-Object Windows.Forms.Label; $tLbl.Text = (T 'theme_select_lbl'); $tLbl.AutoSize = $true
    $tRow = New-Object Windows.Forms.FlowLayoutPanel; $tRow.AutoSize = $true; $tRow.Tag = 'card'
    $tRow.WrapContents = $true; $tRow.Margin = New-Object Windows.Forms.Padding(0, 6, 0, 14)
    $themeButtons = @()
    foreach ($tName in $ThemeNames) {
        $captured = $tName
        $b = New-NavButton (Get-ThemeDisplayName $captured) 166 58
        $b.Font = New-Object Drawing.Font('Malgun Gothic', 10, [Drawing.FontStyle]::Bold)
        $b.Margin = New-Object Windows.Forms.Padding(8)
        $b.Tag = if ($captured -eq $script:currentTheme) { 'active' } else { 'normal' }
        $b.Add_Click({
            foreach ($entry in $themeButtons) {
                $entry.Btn.Tag = if ($entry.Key -eq $captured) { 'active' } else { 'normal' }
            }
            & $OnSelectTheme $captured
        }.GetNewClosure())
        [void]$tRow.Controls.Add($b)
        $themeButtons += @{ Key = $captured; Btn = $b }
    }
    $thmBody.Controls.AddRange(@($tLbl, $tRow))
    $thmPanel.Controls.AddRange(@($thmBody, $thmHdr))

    # 3) 언어 선택
    $langPanel = New-Object Windows.Forms.Panel; $langPanel.Dock = 'Fill'; $langPanel.Tag = 'card'
    $langHdr = New-CardHeader (T 'nav_language') (T 'hint_lang')
    $langTiles = New-Object Windows.Forms.FlowLayoutPanel
    $langTiles.Dock = 'Fill'; $langTiles.WrapContents = $true; $langTiles.AutoScroll = $true
    $langTiles.Padding = New-Object Windows.Forms.Padding(8, 16, 8, 8)
    $langTiles.Margin = New-Object Windows.Forms.Padding(0)
    $langTiles.Tag = 'card'
    $languageButtons = @()
    foreach ($langItem in (Get-SupportedLanguages)) {
        $code = $langItem.Code
        $tile = New-NavButton $langItem.Name 166 58
        $tile.Font = New-Object Drawing.Font('Malgun Gothic', 10, [Drawing.FontStyle]::Bold)
        $tile.Margin = New-Object Windows.Forms.Padding(8)
        $tile.Tag = if ($code -eq (Get-UiLanguage)) { 'active' } else { 'normal' }
        $tile.Add_Click({ & $OnSelectLanguage $code }.GetNewClosure())
        [void]$langTiles.Controls.Add($tile)
        $languageButtons += @{ Code = $code; Btn = $tile }
    }
    $langPanel.Controls.AddRange(@($langTiles, $langHdr))

    # 4) 로그 - 진행 상황 & 최근 실행 이력
    $logPanel = New-Object Windows.Forms.Panel; $logPanel.Dock = 'Fill'; $logPanel.Tag = 'card'
    $logHdr = New-CardHeader (T 'log_hdr_title') (T 'log_hdr_sub' @($LogRoot))
    $progBar = New-Object Windows.Forms.ProgressBar
    $progBar.Dock = 'Top'; $progBar.Height = 12; $progBar.Style = 'Blocks'; $progBar.Value = 0

    $logSplit = New-Object Windows.Forms.TableLayoutPanel
    $logSplit.Dock = 'Fill'; $logSplit.ColumnCount = 2; $logSplit.Tag = 'card'
    $logSplit.Padding = New-Object Windows.Forms.Padding(0, 6, 0, 0)
    [void]$logSplit.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 36)))
    [void]$logSplit.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 64)))

    $histBox = New-Object Windows.Forms.ListBox
    $histBox.Dock = 'Fill'; $histBox.IntegralHeight = $false; $histBox.HorizontalScrollbar = $true
    $histBox.Margin = New-Object Windows.Forms.Padding(0, 0, 8, 0)
    $logBox = New-Object Windows.Forms.TextBox
    $logBox.Dock = 'Fill'; $logBox.Multiline = $true; $logBox.ReadOnly = $true; $logBox.ScrollBars = 'Vertical'
    $logSplit.Controls.Add($histBox, 0, 0); $logSplit.Controls.Add($logBox, 1, 0)
    $logPanel.Controls.AddRange(@($logSplit, $progBar, $logHdr))

    $script:histEntries = @()
    $getSelectedLogDir = {
        $idx = $histBox.SelectedIndex
        if ($idx -ge 0 -and $idx -lt $script:histEntries.Count) {
            return $script:histEntries[$idx].Dir
        }
        return $null
    }.GetNewClosure()

    $refreshHistory = {
        $script:histEntries = @(Get-RecentJobLogs $LogRoot 12)
        $histBox.Items.Clear()
        foreach ($e in $script:histEntries) { [void]$histBox.Items.Add($e.Label) }
        if ($histBox.Items.Count -gt 0) {
            $histBox.SelectedIndex = 0
        } else {
            $logBox.Clear()
        }
    }.GetNewClosure()

    $openSelectedLog = {
        $dir = & $getSelectedLogDir
        if (-not $dir -and $histBox.Items.Count -gt 0) {
            $histBox.SelectedIndex = 0
            $dir = & $getSelectedLogDir
        }
        $targetFile = $null
        if ($dir -and (Test-Path -LiteralPath $dir -PathType Container)) {
            foreach ($fileName in @('output.log', 'status.log', 'error.log')) {
                $candidate = Join-Path $dir $fileName
                if ((Test-Path -LiteralPath $candidate -PathType Leaf) -and
                    ((Get-Item -LiteralPath $candidate).Length -gt 0)) {
                    $targetFile = $candidate
                    break
                }
            }
        }
        if (-not $targetFile) {
            [void][Windows.Forms.MessageBox]::Show((T 'log_no_content'), (T 'msg_info'))
            return
        }
        try {
            Start-Process -FilePath $targetFile
        } catch {
            [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, (T 'err_log_io'))
        }
    }.GetNewClosure()

    $histBox.Add_SelectedIndexChanged({
        $dir = & $getSelectedLogDir
        if ($dir) {
            $txt = Read-SharedLogText @(
                (Join-Path $dir 'status.log'),
                (Join-Path $dir 'output.log'),
                (Join-Path $dir 'error.log')
            )
            $logBox.Text = $txt
            $logBox.SelectionStart = $logBox.TextLength
            $logBox.ScrollToCaret()
        }
    }.GetNewClosure())
    $histBox.Add_DoubleClick($openSelectedLog)

    $openLogDirAction = {
        $dir = & $getSelectedLogDir
        $target = if ($dir -and (Test-Path -LiteralPath $dir -PathType Container)) { $dir } else { $LogRoot }
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        Start-Process explorer.exe -ArgumentList "`"$target`""
    }.GetNewClosure()
    $exportLogAction = {
        if ([string]::IsNullOrWhiteSpace($logBox.Text)) {
            $dir = & $getSelectedLogDir
            if (-not $dir -and $histBox.Items.Count -gt 0) {
                $histBox.SelectedIndex = 0
                $dir = & $getSelectedLogDir
            }
            if ($dir) {
                $logBox.Text = Read-SharedLogText @(
                    (Join-Path $dir 'status.log'),
                    (Join-Path $dir 'output.log'),
                    (Join-Path $dir 'error.log')
                )
            }
        }
        if ([string]::IsNullOrWhiteSpace($logBox.Text)) {
            [void][Windows.Forms.MessageBox]::Show((T 'log_no_content'), (T 'msg_info'))
            return
        }
        $d = New-Object Windows.Forms.SaveFileDialog
        $d.Title = T 'dlg_export_log'; $d.Filter = T 'filter_txt'
        $d.FileName = 'backup_log_' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.txt'
        if ($d.ShowDialog() -eq 'OK') {
            [IO.File]::WriteAllText($d.FileName, $logBox.Text, (New-Object Text.UTF8Encoding($true)))
            [void][Windows.Forms.MessageBox]::Show((T 'msg_log_saved' @($d.FileName)), (T 'msg_save_done'))
        }
        $d.Dispose()
    }.GetNewClosure()
    $selectLogRootAction = {
        $d = New-Object Windows.Forms.FolderBrowserDialog
        $d.Description = T 'dlg_pick_log_root'
        if (Test-Path -LiteralPath $LogRoot -PathType Container) { $d.SelectedPath = $LogRoot }
        if ($d.ShowDialog() -eq 'OK' -and $OnSelectLogRoot) {
            & $OnSelectLogRoot $d.SelectedPath
        }
        $d.Dispose()
    }.GetNewClosure()

    $setLogRoot = {
        param([string]$NewRoot)
        if ([string]::IsNullOrWhiteSpace($NewRoot)) { return }
        $LogRoot = $NewRoot
        Set-CardHeaderText $logHdr (T 'log_hdr_title') (T 'log_hdr_sub' @($LogRoot))
        & $refreshHistory
    }.GetNewClosure()

    $applyLanguage = {
        Set-CardHeaderText $sumHdr (T 'dash_sum_title') (T 'dash_sum_sub')
        Set-CardHeaderText $thmHdr (T 'theme_hdr_title') (T 'theme_hdr_sub')
        Set-CardHeaderText $langHdr (T 'nav_language') (T 'hint_lang')
        foreach ($lb in $languageButtons) {
            $lb.Btn.Tag = if ($lb.Code -eq (Get-UiLanguage)) { 'active' } else { 'normal' }
        }
        $tLbl.Text = T 'theme_select_lbl'
        foreach ($tb in $themeButtons) {
            $tb.Btn.Text = Get-ThemeDisplayName $tb.Key
            $tb.Btn.Tag = if ($tb.Key -eq $script:currentTheme) { 'active' } else { 'normal' }
        }
        Set-CardHeaderText $logHdr (T 'log_hdr_title') (T 'log_hdr_sub' @($LogRoot))
        & $refreshHistory
    }.GetNewClosure()

    $refreshThemeSelection = {
        param([string]$SelectedTheme, $Theme)
        foreach ($entry in $themeButtons) {
            $entry.Btn.Tag = if ($entry.Key -eq $SelectedTheme) { 'active' } else { 'normal' }
            if ($Theme) { Apply-ControlTheme $entry.Btn $Theme }
            else { $entry.Btn.Invalidate() }
        }
    }.GetNewClosure()

    return @{
        Views             = @{ summary = $sumPanel; theme = $thmPanel; language = $langPanel; logs = $logPanel }
        SummaryBox        = $sumBox
        SleepStatusLabel  = $sleepBadge
        LogBox            = $logBox
        ProgressBar       = $progBar
        GetSelectedLogDir = $getSelectedLogDir
        RefreshHistory    = $refreshHistory
        SetLogRoot        = $setLogRoot
        ApplyLanguage     = $applyLanguage
        RefreshThemeSelection = $refreshThemeSelection
        LogActions        = @{
            Refresh      = $refreshHistory
            OpenFile     = $openSelectedLog
            OpenDir      = $openLogDirAction
            Export       = $exportLogAction
            SelectRoot   = $selectLogRootAction
        }
    }
}
