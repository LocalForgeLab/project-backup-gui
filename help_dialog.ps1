function New-HelpView {
    $panel = New-Object Windows.Forms.Panel
    $panel.Dock = 'Fill'
    $panel.Tag = 'card'

    $header = New-CardHeader (T 'help_hdr_title') (T 'help_hdr_sub')
    $box = New-Object Windows.Forms.TextBox
    $box.Dock = 'Fill'
    $box.Multiline = $true
    $box.ReadOnly = $true
    $box.ScrollBars = 'Vertical'
    $box.WordWrap = $true
    $box.Font = New-Object Drawing.Font('Malgun Gothic', 10)
    $box.Text = T 'help_body'
    $panel.Controls.AddRange(@($box, $header))

    return @{
        Panel = $panel
        ApplyLanguage = {
            Set-CardHeaderText $header (T 'help_hdr_title') (T 'help_hdr_sub')
            $box.Text = T 'help_body'
        }.GetNewClosure()
    }
}
