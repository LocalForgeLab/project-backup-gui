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
    $Control.Add_MouseEnter({
        if ($null -eq $script:hoverHintLabel -or $script:hoverHintLabel.IsDisposed) { return }
        $script:hoverHintLabel.Text = T $k
        if ($warn) {
            $script:hoverHintLabel.ForeColor = [System.Drawing.Color]::FromArgb(239, 68, 68)
        } elseif ($script:hoverGetTheme) {
            $th = & $script:hoverGetTheme
            if ($th) { $script:hoverHintLabel.ForeColor = $th.Fg }
        }
    }.GetNewClosure())
    $Control.Add_MouseLeave({ Reset-HoverHelp }.GetNewClosure())
}
