function New-DashboardAndLogViews([string]$LogRoot, [string[]]$ThemeNames,
    [scriptblock]$OnNavigate, [scriptblock]$OnSelectTheme, [scriptblock]$OnFullScreen,
    [scriptblock]$OnExportAll, [scriptblock]$OnImportAll, [scriptblock]$OnResetAll,
    [scriptblock]$OnSelectLogRoot = $null) {

    # 1) 대시보드 - 상태 요약
    $sumPanel = New-Object Windows.Forms.Panel; $sumPanel.Dock = 'Fill'; $sumPanel.Tag = 'card'
    $sumHdr = New-CardHeader (T 'dash_sum_title') (T 'dash_sum_sub')
    $sumBox = New-Object Windows.Forms.TextBox
    $sumBox.Dock = 'Fill'; $sumBox.Multiline = $true; $sumBox.ReadOnly = $true
    $sumBox.ScrollBars = 'Vertical'
    $sumBox.Font = New-Object Drawing.Font('Malgun Gothic', 10)
    $sumPanel.Controls.AddRange(@($sumBox, $sumHdr))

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
    }.GetNewClosure()

    $openSelectedLog = {
        $dir = & $getSelectedLogDir
        if (-not $dir -and $histBox.Items.Count -gt 0) {
            $histBox.SelectedIndex = 0
            $dir = & $getSelectedLogDir
        }
        $targetFile = $null
        if ($dir -and (Test-Path -LiteralPath $dir -PathType Container)) {
            foreach ($fileName in @('status.log', 'output.log', 'error.log')) {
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
        $tLbl.Text = T 'theme_select_lbl'
        foreach ($tb in $themeButtons) { $tb.Btn.Text = Get-ThemeDisplayName $tb.Key }
        $fsBtn.Text = T 'btn_fullscreen'
        Set-CardHeaderText $logHdr (T 'log_hdr_title') (T 'log_hdr_sub' @($LogRoot))
        & $refreshHistory
    }.GetNewClosure()

    return @{
        Views             = @{ summary = $sumPanel; theme = $thmPanel; logs = $logPanel }
        SummaryBox        = $sumBox
        LogBox            = $logBox
        ProgressBar       = $progBar
        GetSelectedLogDir = $getSelectedLogDir
        RefreshHistory    = $refreshHistory
        SetLogRoot        = $setLogRoot
        ApplyLanguage     = $applyLanguage
        LogActions        = @{
            Refresh      = $refreshHistory
            OpenFile     = $openSelectedLog
            OpenDir      = $openLogDirAction
            Export       = $exportLogAction
            SelectRoot   = $selectLogRootAction
        }
    }
}
