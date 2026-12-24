function New-NavButton([string]$Text, [int]$Width, [int]$Height) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text
    $b.Size = New-Object Drawing.Size($Width, $Height)
    $b.Margin = New-Object Windows.Forms.Padding(0, 0, 6, 0)
    return $b
}

function New-RibbonActionButton([string]$Text, [int]$Width, [string]$IconKind) {
    $font = New-Object Drawing.Font('Malgun Gothic', 8.5)
    $textW = [Windows.Forms.TextRenderer]::MeasureText($Text, $font).Width + 20
    $finalW = [Math]::Max([Math]::Max(72, $Width), $textW)
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text
    $b.Size = New-Object Drawing.Size($finalW, 54)
    $b.Margin = New-Object Windows.Forms.Padding(0, 0, 6, 0)
    $b.Padding = New-Object Windows.Forms.Padding(2, 5, 2, 4)
    $b.TextImageRelation = 'ImageAboveText'
    $b.ImageAlign = 'TopCenter'
    $b.TextAlign = 'BottomCenter'
    $b.Font = $font
    $b.AccessibleDescription = $IconKind
    $b.Tag = 'ribbon_action'
    return $b
}

function New-RibbonSeparator {
    $sep = New-Object Windows.Forms.Panel
    $sep.Size = New-Object Drawing.Size(2, 48)
    $sep.Margin = New-Object Windows.Forms.Padding(8, 5, 14, 5)
    $sep.Tag = 'ribbon_sep'
    return $sep
}

function New-RibbonGroup([string]$Title, [Windows.Forms.Control[]]$Buttons) {
    $totalW = 0
    foreach ($btn in $Buttons) {
        $totalW += $btn.Width + $btn.Margin.Left + $btn.Margin.Right
    }
    if ($totalW -lt 68) { $totalW = 68 }

    $grp = New-Object Windows.Forms.Panel
    $grp.Size = New-Object Drawing.Size($totalW, 68)
    $grp.Margin = New-Object Windows.Forms.Padding(0)
    $grp.Tag = 'card'

    $row = New-Object Windows.Forms.FlowLayoutPanel
    $row.Location = New-Object Drawing.Point(0, 0)
    $row.Size = New-Object Drawing.Size($totalW, 54)
    $row.WrapContents = $false
    $row.Margin = New-Object Windows.Forms.Padding(0)
    $row.Tag = 'card'
    foreach ($btn in $Buttons) { [void]$row.Controls.Add($btn) }

    $cap = New-Object Windows.Forms.Label
    $cap.Location = New-Object Drawing.Point(0, 54)
    $cap.Size = New-Object Drawing.Size($totalW, 14)
    $cap.Text = $Title
    $cap.TextAlign = 'MiddleCenter'
    $cap.Font = New-Object Drawing.Font('Malgun Gothic', 7.5)
    $cap.Tag = 'muted'

    [void]$grp.Controls.Add($row)
    [void]$grp.Controls.Add($cap)
    return $grp
}

