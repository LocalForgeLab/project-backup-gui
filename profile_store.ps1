function Save-BackupProfile([string]$Path, $Data) {
    if (Get-Command Save-JsonAtomic -ErrorAction SilentlyContinue) {
        Save-JsonAtomic $Path $Data 4 $true
        return
    }
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $json = ConvertTo-Json -InputObject $Data -Depth 4
    [IO.File]::WriteAllText($Path, $json, (New-Object Text.UTF8Encoding($true)))
}

function Load-BackupProfile([string]$Path) {
    if (Get-Command Read-JsonWithRecovery -ErrorAction SilentlyContinue) {
        return (Read-JsonWithRecovery $Path)
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $null }
    try {
        $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) { return $null }
        return ($raw | ConvertFrom-Json)
    } catch {
        return $null
    }
}

function Format-FullSettingsReport($Data) {
    $freqText = if ($Data.schedule.frequency -eq '매주' -or $Data.schedule.frequency -ieq 'weekly') { T 'freq_weekly' } else { T 'freq_daily' }
    $langText = if ($Data.PSObject.Properties['language']) { Get-UiLanguageName ([string]$Data.language) } else { Get-UiLanguageName }
    $scheduledIncremental = [bool]$Data.incremental
    if ($null -ne $Data.schedule.PSObject.Properties['incremental']) {
        $scheduledIncremental = [bool]$Data.schedule.incremental
    }
    return @(
        (T 'report_title')
        (T 'report_exported_at' @($Data.exportedAt))
        (T 'report_theme' @((Get-ThemeDisplayName ([string]$Data.theme))))
        (T 'report_lang' @($langText))
        (T 'report_opts' @($Data.incremental, $Data.includeSettings, $Data.skipExcludes))
        ''
        (T 'report_sources_hdr' @($Data.sources.Count))
        ($Data.sources | ForEach-Object { "  - $_" })
        ''
        (T 'report_excludes_hdr' @($Data.excludes.Count))
        ($Data.excludes | ForEach-Object { "  - $_" })
        ''
        (T 'report_exc_files_hdr' @($Data.excludeFiles.Count))
        ($Data.excludeFiles | ForEach-Object { "  - $_" })
        ''
        (T 'report_dests_hdr' @($Data.destinations.Count))
        ($Data.destinations | ForEach-Object { "  - $_" })
        ''
        (T 'report_sched_hdr')
        (T 'report_sched_line' @($freqText, $Data.schedule.day, $Data.schedule.time))
        (if ($scheduledIncremental) { T 'btn_mode_inc' } else { T 'btn_mode_full' })
        (T 'report_sched_status' @($Data.schedule.registered))
    ) -join "`r`n"
}

function Export-FullSettingsDialog($OwnerForm, $BackupCtrls, $ScheduleCtrls, [string]$ThemeName) {
    $d = New-Object Windows.Forms.SaveFileDialog
    $d.Title = T 'dlg_export_all'
    $d.Filter = T 'filter_all_settings'
    $d.FileName = 'backup_all_settings_' + (Get-Date -Format 'yyyyMMdd_HHmmss')
    if ($d.ShowDialog($OwnerForm) -eq 'OK') {
        $data = & $BackupCtrls.ExportState
        $data.theme = $ThemeName
        $data.language = Get-UiLanguage
        $data.schedule = & $ScheduleCtrls.ExportSchedule
        $data.exportedAt = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        if ([IO.Path]::GetExtension($d.FileName) -ieq '.txt') {
            [IO.File]::WriteAllText($d.FileName, (Format-FullSettingsReport $data), (New-Object Text.UTF8Encoding($true)))
        } else {
            Save-BackupProfile $d.FileName $data
        }
        [void][Windows.Forms.MessageBox]::Show((T 'msg_export_all_ok' @($d.FileName)), (T 'title_export_ok'))
    }
    $d.Dispose()
}

function Import-FullSettingsDialog($OwnerForm, $BackupCtrls, $ScheduleCtrls, $Themes,
    [scriptblock]$OnSelectTheme, [scriptblock]$OnSelectLanguage, [scriptblock]$OnUpdated) {
    $d = New-Object Windows.Forms.OpenFileDialog
    $d.Title = T 'dlg_import_all'; $d.Filter = T 'filter_json'
    if ($d.ShowDialog($OwnerForm) -eq 'OK') {
        $loaded = Load-BackupProfile $d.FileName
        if ($null -eq $loaded) {
            [void][Windows.Forms.MessageBox]::Show((T 'msg_invalid_json'), (T 'title_load_err'))
        } else {
            & $BackupCtrls.ApplyState $loaded
            if ($null -ne $loaded.PSObject.Properties['schedule']) { & $ScheduleCtrls.ApplySchedule $loaded.schedule }
            if ($null -ne $loaded.PSObject.Properties['theme'] -and $Themes.Contains([string]$loaded.theme)) {
                & $OnSelectTheme ([string]$loaded.theme)
            }
            if ($null -ne $loaded.PSObject.Properties['language'] -and $OnSelectLanguage) {
                & $OnSelectLanguage ([string]$loaded.language)
            }
            & $OnUpdated
            [void][Windows.Forms.MessageBox]::Show((T 'msg_import_all_ok'), (T 'title_import_ok'))
        }
    }
    $d.Dispose()
}

function Reset-AllSettings($OwnerForm, [string]$ProfilePath, $BackupCtrls,
    $ScheduleCtrls, [scriptblock]$OnSelectTheme, [scriptblock]$OnSelectLanguage, [scriptblock]$OnUpdated) {
    $msg = T 'msg_reset_confirm'
    if ([Windows.Forms.MessageBox]::Show($msg, (T 'title_reset_confirm'), 'YesNo', 'Warning') -ne 'Yes') {
        return
    }
    if (Test-Path -LiteralPath $ProfilePath -PathType Leaf) {
        Remove-Item -LiteralPath $ProfilePath -Force
    }
    $defaults = [PSCustomObject]@{
        sources         = @()
        destinations    = @()
        excludeFiles    = @()
        excludes        = @('node_modules', '.venv', '__pycache__', 'build', '.dart_tool', 'dist', '.next')
        incremental     = $true
        includeSettings = $true
        skipExcludes    = $false
    }
    & $BackupCtrls.ApplyState $defaults
    & $ScheduleCtrls.ApplySchedule ([PSCustomObject]@{
        frequency = '매일'
        day = 'MON'
        time = '00:00'
        incremental = $true
    })
    & $OnSelectTheme '다크'
    if ($OnSelectLanguage) { & $OnSelectLanguage 'ko' }
    & $OnUpdated
    [void][Windows.Forms.MessageBox]::Show((T 'msg_reset_done'), (T 'title_reset_done'))
}
