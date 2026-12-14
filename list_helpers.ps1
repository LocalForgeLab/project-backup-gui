function New-CardHeader([string]$TitleText, [string]$GuideText) {
    $p = New-Object Windows.Forms.Panel
    $p.Dock = 'Top'; $p.Height = 46; $p.Tag = 'card'
    $title = New-Object Windows.Forms.Label
    $title.Text = $TitleText
    $title.Font = New-Object Drawing.Font('Malgun Gothic', 10.5, [Drawing.FontStyle]::Bold)
    $title.Dock = 'Top'; $title.Height = 22
    $guide = New-Object Windows.Forms.Label
    $guide.Text = $GuideText; $guide.Tag = 'muted'
    $guide.Dock = 'Top'; $guide.Height = 20
    $p.Controls.AddRange(@($guide, $title))
    return $p
}

function Set-CardHeaderText($HeaderPanel, [string]$TitleText, [string]$GuideText) {
    if ($null -eq $HeaderPanel -or $HeaderPanel.Controls.Count -lt 2) { return }
    $HeaderPanel.Controls[1].Text = $TitleText
    $HeaderPanel.Controls[0].Text = $GuideText
}

function Add-UniqueListItems($ListBox, [string[]]$Items) {
    foreach ($item in $Items) {
        $v = ([string]$item).Trim()
        if (-not $v) { continue }
        $exists = $false
        foreach ($cur in $ListBox.Items) {
            if ([string]::Equals([string]$cur, $v, [StringComparison]::OrdinalIgnoreCase)) {
                $exists = $true; break
            }
        }
        if (-not $exists) { [void]$ListBox.Items.Add($v) }
    }
}

function Remove-ListSelection($ListBox) {
    $idx = @($ListBox.SelectedIndices | Sort-Object -Descending)
    foreach ($i in $idx) { $ListBox.Items.RemoveAt($i) }
}

function Normalize-FilePatterns([string]$RawInput) {
    $out = @()
    foreach ($part in ($RawInput -split ',')) {
        $p = $part.Trim()
        if (-not $p) { continue }
        if ($p.Contains('*') -or $p.Contains('?') -or $p.Contains('\') -or $p.Contains('/')) {
            $out += $p
        } elseif ($p.StartsWith('.')) {
            $out += ('*' + $p)
        } elseif (-not $p.Contains('.')) {
            $out += ('*.' + $p)
        } else {
            $out += $p
        }
    }
    return $out
}

function Update-BackupModeButtons($FullBtn, $IncBtn, [bool]$IsIncremental,
    [scriptblock]$OnThemeControl = $null, $Panel = $null) {
    $fullTxt = T 'btn_mode_full'
    $incTxt = T 'btn_mode_inc'
    $FullBtn.Tag = if ($IsIncremental) { '' } else { 'primary' }
    $IncBtn.Tag = if ($IsIncremental) { 'primary' } else { '' }
    $FullBtn.Text = if ($IsIncremental) { $fullTxt } else { [char]0x2713 + ' ' + $fullTxt }
    $IncBtn.Text = if ($IsIncremental) { [char]0x2713 + ' ' + $incTxt } else { $incTxt }
    $FullBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9,
        $(if ($IsIncremental) { [Drawing.FontStyle]::Regular } else { [Drawing.FontStyle]::Bold }))
    $IncBtn.Font = New-Object Drawing.Font('Malgun Gothic', 9,
        $(if ($IsIncremental) { [Drawing.FontStyle]::Bold } else { [Drawing.FontStyle]::Regular }))
    if ($OnThemeControl -and $Panel) { & $OnThemeControl $Panel }
}
