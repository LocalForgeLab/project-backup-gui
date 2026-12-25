function Get-DefaultLogRoot {
    $documents = [Environment]::GetFolderPath([Environment+SpecialFolder]::MyDocuments)
    if ([string]::IsNullOrWhiteSpace($documents)) {
        $documents = Join-Path $env:USERPROFILE 'Documents'
    }
    return Join-Path $documents 'ProjectBackUP\logs'
}

function Initialize-LogRoot([string]$LegacyRoot) {
    $defaultRoot = Get-DefaultLogRoot
    New-Item -ItemType Directory -Path $defaultRoot -Force | Out-Null
    if ($LegacyRoot -and (Test-Path -LiteralPath $LegacyRoot -PathType Container) -and
        ([IO.Path]::GetFullPath($LegacyRoot) -ne [IO.Path]::GetFullPath($defaultRoot))) {
        Get-ChildItem -LiteralPath $LegacyRoot -Directory -ErrorAction SilentlyContinue |
            ForEach-Object {
                $target = Join-Path $defaultRoot $_.Name
                if (-not (Test-Path -LiteralPath $target)) {
                    Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse -Force
                }
            }
    }
    return $defaultRoot
}

function Resolve-LogRoot([string]$ConfiguredRoot, [string]$LegacyRoot) {
    $targetRoot = $null
    if (-not [string]::IsNullOrWhiteSpace($ConfiguredRoot)) {
        $targetRoot = [string]$ConfiguredRoot
    } else {
        $targetRoot = Get-DefaultLogRoot
    }
    New-Item -ItemType Directory -Path $targetRoot -Force | Out-Null
    if ($LegacyRoot -and (Test-Path -LiteralPath $LegacyRoot -PathType Container) -and
        ([IO.Path]::GetFullPath($LegacyRoot) -ne [IO.Path]::GetFullPath($targetRoot))) {
        Get-ChildItem -LiteralPath $LegacyRoot -Directory -ErrorAction SilentlyContinue |
            ForEach-Object {
                $target = Join-Path $targetRoot $_.Name
                if (-not (Test-Path -LiteralPath $target)) {
                    Copy-Item -LiteralPath $_.FullName -Destination $target -Recurse -Force
                }
            }
    }
    return $targetRoot
}

