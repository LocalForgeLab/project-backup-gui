function New-DashboardAndLogViews([string]$LogRoot, [string[]]$ThemeNames,
    [scriptblock]$OnNavigate, [scriptblock]$OnSelectTheme, [scriptblock]$OnFullScreen,
    [scriptblock]$OnExportAll, [scriptblock]$OnImportAll, [scriptblock]$OnResetAll) {

    # 1) 대시보드 - 상태 요약
    $sumPanel = New-Object Windows.Forms.Panel; $sumPanel.Dock = 'Fill'; $sumPanel.Tag = 'card'
    $sumHdr = New-CardHeader (T 'dash_sum_title') (T 'dash_sum_sub')
    $sumBox = New-Object Windows.Forms.TextBox
    $sumBox.Dock = 'Fill'; $sumBox.Multiline = $true; $sumBox.ReadOnly = $true
    $sumBox.ScrollBars = 'Vertical'
    $sumBox.Font = New-Object Drawing.Font('Malgun Gothic', 10)
    $sumBtns = New-Object Windows.Forms.FlowLayoutPanel
    $sumBtns.Dock = 'Bottom'; $sumBtns.AutoSize = $true; $sumBtns.WrapContents = $true; $sumBtns.Tag = 'card'
    $sumBtns.Padding = New-Object Windows.Forms.Padding(0, 6, 0, 0)
    $goSrcBtn = New-NavButton (T 'btn_set_sources') 124 30
    $goDrvBtn = New-NavButton (T 'btn_set_drive') 124 30; $goDrvBtn.Tag = 'primary'
    $exportAllBtn = New-NavButton (T 'btn_export_all') 116 30
    $importAllBtn = New-NavButton (T 'btn_import_all') 116 30
    $resetAllBtn = New-NavButton (T 'btn_reset_all') 108 30
    $sumBtns.Controls.AddRange(@($goSrcBtn, $goDrvBtn, $exportAllBtn, $importAllBtn, $resetAllBtn))
    $sumPanel.Controls.AddRange(@($sumBox, $sumBtns, $sumHdr))

    $goSrcBtn.Add_Click({ & $OnNavigate 'backup' 'sources' }.GetNewClosure())
    $goDrvBtn.Add_Click({ & $OnNavigate 'backup' 'drive' }.GetNewClosure())
    $exportAllBtn.Add_Click({ & $OnExportAll }.GetNewClosure())
    $importAllBtn.Add_Click({ & $OnImportAll }.GetNewClosure())
    $resetAllBtn.Add_Click({ & $OnResetAll }.GetNewClosure())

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
        $b = New-NavButton (Get-ThemeDisplayName $captured) 120 34
        $b.Add_Click({ & $OnSelectTheme $captured }.GetNewClosure())
        [void]$tRow.Controls.Add($b)
        $themeButtons += @{ Key = $captured; Btn = $b }
    }
    $fsBtn = New-NavButton (T 'btn_fullscreen') 210 36
    $fsBtn.Add_Click({ & $OnFullScreen }.GetNewClosure())
    $thmBody.Controls.AddRange(@($tLbl, $tRow, $fsBtn))
    $thmPanel.Controls.AddRange(@($thmBody, $thmHdr))

    # 3) 로그 - 진행 상황 & 최근 실행 이력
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

    $logBtns = New-Object Windows.Forms.FlowLayoutPanel
    $logBtns.Dock = 'Bottom'; $logBtns.AutoSize = $true; $logBtns.WrapContents = $true; $logBtns.Tag = 'card'
    $logBtns.Padding = New-Object Windows.Forms.Padding(0, 6, 0, 0)
    $refreshBtn = New-NavButton (T 'btn_refresh_hist') 124 30
    $openFileBtn = New-NavButton (T 'btn_open_log_file') 124 30
    $openLogBtn = New-NavButton (T 'btn_open_log_dir') 124 30
    $exportLogBtn = New-NavButton (T 'btn_export_log') 124 30
    $logBtns.Controls.AddRange(@($refreshBtn, $openFileBtn, $openLogBtn, $exportLogBtn))
    $logPanel.Controls.AddRange(@($logSplit, $logBtns, $progBar, $logHdr))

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
    }.GetNewClosure()

    $openSelectedLog = {
        $dir = & $getSelectedLogDir
        $txt = ''
        if ($dir) {
            $txt = Read-SharedLogText @(
                (Join-Path $dir 'status.log'),
                (Join-Path $dir 'output.log'),
                (Join-Path $dir 'error.log')
            )
        }
        if ([string]::IsNullOrWhiteSpace($txt)) { $txt = $logBox.Text }
        if ([string]::IsNullOrWhiteSpace($txt)) {
            [void][Windows.Forms.MessageBox]::Show((T 'log_no_content'), (T 'msg_info'))
            return
        }
        $targetFile = if ($dir -and (Test-Path -LiteralPath $dir -PathType Container)) {
            Join-Path $dir 'view_log.txt'
        } else {
            Join-Path $env:TEMP 'backup_view_log.txt'
        }
        [IO.File]::WriteAllText($targetFile, $txt, (New-Object Text.UTF8Encoding($true)))
        Start-Process notepad.exe -ArgumentList "`"$targetFile`""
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

    $refreshBtn.Add_Click($refreshHistory)
    $openFileBtn.Add_Click($openSelectedLog)
    $openLogBtn.Add_Click({
        $dir = & $getSelectedLogDir
        $target = if ($dir -and (Test-Path -LiteralPath $dir -PathType Container)) { $dir } else { $LogRoot }
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        Start-Process explorer.exe -ArgumentList "`"$target`""
    }.GetNewClosure())
    $exportLogBtn.Add_Click({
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
    }.GetNewClosure())

    $applyLanguage = {
        Set-CardHeaderText $sumHdr (T 'dash_sum_title') (T 'dash_sum_sub')
        $goSrcBtn.Text = T 'btn_set_sources'
        $goDrvBtn.Text = T 'btn_set_drive'
        $exportAllBtn.Text = T 'btn_export_all'
        $importAllBtn.Text = T 'btn_import_all'
        $resetAllBtn.Text = T 'btn_reset_all'
        Set-CardHeaderText $thmHdr (T 'theme_hdr_title') (T 'theme_hdr_sub')
        $tLbl.Text = T 'theme_select_lbl'
        foreach ($tb in $themeButtons) { $tb.Btn.Text = Get-ThemeDisplayName $tb.Key }
        $fsBtn.Text = T 'btn_fullscreen'
        Set-CardHeaderText $logHdr (T 'log_hdr_title') (T 'log_hdr_sub' @($LogRoot))
        $refreshBtn.Text = T 'btn_refresh_hist'
        $openFileBtn.Text = T 'btn_open_log_file'
        $openLogBtn.Text = T 'btn_open_log_dir'
        $exportLogBtn.Text = T 'btn_export_log'
        & $refreshHistory
    }.GetNewClosure()

    return @{
        Views             = @{ summary = $sumPanel; theme = $thmPanel; logs = $logPanel }
        SummaryBox        = $sumBox
        LogBox            = $logBox
        ProgressBar       = $progBar
        GetSelectedLogDir = $getSelectedLogDir
        RefreshHistory    = $refreshHistory
        ApplyLanguage     = $applyLanguage
    }
}
