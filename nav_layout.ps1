function New-NavButton([string]$Text, [int]$Width, [int]$Height) {
    $b = New-Object Windows.Forms.Button
    $b.Text = $Text
    $b.Size = New-Object Drawing.Size($Width, $Height)
    $b.Margin = New-Object Windows.Forms.Padding(0, 0, 6, 0)
    return $b
}

function Initialize-NavShell($Form) {
    $root = New-Object Windows.Forms.TableLayoutPanel
    $root.Dock = 'Fill'
    $root.ColumnCount = 1
    $root.RowCount = 4
    $root.Padding = New-Object Windows.Forms.Padding(12, 10, 12, 10)
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 46)))
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 38)))
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Percent', 100)))
    [void]$root.RowStyles.Add((New-Object Windows.Forms.RowStyle('Absolute', 24)))
    $Form.Controls.Add($root)

    $topRow = New-Object Windows.Forms.TableLayoutPanel
    $topRow.Dock = 'Fill'
    $topRow.ColumnCount = 2
    $topRow.RowCount = 1
    $topRow.Margin = New-Object Windows.Forms.Padding(0)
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

    $subBar = New-Object Windows.Forms.FlowLayoutPanel
    $subBar.Dock = 'Fill'
    $subBar.WrapContents = $false
    $root.Controls.Add($subBar, 0, 1)

    $contentBox = New-Object Windows.Forms.Panel
    $contentBox.Dock = 'Fill'
    $contentBox.BorderStyle = 'FixedSingle'
    $contentBox.Padding = New-Object Windows.Forms.Padding(12)
    $contentBox.Tag = 'card'
    $root.Controls.Add($contentBox, 0, 2)

    $statusLbl = New-Object Windows.Forms.Label
    $statusLbl.Dock = 'Fill'
    $statusLbl.Text = T 'status_ready'
    $statusLbl.Tag = 'muted'
    $statusLbl.TextAlign = 'MiddleLeft'
    $root.Controls.Add($statusLbl, 0, 3)

    $mainButtons = [ordered]@{
        dashboard = New-NavButton (T 'nav_dashboard') 110 38
        backup    = New-NavButton (T 'nav_backup') 100 38
        restore   = New-NavButton (T 'nav_restore') 100 38
        logs      = New-NavButton (T 'nav_logs') 96 38
    }
    foreach ($btn in $mainButtons.Values) {
        $btn.Font = New-Object Drawing.Font('Malgun Gothic', 10, [Drawing.FontStyle]::Bold)
        [void]$mainBar.Controls.Add($btn)
    }

    $langBtn = New-NavButton ((Get-UiLanguageName) + ' ▾') 118 38
    $langBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9.5, [Drawing.FontStyle]::Bold)
    $helpBtn = New-NavButton (T 'nav_help') 90 38
    $helpBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9.5, [Drawing.FontStyle]::Bold)
    $helpBtn.Margin = New-Object Windows.Forms.Padding(0)
    [void]$rightBar.Controls.Add($langBtn)
    [void]$rightBar.Controls.Add($helpBtn)

    return @{
        Root        = $root
        MainButtons = $mainButtons
        LangButton  = $langBtn
        HelpButton  = $helpBtn
        SubBar      = $subBar
        ContentBox  = $contentBox
        StatusLabel = $statusLbl
    }
}
