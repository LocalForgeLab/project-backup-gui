function New-Color([string]$Hex) {
    return [System.Drawing.ColorTranslator]::FromHtml($Hex)
}

function Get-DarkThemes {
    return [ordered]@{
        '다크' = @{
            Bg       = New-Color '#181A1F'
            Panel    = New-Color '#21252B'
            Btn      = New-Color '#2B3038'
            Hover    = New-Color '#353B45'
            Accent   = New-Color '#4F9CF9'
            AccentFg = New-Color '#FFFFFF'
            Fg       = New-Color '#E2E6ED'
            Muted    = New-Color '#7D8590'
            Border   = New-Color '#2D323B'
        }
        '노드 오로라' = @{
            Bg       = New-Color '#1E242E'
            Panel    = New-Color '#29313E'
            Btn      = New-Color '#323C4C'
            Hover    = New-Color '#3E4A5E'
            Accent   = New-Color '#38BDF8'
            AccentFg = New-Color '#FFFFFF'
            Fg       = New-Color '#ECEFF4'
            Muted    = New-Color '#94A3B8'
            Border   = New-Color '#434C5E'
        }
        '웜 차콜' = @{
            Bg       = New-Color '#191817'
            Panel    = New-Color '#242220'
            Btn      = New-Color '#302D2A'
            Hover    = New-Color '#3D3935'
            Accent   = New-Color '#10B981'
            AccentFg = New-Color '#FFFFFF'
            Fg       = New-Color '#F5F3EF'
            Muted    = New-Color '#A8A29E'
            Border   = New-Color '#44403C'
        }
        '세피아' = @{
            Bg       = New-Color '#F6F0E4'
            Panel    = New-Color '#EFE7D6'
            Btn      = New-Color '#EAE0CC'
            Hover    = New-Color '#E8D3A2'
            Accent   = New-Color '#8C5A2B'
            AccentFg = New-Color '#FFFFFF'
            Fg       = New-Color '#2D241C'
            Muted    = New-Color '#8B7E6D'
            Border   = New-Color '#D8CCB8'
        }
        '라이트' = @{
            Bg       = New-Color '#FFFFFF'
            Panel    = New-Color '#F6F8FA'
            Btn      = New-Color '#F0F3F6'
            Hover    = New-Color '#DDEEFF'
            Accent   = New-Color '#2563EB'
            AccentFg = New-Color '#FFFFFF'
            Fg       = New-Color '#1F2328'
            Muted    = New-Color '#8B949E'
            Border   = New-Color '#D8DEE4'
        }
    }
}

function New-RoundPath([int]$W, [int]$H, [int]$R) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    if ($W -le 2 -or $H -le 2) { return $path }
    $d = [Math]::Min($R * 2, [Math]::Min($W, $H) - 1)
    $path.AddArc(0, 0, $d, $d, 180, 90)
    $path.AddArc($W - $d - 1, 0, $d, $d, 270, 90)
    $path.AddArc($W - $d - 1, $H - $d - 1, $d, $d, 0, 90)
    $path.AddArc(0, $H - $d - 1, $d, $d, 90, 90)
    $path.CloseFigure()
    return $path
}

$script:roundHooked = [System.Collections.Generic.HashSet[int]]::new()

function Enable-RoundButton($Btn) {
    $hash = $Btn.GetHashCode()
    if ($script:roundHooked.Contains($hash)) { return }
    [void]$script:roundHooked.Add($hash)

    $updateRegion = {
        param($s, $e)
        $p = New-RoundPath $s.Width $s.Height 8
        if ($s.Region) { $s.Region.Dispose() }
        $s.Region = New-Object System.Drawing.Region($p)
        $p.Dispose()
    }
    $Btn.Add_Resize($updateRegion)
    & $updateRegion $Btn $null

    $Btn.Add_Paint({
        param($s, $e)
        $e.Graphics.SmoothingMode = 'AntiAlias'
        $p = New-RoundPath $s.Width $s.Height 8
        $bw = if ($s.Tag -eq 'active') { 2 } else { 1 }
        $pen = New-Object System.Drawing.Pen($s.FlatAppearance.BorderColor, $bw)
        try { $e.Graphics.DrawPath($pen, $p) } finally { $pen.Dispose(); $p.Dispose() }
    })
}

function Apply-ControlTheme($Control, $Theme) {
    if ($Control -is [Windows.Forms.Button]) {
        $Control.FlatStyle = 'Flat'
        $Control.FlatAppearance.BorderSize = 0
        $Control.FlatAppearance.MouseOverBackColor = $Theme.Hover
        if ($Control.Tag -eq 'active') {
            $Control.FlatAppearance.BorderColor = $Theme.Accent
            $Control.BackColor = $Theme.Panel
            $Control.ForeColor = $Theme.Fg
        } elseif ($Control.Tag -eq 'primary') {
            $Control.FlatAppearance.BorderColor = $Theme.Accent
            $Control.BackColor = $Theme.Accent
            $Control.ForeColor = $Theme.AccentFg
        } else {
            $Control.FlatAppearance.BorderColor = $Theme.Border
            $Control.BackColor = $Theme.Btn
            $Control.ForeColor = $Theme.Fg
        }
        Enable-RoundButton $Control
        $Control.Invalidate()
    } elseif (
        $Control -is [Windows.Forms.TextBox] -or
        $Control -is [Windows.Forms.ListBox] -or
        $Control -is [Windows.Forms.ComboBox]
    ) {
        $Control.BackColor = $Theme.Panel
        $Control.ForeColor = $Theme.Fg
    } elseif ($Control -is [Windows.Forms.Label]) {
        $Control.BackColor = [Drawing.Color]::Transparent
        $Control.ForeColor = if ($Control.Tag -eq 'muted') { $Theme.Muted } else { $Theme.Fg }
    } elseif ($Control.Tag -eq 'card') {
        $Control.BackColor = $Theme.Panel
        $Control.ForeColor = $Theme.Fg
    } else {
        $Control.BackColor = $Theme.Bg
        $Control.ForeColor = $Theme.Fg
    }

    foreach ($child in $Control.Controls) {
        Apply-ControlTheme $child $Theme
    }
}
