$script:hoverHintLabel = $null
$script:hoverGetTheme = $null

function Set-HoverHintLabel($Label, [scriptblock]$GetTheme) {
    $script:hoverHintLabel = $Label
    $script:hoverGetTheme = $GetTheme
    Reset-HoverHelp
}

function Reset-HoverHelp {
    if ($null -eq $script:hoverHintLabel -or $script:hoverHintLabel.IsDisposed) { return }
    $script:hoverHintLabel.Text = T 'hint_default'
    if ($script:hoverGetTheme) {
        $th = & $script:hoverGetTheme
        if ($th) { $script:hoverHintLabel.ForeColor = $th.Muted }
    }
}

function Register-HoverHelp($Control, [string]$HintKey, [bool]$IsWarning = $false) {
    if ($null -eq $Control -or [string]::IsNullOrWhiteSpace($HintKey)) { return }
    $k = $HintKey
    $warn = $IsWarning
    $lbl = $script:hoverHintLabel
    $getTh = $script:hoverGetTheme
    $Control.Add_MouseEnter({
        if ($null -eq $lbl -or $lbl.IsDisposed) { return }
        $lbl.Text = T $k
        if ($warn) {
            $lbl.ForeColor = [System.Drawing.Color]::FromArgb(239, 68, 68)
        } elseif ($getTh) {
            $th = & $getTh
            if ($th) { $lbl.ForeColor = $th.Fg }
        }
    }.GetNewClosure())
    $Control.Add_MouseLeave({
        if ($null -eq $lbl -or $lbl.IsDisposed) { return }
        $lbl.Text = T 'hint_default'
        if ($getTh) {
            $th = & $getTh
            if ($th) { $lbl.ForeColor = $th.Muted }
        }
    }.GetNewClosure())
}
