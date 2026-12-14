function Show-HelpDialog($OwnerForm, $Theme) {
    $dlg = New-Object Windows.Forms.Form
    $dlg.Text = T 'help_title'
    $dlg.Size = New-Object Drawing.Size(660, 500)
    $dlg.MinimumSize = New-Object Drawing.Size(520, 380)
    $dlg.StartPosition = 'CenterParent'
    $dlg.KeyPreview = $true
    $dlg.Font = New-Object Drawing.Font('Malgun Gothic', 9.5)

    $root = New-Object Windows.Forms.Panel
    $root.Dock = 'Fill'
    $root.Padding = New-Object Windows.Forms.Padding(14)
    $dlg.Controls.Add($root)

    $hdr = New-CardHeader ((T 'help_hdr_title') + ' (v0.2)') (T 'help_hdr_sub')
    $box = New-Object Windows.Forms.TextBox
    $box.Dock = 'Fill'
    $box.Multiline = $true
    $box.ReadOnly = $true
    $box.ScrollBars = 'Vertical'
    $box.WordWrap = $true
    $box.Font = New-Object Drawing.Font('Malgun Gothic', 10)
    $box.Text = (T 'help_body')

    $btnBar = New-Object Windows.Forms.FlowLayoutPanel
    $btnBar.Dock = 'Bottom'
    $btnBar.Height = 42
    $btnBar.FlowDirection = 'RightToLeft'
    $btnBar.Tag = 'card'
    $btnBar.Padding = New-Object Windows.Forms.Padding(0, 8, 0, 0)
    $closeBtn = New-NavButton (T 'btn_close') 100 32
    $closeBtn.Tag = 'primary'
    $closeBtn.Add_Click({ $dlg.Close() }.GetNewClosure())
    [void]$btnBar.Controls.Add($closeBtn)

    $root.Controls.AddRange(@($box, $btnBar, $hdr))

    $dlg.Add_KeyDown({
        param($s, $e)
        if ($e.KeyCode -eq 'Escape') { $dlg.Close() }
    }.GetNewClosure())

    if ($Theme) { Apply-ControlTheme $dlg $Theme }
    [void]$dlg.ShowDialog($OwnerForm)
    $dlg.Dispose()
}