function Write-JobStatus([string]$JobDir, [string]$Message) {
    $time = Get-Date -Format 'yyyy-MM-dd HH:mm:ss zzz'
    Add-Content -LiteralPath (Join-Path $JobDir 'status.log') `
        -Value "[$time] $Message" -Encoding UTF8
}

function New-JobLogDirectory([string]$Root, [string]$Action) {
    New-Item -ItemType Directory -Path $Root -Force | Out-Null
    $name = (Get-Date -Format 'yyyyMMdd_HHmmss_fff') + '_' +
        [guid]::NewGuid().ToString('N')
    $directory = Join-Path $Root $name
    New-Item -ItemType Directory -Path $directory -ErrorAction Stop | Out-Null
    $msg = if (Get-Command T -ErrorAction SilentlyContinue) { T 'log_job_started' @($Action) } else { "작업 시작: $Action" }
    Write-JobStatus $directory $msg
    return $directory
}

function Read-SharedLogText([string[]]$Paths) {
    $output = ''
    foreach ($path in $Paths) {
        if ($path -and (Test-Path -LiteralPath $path -PathType Leaf)) {
            $stream = [IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
            $reader = New-Object IO.StreamReader($stream, [Text.Encoding]::UTF8)
            try { $output += $reader.ReadToEnd() } finally { $reader.Dispose() }
        }
    }
    return $output
}

function Resolve-LogActionLabel([string]$RawAction) {
    if (-not (Get-Command T -ErrorAction SilentlyContinue)) { return $RawAction }
    switch ($RawAction) {
        'backup'           { return (T 'log_action_backup') }
        'restore'          { return (T 'log_action_restore') }
        'install'          { return (T 'log_action_install') }
        'scheduled_backup' { return (T 'log_action_scheduled') }
        default            { return $RawAction }
    }
}

function Get-RecentJobLogs([string]$LogRoot, [int]$MaxCount = 12) {
    if (-not (Test-Path -LiteralPath $LogRoot -PathType Container)) { return @() }
    $dirs = @(
        Get-ChildItem -LiteralPath $LogRoot -Directory |
            Where-Object { $_.Name -match '^\d{8}_\d{6}' } |
            Sort-Object Name -Descending |
            Select-Object -First $MaxCount
    )
    $list = @()
    $hasT = [bool](Get-Command T -ErrorAction SilentlyContinue)
    foreach ($d in $dirs) {
        $action = if ($hasT) { T 'log_action_job' } else { '작업' }
        $state = if ($hasT) { T 'log_state_running' } else { '진행/중단' }

        $cfgFile = Join-Path $d.FullName 'config.json'
        if (Test-Path -LiteralPath $cfgFile -PathType Leaf) {
            try {
                $cfgObj = (Get-Content -LiteralPath $cfgFile -Raw -Encoding UTF8) | ConvertFrom-Json
                if ($null -ne $cfgObj.PSObject.Properties['action'] -and $cfgObj.action) {
                    $action = Resolve-LogActionLabel ([string]$cfgObj.action)
                }
            } catch {}
        }

        $hasResultMarker = $false
        $resultFile = Join-Path $d.FullName 'result.json'
        if (Test-Path -LiteralPath $resultFile -PathType Leaf) {
            try {
                $resObj = if (Get-Command Read-JsonWithRecovery -ErrorAction SilentlyContinue) {
                    Read-JsonWithRecovery $resultFile
                } else {
                    (Get-Content -LiteralPath $resultFile -Raw -Encoding UTF8) | ConvertFrom-Json
                }
                if ($null -ne $resObj -and $null -ne $resObj.PSObject.Properties['exitCode']) {
                    $c = [int]$resObj.exitCode
                    $state = if ($c -eq 0) {
                        if ($hasT) { T 'log_state_ok' } else { '성공' }
                    } else {
                        if ($hasT) { T 'log_state_fail' @($c) } else { "실패($c)" }
                    }
                    $hasResultMarker = $true
                }
            } catch {}
        }

        $stFile = Join-Path $d.FullName 'status.log'
        if (Test-Path -LiteralPath $stFile -PathType Leaf) {
            $lines = @(Get-Content -LiteralPath $stFile -Encoding UTF8 -ErrorAction SilentlyContinue)
            foreach ($l in $lines) {
                if ($l -match 'scheduled_backup') {
                    $action = Resolve-LogActionLabel 'scheduled_backup'
                } elseif ($action -eq (T 'log_action_job') -and $l -match '\]\s*[^:]+:\s*(.+)$') {
                    $action = Resolve-LogActionLabel $Matches[1].Trim()
                }
                if (-not $hasResultMarker -and $l -match '(?::\s*|Code\s*:?\s*|코드\s*:?\s*)(\d+)\)?\s*$') {
                    $c = [int]$Matches[1]
                    $state = if ($c -eq 0) {
                        if ($hasT) { T 'log_state_ok' } else { '성공' }
                    } else {
                        if ($hasT) { T 'log_state_fail' @($c) } else { "실패($c)" }
                    }
                }
            }
        }
        $runningState = if ($hasT) { T 'log_state_running' } else { '진행/중단' }
        if (-not $hasResultMarker -and $state -eq $runningState) {
            $progressFile = Join-Path $d.FullName 'progress.txt'
            $lockFile = Join-Path $d.FullName 'running.lock'
            $progress = 0
            $hasProgress = $false
            if (Test-Path -LiteralPath $progressFile -PathType Leaf) {
                $hasProgress = [int]::TryParse(
                    ((Get-Content -LiteralPath $progressFile -Raw -Encoding UTF8 -ErrorAction SilentlyContinue).Trim()),
                    [ref]$progress
                )
            }
            if ($hasProgress -and $progress -ge 100 -and
                -not (Test-Path -LiteralPath $lockFile -PathType Leaf)) {
                $state = if ($hasT) { T 'log_state_ok' } else { '성공' }
            }
        }
        $ts = $d.Name.Substring(4,2) + '-' + $d.Name.Substring(6,2) + ' ' +
            $d.Name.Substring(9,2) + ':' + $d.Name.Substring(11,2)
        $list += @{
            Label = "$ts | $action | $state"
            Dir   = $d.FullName
        }
    }
    return $list
}
