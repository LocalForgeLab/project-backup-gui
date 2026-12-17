$ErrorActionPreference = 'Stop'
$dataRoot = if ($env:PROJECT_BACKUP_DATA_DIR) { $env:PROJECT_BACKUP_DATA_DIR } else { $PSScriptRoot }
try {
    . (Join-Path $PSScriptRoot 'i18n_data.ps1')
    . (Join-Path $PSScriptRoot 'i18n.ps1')
    . (Join-Path $PSScriptRoot 'gui.ps1')
} catch {
    $message = $_.Exception.Message
    $logPath = Join-Path $dataRoot 'logs\startup_errors.log'
    try {
        New-Item -ItemType Directory -Path (
            Split-Path -Parent $logPath
        ) -Force | Out-Null
        $entry = "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz') $message"
        Add-Content -LiteralPath $logPath -Value $entry -Encoding UTF8
    } catch {
        $failMsg = if (Get-Command T -ErrorAction SilentlyContinue) { T 'startup_log_fail' @($_.Exception.Message) } else { "로그 저장 실패: $($_.Exception.Message)" }
        $message += "`r`n$failMsg"
    }
    Add-Type -AssemblyName System.Windows.Forms
    $errTitle = if (Get-Command T -ErrorAction SilentlyContinue) { T 'startup_err_title' } else { 'GUI 시작 오류' }
    [void][Windows.Forms.MessageBox]::Show($message, $errTitle)
    exit 1
}
