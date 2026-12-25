function New-Color([string]$Hex) {
    return [System.Drawing.ColorTranslator]::FromHtml($Hex)
}

function Get-DarkThemes {
    return [ordered]@{
        '다크' = @{
            Bg       = New-Color '#14181D'
            Panel    = New-Color '#1E242B'
            Btn      = New-Color '#2B333D'
            Hover    = New-Color '#353F4B'
            Accent   = New-Color '#3B82F6'
            AccentFg = New-Color '#FFFFFF'
            Fg       = New-Color '#FFFFFF'
            Muted    = New-Color '#94A3B8'
            Border   = New-Color '#2D3748'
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

function New-TopRoundPath([int]$W, [int]$H, [int]$R) {
    $path = New-Object System.Drawing.Drawing2D.GraphicsPath
    if ($W -le 2 -or $H -le 2) { return $path }
    $d = [Math]::Min($R * 2, [Math]::Min($W, $H) - 1)
    $path.AddArc(0, 0, $d, $d, 180, 90)
    $path.AddArc($W - $d, 0, $d, $d, 270, 90)
    $path.AddLine($W, $H, 0, $H)
    $path.CloseFigure()
    return $path
}

$script:roundHooked = [System.Collections.Generic.HashSet[int]]::new()
$script:ribbonCardHooked = [System.Collections.Generic.HashSet[int]]::new()
$script:ribbonAccent = [System.Drawing.Color]::FromArgb(59, 130, 246)
$script:ribbonBorder = [System.Drawing.Color]::FromArgb(45, 55, 72)
$script:activeTabBtn = $null
$script:connForm = $null
$script:connCard = $null
$script:connPanel = $null

function Set-RibbonConnector($Form, $Card, $Connector) {
    $script:connForm = $Form
    $script:connCard = $Card
    $script:connPanel = $Connector
    $Form.Add_Resize({ Update-RibbonConnector })
    $Form.Add_Shown({ Update-RibbonConnector })
}

function Update-RibbonConnector {
    if (-not $script:connPanel -or -not $script:connCard -or -not $script:activeTabBtn) { return }
    if ($script:activeTabBtn.IsDisposed -or $script:connCard.IsDisposed) { return }
    if (-not $script:connForm.IsHandleCreated) { return }
    $tabTL = $script:connForm.PointToClient($script:activeTabBtn.PointToScreen([System.Drawing.Point]::Empty))
    $cardTL = $script:connForm.PointToClient($script:connCard.PointToScreen([System.Drawing.Point]::Empty))
    $x = $tabTL.X + 2
    $y = $tabTL.Y + $script:activeTabBtn.Height - 2
    $w = [Math]::Max(4, $script:activeTabBtn.Width - 4)
    $h = [Math]::Max(4, ($cardTL.Y - $y) + 2)
    $script:connPanel.SetBounds($x, $y, $w, $h)
    $script:connPanel.BringToFront()
}

function Set-ActiveRibbonTab($TabBtn) {
    $script:activeTabBtn = $TabBtn
    Update-RibbonConnector
}

function Enable-RibbonCard($Card) {
    $hash = $Card.GetHashCode()
    if ($script:ribbonCardHooked.Contains($hash)) { return }
    [void]$script:ribbonCardHooked.Add($hash)

    $Card.Add_Resize({ param($s, $e) $s.Invalidate() })
    $Card.Add_Paint({
        param($s, $e)
        $topPen = New-Object System.Drawing.Pen($script:ribbonAccent, 1)
        $botPen = New-Object System.Drawing.Pen($script:ribbonBorder, 1)
        try {
            $e.Graphics.DrawLine($topPen, 0, 0, $s.Width - 1, 0)
            $e.Graphics.DrawLine($botPen, 0, $s.Height - 1, $s.Width - 1, $s.Height - 1)
            if ($script:activeTabBtn -and -not $script:activeTabBtn.IsDisposed) {
                $pt = $s.PointToClient($script:activeTabBtn.PointToScreen([System.Drawing.Point]::Empty))
                $x1 = [Math]::Max(0, $pt.X + 2)
                $x2 = [Math]::Min($s.Width - 1, $pt.X + $script:activeTabBtn.Width - 2)
                if ($x2 -gt $x1) {
                    $eraseBrush = New-Object System.Drawing.SolidBrush($s.BackColor)
                    try { $e.Graphics.FillRectangle($eraseBrush, $x1, 0, ($x2 - $x1), 2) } finally { $eraseBrush.Dispose() }
                }
            }
        } finally { $topPen.Dispose(); $botPen.Dispose() }
    })
}

function Update-ButtonRoundRegion($Btn) {
    if ($Btn.Region) {
        $Btn.Region.Dispose()
        $Btn.Region = $null
    }
    if ($Btn.Tag -ne 'ribbon_tab_active') { return }
    $p = New-TopRoundPath $Btn.Width $Btn.Height 3
    $Btn.Region = New-Object System.Drawing.Region($p)
    $p.Dispose()
}

function Enable-RoundButton($Btn) {
    $hash = $Btn.GetHashCode()
    if ($script:roundHooked.Contains($hash)) { return }
    [void]$script:roundHooked.Add($hash)

    $flags = [Reflection.BindingFlags] 'Instance, NonPublic'
    $setStyle = [Windows.Forms.Control].GetMethod(
        'SetStyle',
        $flags,
        $null,
        @([Windows.Forms.ControlStyles], [bool]),
        $null
    )
    foreach ($style in @(
        [Windows.Forms.ControlStyles]::UserPaint,
        [Windows.Forms.ControlStyles]::AllPaintingInWmPaint,
        [Windows.Forms.ControlStyles]::OptimizedDoubleBuffer,
        [Windows.Forms.ControlStyles]::ResizeRedraw,
        [Windows.Forms.ControlStyles]::Opaque
    )) {
        [void]$setStyle.Invoke($Btn, @($style, $true))
    }

    $Btn.Add_Resize({ param($s, $e) Update-ButtonRoundRegion $s })
    Update-ButtonRoundRegion $Btn
    $Btn.Add_MouseEnter({ param($s, $e) $s.Invalidate() }.GetNewClosure())
    $Btn.Add_MouseLeave({ param($s, $e) $s.Invalidate() }.GetNewClosure())

    $Btn.Add_Paint({
        param($s, $e)
        $e.Graphics.SmoothingMode = 'AntiAlias'
        if ($s.Tag -eq 'ribbon_tab_active') {
            $e.Graphics.SmoothingMode = 'Default'
            $e.Graphics.Clear($s.BackColor)
            $r = $s.Width - 2
            $b = $s.Height
            $pen = New-Object System.Drawing.Pen($s.FlatAppearance.BorderColor, 1)
            $format = [Windows.Forms.TextFormatFlags]::HorizontalCenter -bor
                [Windows.Forms.TextFormatFlags]::VerticalCenter -bor
                [Windows.Forms.TextFormatFlags]::SingleLine -bor
                [Windows.Forms.TextFormatFlags]::EndEllipsis
            try {
                $e.Graphics.DrawLine($pen, 1, $b, 1, 3)
                $e.Graphics.DrawLine($pen, 1, 3, 3, 1)
                $e.Graphics.DrawLine($pen, 3, 1, ($r - 2), 1)
                $e.Graphics.DrawLine($pen, ($r - 2), 1, $r, 3)
                $e.Graphics.DrawLine($pen, $r, 3, $r, $b)
                [Windows.Forms.TextRenderer]::DrawText(
                    $e.Graphics,
                    $s.Text,
                    $s.Font,
                    $s.ClientRectangle,
                    $s.ForeColor,
                    $format
                )
            } finally { $pen.Dispose() }
            return
        }
        $p = New-RoundPath $s.Width $s.Height 4
        $hovered = $s.ClientRectangle.Contains(
            $s.PointToClient([Windows.Forms.Cursor]::Position)
        )
        $fillColor = if ($hovered -and $s.Enabled) {
            $s.FlatAppearance.MouseOverBackColor
        } else {
            $s.BackColor
        }
        $fillBrush = New-Object System.Drawing.SolidBrush($fillColor)
        $state = $e.Graphics.Save()
        try {
            $e.Graphics.Clear($s.Parent.BackColor)
            $e.Graphics.FillPath($fillBrush, $p)
            $img = $s.Image
            $hasImage = $null -ne $img
            $textRect = New-Object Drawing.Rectangle(
                4,
                2,
                [Math]::Max(1, $s.Width - 8),
                [Math]::Max(1, $s.Height - 4)
            )
            $format = [Windows.Forms.TextFormatFlags]::HorizontalCenter -bor
                [Windows.Forms.TextFormatFlags]::VerticalCenter -bor
                [Windows.Forms.TextFormatFlags]::SingleLine -bor
                [Windows.Forms.TextFormatFlags]::EndEllipsis
            if ($hasImage) {
                $imageX = [int](($s.Width - $img.Width) / 2)
                $e.Graphics.DrawImage($img, $imageX, 5)
                $textRect.Y = 28
                $textRect.Height = [Math]::Max(1, $s.Height - 30)
            }
            [Windows.Forms.TextRenderer]::DrawText(
                $e.Graphics,
                $s.Text,
                $s.Font,
                $textRect,
                $s.ForeColor,
                $format
            )
        } finally {
            $e.Graphics.Restore($state)
            $fillBrush.Dispose()
            $p.Dispose()
        }
    })
}

function Apply-ControlTheme($Control, $Theme) {
    if ($Control -is [Windows.Forms.Button]) {
        $Control.FlatStyle = 'Flat'
        $Control.UseVisualStyleBackColor = $false
        $Control.FlatAppearance.BorderSize = 0
        $Control.FlatAppearance.MouseOverBackColor = $Theme.Hover
        if ($Control.Tag -eq 'ribbon_tab_active') {
            $Control.FlatAppearance.BorderColor = $Theme.Accent
            $Control.BackColor = $Theme.Panel
            $Control.ForeColor = $Theme.Fg
        } elseif ($Control.Tag -eq 'ribbon_tab') {
            $Control.FlatAppearance.BorderColor = $Theme.Bg
            $Control.BackColor = $Theme.Bg
            $Control.ForeColor = $Theme.Muted
        } elseif ($Control.Tag -eq 'ribbon_action_active') {
            $Control.FlatAppearance.BorderColor = $Theme.Accent
            $Control.BackColor = $Theme.Accent
            $Control.ForeColor = $Theme.AccentFg
        } elseif ($Control.Tag -eq 'ribbon_action') {
            $Control.FlatAppearance.BorderColor = $Theme.Panel
            $Control.BackColor = $Theme.Panel
            $Control.ForeColor = $Theme.Fg
        } elseif ($Control.Tag -eq 'active') {
            $Control.FlatAppearance.BorderColor = $Theme.Accent
            $Control.BackColor = $Theme.Accent
            $Control.ForeColor = $Theme.AccentFg
        } elseif ($Control.Tag -eq 'primary') {
            $Control.FlatAppearance.BorderColor = $Theme.Accent
            $Control.BackColor = $Theme.Accent
            $Control.ForeColor = $Theme.AccentFg
        } else {
            $Control.FlatAppearance.BorderColor = $Theme.Border
            $Control.BackColor = $Theme.Btn
            $Control.ForeColor = $Theme.Fg
        }
        if ($Control.AccessibleDescription) {
            $oldImg = $Control.Image
            $Control.Image = New-RibbonVectorIcon $Control.AccessibleDescription $Control.ForeColor 22
            if ($oldImg) { $oldImg.Dispose() }
        }
        Enable-RoundButton $Control
        Update-ButtonRoundRegion $Control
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
    } elseif ($Control.Tag -eq 'ribbon_card') {
        $script:ribbonAccent = $Theme.Accent
        $script:ribbonBorder = $Theme.Border
        $Control.BackColor = $Theme.Panel
        $Control.ForeColor = $Theme.Fg
        Enable-RibbonCard $Control
        $Control.Invalidate()
    } elseif ($Control.Tag -eq 'tab_connector') {
        $Control.BackColor = $Theme.Panel
        $Control.BringToFront()
    } elseif ($Control.Tag -eq 'ribbon_sep') {
        $Control.BackColor = $Theme.Muted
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

function Apply-MenuTheme($Menu, $Theme) {
    if ($null -eq $Menu -or $null -eq $Theme) { return }
    $Menu.RenderMode = [System.Windows.Forms.ToolStripRenderMode]::System
    $Menu.BackColor = $Theme.Panel
    $Menu.ForeColor = $Theme.Fg
    foreach ($item in $Menu.Items) {
        $item.BackColor = $Theme.Panel
        $item.ForeColor = $Theme.Fg
    }
}
