function New-BackupViews($Form, [scriptblock]$OnStartJob, [scriptblock]$OnStateChanged, [scriptblock]$OnThemeControl = $null) {
    # 1) 복사할 원본폴더
    $srcPanel = New-Object Windows.Forms.Panel; $srcPanel.Dock = 'Fill'; $srcPanel.Tag = 'card'
    $srcHdr = New-CardHeader (T 'src_hdr_title') (T 'src_hdr_sub')

    $sourceList = New-Object Windows.Forms.ListBox
    $sourceList.Dock = 'Fill'; $sourceList.IntegralHeight = $false
    $sourceList.HorizontalScrollbar = $true; $sourceList.SelectionMode = 'MultiExtended'
    $sourceList.Font = New-Object Drawing.Font('Malgun Gothic', 10)
    $srcPanel.Controls.AddRange(@($sourceList, $srcHdr))

    # 2) 제외폴더
    $excPanel = New-Object Windows.Forms.Panel; $excPanel.Dock = 'Fill'; $excPanel.Tag = 'card'
    $excHdr = New-CardHeader (T 'exc_hdr_title') (T 'exc_hdr_sub')
    $excSplit = New-Object Windows.Forms.TableLayoutPanel
    $excSplit.Dock = 'Fill'; $excSplit.ColumnCount = 2; $excSplit.Tag = 'card'
    [void]$excSplit.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 50)))
    [void]$excSplit.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 50)))

    $defaultExcludeDirs = @(
        'node_modules', '.venv', '__pycache__', 'build',
        '.dart_tool', 'dist', '.next'
    )
    $left = New-Object Windows.Forms.Panel; $left.Dock = 'Fill'; $left.Tag = 'card'
    $left.Padding = New-Object Windows.Forms.Padding(0, 4, 8, 0)
    $fLbl = New-Object Windows.Forms.Label; $fLbl.Text = T 'lbl_exc_dirs'; $fLbl.Dock = 'Top'; $fLbl.Height = 20
    $excludeList = New-Object Windows.Forms.ListBox
    $excludeList.Dock = 'Fill'; $excludeList.IntegralHeight = $false
    $excludeList.HorizontalScrollbar = $true; $excludeList.SelectionMode = 'MultiExtended'
    Add-UniqueListItems $excludeList $defaultExcludeDirs
    $fBtns = New-Object Windows.Forms.FlowLayoutPanel; $fBtns.Dock = 'Bottom'; $fBtns.Height = 32; $fBtns.Tag = 'card'
    $excFolderAdd = New-NavButton (T 'btn_add_folder') 88 28
    $excFolderDel = New-NavButton (T 'btn_del_sel') 88 28
    $excFolderReset = New-NavButton (T 'btn_restore_defaults') 92 28
    $fBtns.Controls.AddRange(@($excFolderAdd, $excFolderDel, $excFolderReset))
    $left.Controls.AddRange(@($excludeList, $fLbl, $fBtns))

    $right = New-Object Windows.Forms.Panel; $right.Dock = 'Fill'; $right.Tag = 'card'
    $right.Padding = New-Object Windows.Forms.Padding(8, 4, 0, 0)
    $fileLbl = New-Object Windows.Forms.Label; $fileLbl.Text = T 'lbl_exc_files'; $fileLbl.Dock = 'Top'; $fileLbl.Height = 20
    $excludeFilesList = New-Object Windows.Forms.ListBox
    $excludeFilesList.Dock = 'Fill'; $excludeFilesList.IntegralHeight = $false
    $excludeFilesList.HorizontalScrollbar = $true; $excludeFilesList.SelectionMode = 'MultiExtended'
    $fileBtns = New-Object Windows.Forms.FlowLayoutPanel; $fileBtns.Dock = 'Bottom'; $fileBtns.Height = 32; $fileBtns.Tag = 'card'
    $patternBox = New-Object Windows.Forms.TextBox; $patternBox.Width = 72
    $patternBtn = New-NavButton (T 'btn_add_pattern') 60 26
    $excFileAdd = New-NavButton (T 'btn_add_file') 84 26
    $excFileDel = New-NavButton (T 'btn_del') 56 26
    $fileBtns.Controls.AddRange(@($patternBox, $patternBtn, $excFileAdd, $excFileDel))
    $right.Controls.AddRange(@($excludeFilesList, $fileLbl, $fileBtns))
    $excSplit.Controls.Add($left, 0, 0); $excSplit.Controls.Add($right, 1, 0)
    $excPanel.Controls.AddRange(@($excSplit, $excHdr))

    # 3) 저장 드라이브 (다수 지정 가능)
    $drvPanel = New-Object Windows.Forms.Panel; $drvPanel.Dock = 'Fill'; $drvPanel.Tag = 'card'
    $drvHdr = New-CardHeader (T 'drv_hdr_title') (T 'drv_hdr_sub')

    $destList = New-Object Windows.Forms.ListBox
    $destList.Dock = 'Fill'; $destList.IntegralHeight = $false
    $destList.HorizontalScrollbar = $true; $destList.SelectionMode = 'MultiExtended'
    $destList.Font = New-Object Drawing.Font('Malgun Gothic', 10)

    $drvBottom = New-Object Windows.Forms.Panel; $drvBottom.Dock = 'Bottom'; $drvBottom.Height = 78; $drvBottom.Tag = 'card'
    $incCheck = New-Object Windows.Forms.CheckBox
    $incCheck.Text = T 'chk_inc'; $incCheck.Checked = $true
    $incCheck.SetBounds(0, 4, 620, 22)
    $ideCheck = New-Object Windows.Forms.CheckBox
    $ideCheck.Text = T 'chk_ide'; $ideCheck.Checked = $true
    $ideCheck.SetBounds(0, 28, 520, 22)
    $skipExcludesCheck = New-Object Windows.Forms.CheckBox
    $skipExcludesCheck.Text = T 'chk_skip_exc'; $skipExcludesCheck.Checked = $false
    $skipExcludesCheck.SetBounds(0, 52, 520, 22)
    $drvBottom.Controls.AddRange(@($incCheck, $ideCheck, $skipExcludesCheck))
    $drvPanel.Controls.AddRange(@($destList, $drvBottom, $drvHdr))

    # 이벤트 연결
    $addSourceAction = {
        $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = T 'dlg_pick_src'
        if ($sourceList.Items.Count -gt 0 -and (Test-Path -LiteralPath ([string]$sourceList.Items[0]) -PathType Container)) {
            $d.SelectedPath = [string]$sourceList.Items[0]
        }
        if ($d.ShowDialog($Form) -eq 'OK') { Add-UniqueListItems $sourceList @($d.SelectedPath); & $OnStateChanged }
        $d.Dispose()
    }.GetNewClosure()
    $delSourceAction = { Remove-ListSelection $sourceList; & $OnStateChanged }.GetNewClosure()

    $excFolderAdd.Add_Click({
        $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = T 'dlg_pick_exc_dir'
        if ($d.ShowDialog($Form) -eq 'OK') { Add-UniqueListItems $excludeList @($d.SelectedPath); & $OnStateChanged }
        $d.Dispose()
    }.GetNewClosure())
    $excFolderDel.Add_Click({ Remove-ListSelection $excludeList; & $OnStateChanged }.GetNewClosure())
    $excFolderReset.Add_Click({
        Add-UniqueListItems $excludeList $defaultExcludeDirs
        & $OnStateChanged
    }.GetNewClosure())

    $addPatternAction = {
        if (-not [string]::IsNullOrWhiteSpace($patternBox.Text)) {
            $normalized = Normalize-FilePatterns $patternBox.Text
            Add-UniqueListItems $excludeFilesList $normalized
            $patternBox.Text = ''
            & $OnStateChanged
        }
    }.GetNewClosure()
    $patternBtn.Add_Click($addPatternAction)
    $patternBox.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq 'Return') {
            $e.SuppressKeyPress = $true
            & $addPatternAction
        }
    }.GetNewClosure())
    $excFileAdd.Add_Click({
        $d = New-Object Windows.Forms.OpenFileDialog
        $d.Title = T 'dlg_pick_exc_file'; $d.Multiselect = $true
        if ($d.ShowDialog($Form) -eq 'OK') { Add-UniqueListItems $excludeFilesList $d.FileNames; & $OnStateChanged }
        $d.Dispose()
    }.GetNewClosure())
    $excFileDel.Add_Click({ Remove-ListSelection $excludeFilesList; & $OnStateChanged }.GetNewClosure())

    $addDestAction = {
        $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = T 'dlg_pick_dest'
        if ($d.ShowDialog($Form) -eq 'OK') { Add-UniqueListItems $destList @($d.SelectedPath); & $OnStateChanged }
        $d.Dispose()
    }.GetNewClosure()
    $delDestAction = { Remove-ListSelection $destList; & $OnStateChanged }.GetNewClosure()

    $doStart = {
        $sources = @($sourceList.Items | ForEach-Object { [string]$_ })
        if ($sources.Count -eq 0) {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_need_src'), (T 'title_need_src'))
            return
        }
        $destinations = @($destList.Items | ForEach-Object { [string]$_ })
        if ($destinations.Count -eq 0) {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_need_dest'), (T 'title_need_dest'))
            return
        }
        $modeText = if ($incCheck.Checked) { T 'btn_mode_inc' } else { T 'btn_mode_full' }
        $fileHandling = if ($incCheck.Checked) { T 'confirm_changed_only' } else { T 'confirm_overwrite' }
        $excludeRule = if ($skipExcludesCheck.Checked) {
            T 'confirm_exclude_skipped'
        } else {
            T 'confirm_exclude_applied'
        }
        $excludeDirCount = $excludeList.Items.Count
        $excludeFileCount = $excludeFilesList.Items.Count
        $msg = @(
            (T 'confirm_backup_mode' @($modeText))
            (T 'confirm_backup_sources' @($sources.Count))
            (T 'confirm_backup_destinations' @($destinations.Count))
            (T 'confirm_file_handling' @($fileHandling))
            (T 'confirm_excluded_dirs' @($excludeDirCount))
            (T 'confirm_excluded_files' @($excludeFileCount))
            (T 'confirm_exclude_rule' @($excludeRule))
            ''
            (T 'confirm_continue')
        ) -join "`r`n"
        if ([Windows.Forms.MessageBox]::Show($msg, (T 'title_confirm_backup'), 'YesNo', 'Warning') -eq 'Yes') {
            & $OnStartJob @{
                action = 'backup'; sources = $sources; destinations = $destinations
                excludes = @($excludeList.Items | ForEach-Object { [string]$_ })
                excludeFiles = @($excludeFilesList.Items | ForEach-Object { [string]$_ })
                includeSettings = $ideCheck.Checked
                incremental = $incCheck.Checked
                skipExcludes = $skipExcludesCheck.Checked
                language = (Get-UiLanguage)
            }
        }
    }.GetNewClosure()

    $exportState = {
        @{
            sources         = @($sourceList.Items | ForEach-Object { [string]$_ })
            excludes        = @($excludeList.Items | ForEach-Object { [string]$_ })
            excludeFiles    = @($excludeFilesList.Items | ForEach-Object { [string]$_ })
            destinations    = @($destList.Items | ForEach-Object { [string]$_ })
            includeSettings = $ideCheck.Checked
            incremental     = $incCheck.Checked
            skipExcludes    = $skipExcludesCheck.Checked
        }
    }.GetNewClosure()

    $applyState = {
        param($State)
        if ($null -eq $State) { return }
        if ($null -ne $State.PSObject.Properties['sources']) {
            $sourceList.Items.Clear()
            Add-UniqueListItems $sourceList @($State.sources)
        }
        if ($null -ne $State.PSObject.Properties['excludes']) {
            $excludeList.Items.Clear()
            Add-UniqueListItems $excludeList @($State.excludes)
        }
        if ($null -ne $State.PSObject.Properties['excludeFiles']) {
            $excludeFilesList.Items.Clear()
            Add-UniqueListItems $excludeFilesList @($State.excludeFiles)
        }
        if ($null -ne $State.PSObject.Properties['destinations']) {
            $destList.Items.Clear()
            Add-UniqueListItems $destList @($State.destinations)
        }
        if ($null -ne $State.PSObject.Properties['includeSettings']) {
            $ideCheck.Checked = [bool]$State.includeSettings
        }
        if ($null -ne $State.PSObject.Properties['incremental']) {
            $incCheck.Checked = [bool]$State.incremental
        }
        if ($null -ne $State.PSObject.Properties['skipExcludes']) {
            $skipExcludesCheck.Checked = [bool]$State.skipExcludes
        }
        & $OnStateChanged
    }.GetNewClosure()

    $saveCfgAction = {
        $d = New-Object Windows.Forms.SaveFileDialog
        $d.Title = T 'dlg_save_preset'; $d.Filter = T 'filter_json'
        $d.FileName = 'exclude_preset.json'
        if ($d.ShowDialog($Form) -eq 'OK') {
            Save-BackupProfile $d.FileName (& $exportState)
            [void][Windows.Forms.MessageBox]::Show((T 'msg_cfg_saved' @($d.FileName)), (T 'msg_save_done'))
        }
        $d.Dispose()
    }.GetNewClosure()

    $loadCfgAction = {
        $d = New-Object Windows.Forms.OpenFileDialog
        $d.Title = T 'dlg_load_preset'; $d.Filter = T 'filter_json'
        if ($d.ShowDialog($Form) -eq 'OK') {
            $loaded = Load-BackupProfile $d.FileName
            if ($null -eq $loaded) {
                [void][Windows.Forms.MessageBox]::Show((T 'msg_invalid_cfg'), (T 'title_load_err'))
            } else {
                & $applyState $loaded
            }
        }
        $d.Dispose()
    }.GetNewClosure()

    $setFullModeAction = { $incCheck.Checked = $false }.GetNewClosure()
    $setIncModeAction = { $incCheck.Checked = $true }.GetNewClosure()
    $ideCheck.Add_CheckedChanged({ & $OnStateChanged }.GetNewClosure())
    $incCheck.Add_CheckedChanged({
        & $OnStateChanged
    }.GetNewClosure())
    $skipExcludesCheck.Add_CheckedChanged({ & $OnStateChanged }.GetNewClosure())

    $applyLanguage = {
        Set-CardHeaderText $srcHdr (T 'src_hdr_title') (T 'src_hdr_sub')
        Set-CardHeaderText $excHdr (T 'exc_hdr_title') (T 'exc_hdr_sub')
        $fLbl.Text = T 'lbl_exc_dirs'
        $excFolderAdd.Text = T 'btn_add_folder'
        $excFolderDel.Text = T 'btn_del_sel'
        $excFolderReset.Text = T 'btn_restore_defaults'
        $fileLbl.Text = T 'lbl_exc_files'
        $patternBtn.Text = T 'btn_add_pattern'
        $excFileAdd.Text = T 'btn_add_file'
        $excFileDel.Text = T 'btn_del'
        Set-CardHeaderText $drvHdr (T 'drv_hdr_title') (T 'drv_hdr_sub')
        $incCheck.Text = T 'chk_inc'
        $ideCheck.Text = T 'chk_ide'
        $skipExcludesCheck.Text = T 'chk_skip_exc'
    }.GetNewClosure()

    return @{
        Views         = @{ sources = $srcPanel; excludes = $excPanel; drive = $drvPanel }
        StartBackup   = $doStart
        ExportState   = $exportState
        ApplyState    = $applyState
        ApplyLanguage = $applyLanguage
        IsIncremental = { return $incCheck.Checked }.GetNewClosure()
        Actions       = @{
            AddSource = $addSourceAction
            DelSource = $delSourceAction
            SetFull   = $setFullModeAction
            SetInc    = $setIncModeAction
            SaveCfg   = $saveCfgAction
            LoadCfg   = $loadCfgAction
            AddDest   = $addDestAction
            DelDest   = $delDestAction
        }
        GetSummary = {
            @{
                SourceCount      = $sourceList.Items.Count
                Sources          = @($sourceList.Items | ForEach-Object { [string]$_ })
                ExcludeDirCount  = $excludeList.Items.Count
                ExcludeFileCount = $excludeFilesList.Items.Count
                SkipExcludes     = $skipExcludesCheck.Checked
                DestinationCount = $destList.Items.Count
                Destinations     = @($destList.Items | ForEach-Object { [string]$_ })
            }
        }.GetNewClosure()
    }
}
