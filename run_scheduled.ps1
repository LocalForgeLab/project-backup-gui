$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'i18n_data.ps1')
. (Join-Path $PSScriptRoot 'i18n.ps1')
. (Join-Path $PSScriptRoot 'log.ps1')
. (Join-Path $PSScriptRoot 'atomic_io.ps1')
. (Join-Path $PSScriptRoot 'profile_store.ps1')

$dataRoot = if ($env:PROJECT_BACKUP_DATA_DIR) { $env:PROJECT_BACKUP_DATA_DIR } else { $PSScriptRoot }
$profilePath = Join-Path $dataRoot 'backup_profile.json'
$prof = Load-BackupProfile $profilePath
$configuredLogRoot = if ($null -ne $prof -and $prof.PSObject.Properties['logRoot']) { [string]$prof.logRoot } else { $null }
$logRoot = Resolve-LogRoot $configuredLogRoot (Join-Path $dataRoot 'logs')
if ($null -ne $prof -and $null -ne $prof.PSObject.Properties['language'] -and $prof.language) {
    Set-UiLanguage ([string]$prof.language)
}
$jobDir = New-JobLogDirectory $logRoot 'scheduled_backup'

try {
    if ($null -eq $prof) { throw (T 'sched_no_profile') }
    $cfg = @{
        action          = 'backup'
        sources         = @($prof.sources)
        destinations    = @($prof.destinations)
        excludes        = @($prof.excludes)
        excludeFiles    = @($prof.excludeFiles)
        includeSettings = [bool]$prof.includeSettings
        incremental     = [bool]$prof.incremental
        skipExcludes    = [bool]$prof.skipExcludes
        language        = (Get-UiLanguage)
    }
    $cfgPath = Join-Path $jobDir 'config.json'
    $outPath = Join-Path $jobDir 'output.log'
    $errPath = Join-Path $jobDir 'error.log'
    Save-BackupProfile $cfgPath $cfg

    $worker = Join-Path $PSScriptRoot 'worker.ps1'
    $args = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$worker`"", '-ConfigPath', "`"$cfgPath`"")
    $p = Start-Process -FilePath 'powershell.exe' -ArgumentList $args -WindowStyle Hidden `
        -PassThru -RedirectStandardOutput $outPath -RedirectStandardError $errPath
    $null = $p.Handle
    $p.WaitForExit()
    Write-JobStatus $jobDir (T 'sched_exit_code' @($p.ExitCode))
    exit $p.ExitCode
} catch {
    Write-JobStatus $jobDir (T 'sched_err' @($_.Exception.Message))
    exit 1
}