function Initialize-NavShell($Form) {
    $root = New-Object Windows.Forms.TableLayoutPanel
    $root.Dock = 'Fill'
    $root.ColumnCount = 1
    $root.RowCount = 4
    $root.Padding = New-Object Windows.Forms.Padding(0)
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 38)))
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 84)))
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 100)))
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 24)))
    $Form.Controls.Add($root)

    $topRow = New-Object Windows.Forms.TableLayoutPanel
    $topRow.Dock = 'Fill'
    $topRow.ColumnCount = 2
    $topRow.RowCount = 1
    $topRow.Margin = New-Object Windows.Forms.Padding(0)
    $topRow.Padding = New-Object Windows.Forms.Padding(12, 4, 12, 0)
    [void]$topRow.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
    [void]$topRow.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
    $root.Controls.Add($topRow, 0, 0)

    $mainBar = New-Object Windows.Forms.FlowLayoutPanel
    $mainBar.Dock = 'Fill'
    $mainBar.WrapContents = $false
    $mainBar.Margin = New-Object Windows.Forms.Padding(0)
    $topRow.Controls.Add($mainBar, 0, 0)

    $rightBar = New-Object Windows.Forms.FlowLayoutPanel
    $rightBar.AutoSize = $true
    $rightBar.WrapContents = $false
    $rightBar.Anchor = 'Top, Right'
    $rightBar.Margin = New-Object Windows.Forms.Padding(0)
    $topRow.Controls.Add($rightBar, 1, 0)

    $ribbonCard = New-Object Windows.Forms.Panel
    $ribbonCard.Dock = 'Fill'
    $ribbonCard.Tag = 'ribbon_card'
    $ribbonCard.Margin = New-Object Windows.Forms.Padding(0)
    $ribbonCard.Padding = New-Object Windows.Forms.Padding(12, 8, 12, 4)
    $root.Controls.Add($ribbonCard, 0, 1)

    $tabConnector = New-Object Windows.Forms.Panel
    $tabConnector.Tag = 'tab_connector'
    $tabConnector.Size = New-Object Drawing.Size(80, 4)
    $Form.Controls.Add($tabConnector)
    $tabConnector.BringToFront()
    Set-RibbonConnector $Form $ribbonCard $tabConnector

    $subBar = New-Object Windows.Forms.FlowLayoutPanel
    $subBar.Dock = 'Fill'
    $subBar.WrapContents = $false
    $subBar.Margin = New-Object Windows.Forms.Padding(0)
    $subBar.Tag = 'card'
    [void]$ribbonCard.Controls.Add($subBar)

    $contentBox = New-Object Windows.Forms.Panel
    $contentBox.Dock = 'Fill'
    $contentBox.BorderStyle = 'FixedSingle'
    $contentBox.Margin = New-Object Windows.Forms.Padding(12, 10, 12, 4)
    $contentBox.Padding = New-Object Windows.Forms.Padding(12)
    $contentBox.Tag = 'card'
    $root.Controls.Add($contentBox, 0, 2)

    $bottomBar = New-Object Windows.Forms.TableLayoutPanel
    $bottomBar.Dock = 'Fill'
    $bottomBar.ColumnCount = 2
    $bottomBar.RowCount = 1
    $bottomBar.Margin = New-Object Windows.Forms.Padding(0)
    [void]$bottomBar.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('AutoSize')))
    [void]$bottomBar.ColumnStyles.Add((New-Object Windows.Forms.ColumnStyle('Percent', 100)))
    $root.Controls.Add($bottomBar, 0, 3)

    $statusLbl = New-Object Windows.Forms.Label
    $statusLbl.AutoSize = $true
    $statusLbl.Dock = 'Fill'
    $statusLbl.Padding = New-Object Windows.Forms.Padding(12, 0, 14, 0)
    $statusLbl.Text = T 'status_ready'
    $statusLbl.Tag = 'muted'
    $statusLbl.TextAlign = 'MiddleLeft'
    [void]$bottomBar.Controls.Add($statusLbl, 0, 0)

    $hintLbl = New-Object Windows.Forms.Label
    $hintLbl.Dock = 'Fill'
    $hintLbl.AutoEllipsis = $true
    $hintLbl.Padding = New-Object Windows.Forms.Padding(6, 0, 12, 0)
    $hintLbl.Text = ''
    $hintLbl.Tag = 'muted'
    $hintLbl.TextAlign = 'MiddleLeft'
    [void]$bottomBar.Controls.Add($hintLbl, 1, 0)

    $mainButtons = [ordered]@{
        dashboard = New-NavButton (T 'nav_dashboard') 124 33
        backup    = New-NavButton (T 'nav_backup') 108 33
        restore   = New-NavButton (T 'nav_restore') 134 33
        logs      = New-NavButton (T 'nav_logs') 96 33
    }
    foreach ($btn in $mainButtons.Values) {
        $btn.Font = New-Object Drawing.Font('Malgun Gothic', 9.5, [Drawing.FontStyle]::Bold)
        $btn.Margin = New-Object Windows.Forms.Padding(0, 4, 6, 0)
        $btn.Tag = 'ribbon_tab'
        [void]$mainBar.Controls.Add($btn)
    }

    $themeBtn = New-NavButton ((T 'nav_theme') + ' ▾') 96 30
    $themeBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9, [Drawing.FontStyle]::Bold)
    $langBtn = New-NavButton 'Language ▾' 112 30
    $langBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9, [Drawing.FontStyle]::Bold)
    $fsBtn = New-NavButton 'F11' 56 30
    $fsBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9, [Drawing.FontStyle]::Bold)
    $helpBtn = New-NavButton ('? ' + (T 'nav_help')) 82 30
    $helpBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9, [Drawing.FontStyle]::Bold)
    $helpBtn.Margin = New-Object Windows.Forms.Padding(0)
    [void]$rightBar.Controls.Add($themeBtn)
    [void]$rightBar.Controls.Add($langBtn)
    [void]$rightBar.Controls.Add($fsBtn)
    [void]$rightBar.Controls.Add($helpBtn)

    return @{
        Root             = $root
        MainButtons      = $mainButtons
        ThemeButton      = $themeBtn
        LangButton       = $langBtn
        FullScreenButton = $fsBtn
        HelpButton       = $helpBtn
        RibbonCard       = $ribbonCard
        SubBar           = $subBar
        ContentBox       = $contentBox
        StatusLabel      = $statusLbl
        HintLabel        = $hintLbl
    }
}
