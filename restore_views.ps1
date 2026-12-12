function New-RestoreViews($Form, [scriptblock]$OnStartJob) {
    # 1) 백업 폴더 복원
    $resPanel = New-Object Windows.Forms.Panel; $resPanel.Dock = 'Fill'; $resPanel.Tag = 'card'
    $resHdr = New-CardHeader (T 'res_hdr_title') (T 'res_hdr_sub')
    $resBody = New-Object Windows.Forms.Panel; $resBody.Dock = 'Fill'; $resBody.Tag = 'card'
    $resBody.Padding = New-Object Windows.Forms.Padding(0, 12, 0, 0)

    $lbl1 = New-Object Windows.Forms.Label; $lbl1.Text = T 'lbl_res_src'; $lbl1.SetBounds(0, 10, 480, 20)
    $srcBox = New-Object Windows.Forms.TextBox; $srcBox.SetBounds(0, 34, 480, 26); $srcBox.Anchor = 'Top, Left, Right'
    $srcBtn = New-Object Windows.Forms.Button; $srcBtn.Text = T 'btn_pick_backup'; $srcBtn.SetBounds(490, 32, 130, 28); $srcBtn.Anchor = 'Top, Right'

    $lbl2 = New-Object Windows.Forms.Label; $lbl2.Text = T 'lbl_res_dst'; $lbl2.SetBounds(0, 74, 340, 20)
    $dstBox = New-Object Windows.Forms.TextBox; $dstBox.SetBounds(0, 98, 480, 26); $dstBox.Anchor = 'Top, Left, Right'
    $dstBtn = New-Object Windows.Forms.Button; $dstBtn.Text = T 'btn_pick_dst'; $dstBtn.SetBounds(490, 96, 130, 28); $dstBtn.Anchor = 'Top, Right'

    $warn = New-Object Windows.Forms.Label; $warn.Text = T 'lbl_res_warn'
    $warn.Tag = 'muted'; $warn.SetBounds(0, 136, 560, 22)
    $restoreBtn = New-Object Windows.Forms.Button; $restoreBtn.Text = T 'btn_start_restore'; $restoreBtn.Tag = 'primary'
    $restoreBtn.Font = New-Object Drawing.Font('Malgun Gothic', 10, [Drawing.FontStyle]::Bold)
    $restoreBtn.SetBounds(0, 168, 210, 42)
    $resBody.Controls.AddRange(@($lbl1, $srcBox, $srcBtn, $lbl2, $dstBox, $dstBtn, $warn, $restoreBtn))
    $resPanel.Controls.AddRange(@($resBody, $resHdr))

    $srcBtn.Add_Click({
        $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = T 'dlg_pick_res_src'
        if ($d.ShowDialog($Form) -eq 'OK') { $srcBox.Text = $d.SelectedPath }; $d.Dispose()
    }.GetNewClosure())
    $dstBtn.Add_Click({
        $d = New-Object Windows.Forms.FolderBrowserDialog; $d.Description = T 'dlg_pick_res_dst'
        if ($d.ShowDialog($Form) -eq 'OK') { $dstBox.Text = $d.SelectedPath }; $d.Dispose()
    }.GetNewClosure())
    $restoreBtn.Add_Click({
        $msg = T 'msg_confirm_restore'
        if ([Windows.Forms.MessageBox]::Show($msg, (T 'title_confirm_restore'), 'YesNo', 'Warning') -eq 'Yes') {
            & $OnStartJob @{ action = 'restore'; source = $srcBox.Text; destination = $dstBox.Text; language = (Get-UiLanguage) }
        }
    }.GetNewClosure())

    # 2) 필수 프로그램 설치
    $instPanel = New-Object Windows.Forms.Panel; $instPanel.Dock = 'Fill'; $instPanel.Tag = 'card'
    $instHdr = New-CardHeader (T 'inst_hdr_title') (T 'inst_hdr_sub')
    $instBody = New-Object Windows.Forms.Panel; $instBody.Dock = 'Fill'; $instBody.Tag = 'card'
    $pkgList = New-Object Windows.Forms.CheckedListBox
    $pkgList.Dock = 'Fill'; $pkgList.CheckOnClick = $true; $pkgList.IntegralHeight = $false
    $packages = @(
        @{ Name = '7-Zip'; Id = '7zip.7zip' },
        @{ Name = 'Git for Windows'; Id = 'Git.Git' },
        @{ Name = 'Node.js LTS'; Id = 'OpenJS.NodeJS.LTS' },
        @{ Name = 'Python 3.12'; Id = 'Python.Python.3.12' },
        @{ Name = 'Visual C++ 2015-2022 (x64)'; Id = 'Microsoft.VCRedist.2015+.x64' },
        @{ Name = 'Vulkan SDK'; Id = 'KhronosGroup.VulkanSDK' },
        @{ Name = 'Visual Studio Code'; Id = 'Microsoft.VisualStudioCode' },
        @{ Name = 'PowerShell 7'; Id = 'Microsoft.PowerShell' },
        @{ Name = 'Windows Terminal'; Id = 'Microsoft.WindowsTerminal' },
        @{ Name = 'FFmpeg'; Id = 'Gyan.FFmpeg' },
        @{ Name = 'RipGrep'; Id = 'BurntSushi.ripgrep.MSVC' },
        @{ Name = 'Everything'; Id = 'voidtools.Everything' }
    )
    foreach ($p in $packages) { [void]$pkgList.Items.Add($p.Name) }
    $instBtns = New-Object Windows.Forms.FlowLayoutPanel
    $instBtns.Dock = 'Bottom'; $instBtns.Height = 40; $instBtns.Tag = 'card'
    $instBtns.Padding = New-Object Windows.Forms.Padding(0, 6, 0, 0)
    $selAll = New-NavButton (T 'btn_sel_all') 116 32
    $selNone = New-NavButton (T 'btn_sel_none') 116 32
    $installBtn = New-NavButton (T 'btn_start_install') 170 32; $installBtn.Tag = 'primary'
    $instBtns.Controls.AddRange(@($selAll, $selNone, $installBtn))
    $instBody.Controls.AddRange(@($pkgList, $instBtns))
    $instPanel.Controls.AddRange(@($instBody, $instHdr))

    $selAll.Add_Click({ for ($i = 0; $i -lt $pkgList.Items.Count; $i++) { $pkgList.SetItemChecked($i, $true) } }.GetNewClosure())
    $selNone.Add_Click({ for ($i = 0; $i -lt $pkgList.Items.Count; $i++) { $pkgList.SetItemChecked($i, $false) } }.GetNewClosure())
    $installBtn.Add_Click({
        $selected = @(foreach ($i in $pkgList.CheckedIndices) { $packages[$i].Id })
        if ($selected.Count -eq 0) {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_pick_pkg'), (T 'title_pick_need')); return
        }
        if ([Windows.Forms.MessageBox]::Show((T 'msg_confirm_install' @($selected.Count)), (T 'title_confirm_install'), 'YesNo', 'Question') -eq 'Yes') {
            & $OnStartJob @{ action = 'install'; packages = $selected; language = (Get-UiLanguage) }
        }
    }.GetNewClosure())

    $applyLanguage = {
        Set-CardHeaderText $resHdr (T 'res_hdr_title') (T 'res_hdr_sub')
        $lbl1.Text = T 'lbl_res_src'
        $srcBtn.Text = T 'btn_pick_backup'
        $lbl2.Text = T 'lbl_res_dst'
        $dstBtn.Text = T 'btn_pick_dst'
        $warn.Text = T 'lbl_res_warn'
        $restoreBtn.Text = T 'btn_start_restore'
        Set-CardHeaderText $instHdr (T 'inst_hdr_title') (T 'inst_hdr_sub')
        $selAll.Text = T 'btn_sel_all'
        $selNone.Text = T 'btn_sel_none'
        $installBtn.Text = T 'btn_start_install'
    }.GetNewClosure()

    return @{
        Views         = @{ folder = $resPanel; install = $instPanel }
        RestoreButton = $restoreBtn
        InstallButton = $installBtn
        ApplyLanguage = $applyLanguage
    }
}
