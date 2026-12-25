param(
    [Parameter(Mandatory = $true)]
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
. (Join-Path $PSScriptRoot 'i18n_data.ps1')
. (Join-Path $PSScriptRoot 'i18n.ps1')
. (Join-Path $PSScriptRoot 'atomic_io.ps1')
. (Join-Path $PSScriptRoot 'preflight.ps1')
. (Join-Path $PSScriptRoot 'incremental.ps1')
. (Join-Path $PSScriptRoot 'sleep_guard.ps1')

function Write-Status([string]$Message) {
    Write-Output $Message
}

$script:JobDir = Split-Path -Parent $ConfigPath
$script:ProgressPath = Join-Path $script:JobDir 'progress.txt'
$script:ProgressDetailPath = Join-Path $script:JobDir 'progress_detail.json'
$script:StopFlagPath = Join-Path $script:JobDir 'stop.flag'
$script:LockPath = Join-Path $script:JobDir 'running.lock'
$script:SleepGuardStatusPath = Join-Path $script:JobDir 'sleep_guard.status'
$script:ProgressStartedUtc = [DateTime]::UtcNow
$script:ProgressTotalBytes = [long]0
$script:ProgressCopiedBytes = [long]0
$script:ProgressCurrentPath = ''

function Test-StopRequested {
    return (Test-Path -LiteralPath $script:StopFlagPath -PathType Leaf)
}

function Write-JobProgress([int]$Percent) {
    $pct = [Math]::Max(0, [Math]::Min(100, $Percent))
    try {
        [IO.File]::WriteAllText($script:ProgressPath, "$pct", (New-Object Text.UTF8Encoding($false)))
    } catch {}
}

function Write-JobProgressDetail([int]$Percent) {
    Write-JobProgress $Percent
    $elapsed = [Math]::Max(0, [int]([DateTime]::UtcNow - $script:ProgressStartedUtc).TotalSeconds)
    $copied = [Math]::Max(0, [long]$script:ProgressCopiedBytes)
    $total = [Math]::Max(0, [long]$script:ProgressTotalBytes)
    $detail = [ordered]@{
        percent = [Math]::Max(0, [Math]::Min(100, $Percent))
        copiedBytes = $copied
        totalBytes = $total
        currentPath = [string]$script:ProgressCurrentPath
        elapsedSeconds = $elapsed
    }
    try {
        [IO.File]::WriteAllText(
            $script:ProgressDetailPath,
            (ConvertTo-Json -InputObject $detail -Compress),
            (New-Object Text.UTF8Encoding($false))
        )
    } catch {}
}

function Write-SleepGuardStatus([string]$State) {
    try {
        [IO.File]::WriteAllText($script:SleepGuardStatusPath, $State, (New-Object Text.UTF8Encoding($false)))
    } catch {}
}

function Copy-WithRobocopy(
    [string]$Source,
    [string]$Destination,
    [string[]]$ExtraArguments,
    [int]$TotalFiles = 0,
    [int]$BasePct = 0,
    [int]$SpanPct = 100,
    $ProgressState = $null
) {
    Write-Status (T 'w_copy' @($Source, $Destination))
    if ($TotalFiles -gt 0) {
        $arguments = @($Source, $Destination) + $ExtraArguments + @(
            '/R:2', '/W:2', '/XJ', '/NP', '/NDL', '/NJH', '/NJS', '/NC', '/BYTES'
        )
        $lastTick = [Environment]::TickCount
        & robocopy.exe @arguments | ForEach-Object {
            if (Test-StopRequested) { throw '__USER_STOP__' }
            if (-not [string]::IsNullOrWhiteSpace($_)) {
                if ($_ -match '^\s*(\d+)\s+(.+?)\s*$') {
                    $copiedSize = [long]$Matches[1]
                    $script:ProgressCopiedBytes += $copiedSize
                    $script:ProgressCurrentPath = $Matches[2].Trim()
                    if ($null -ne $ProgressState) { $ProgressState.Bytes += $copiedSize }
                }
                if ($null -ne $ProgressState) {
                    $ProgressState.Done++
                    $done = $ProgressState.Done
                } else {
                    $done = 1
                }
                if ([Environment]::TickCount - $lastTick -ge 250) {
                    $lastTick = [Environment]::TickCount
                    $ratio = [Math]::Min(0.98, $done / [double]$TotalFiles)
                    Write-JobProgressDetail ($BasePct + [int]($ratio * $SpanPct))
                }
            }
        }
    } else {
        $arguments = @($Source, $Destination) + $ExtraArguments + @(
            '/R:2', '/W:2', '/XJ', '/NP', '/NFL', '/NDL', '/NJH', '/NJS'
        )
        & robocopy.exe @arguments
    }
    $code = $LASTEXITCODE
    if ($code -ge 8) {
        throw (T 'w_copy_fail' @($code, $Source))
    }
}

function Assert-SeparatePaths([string]$Source, [string]$Destination) {
    $sourceFull = [IO.Path]::GetFullPath($Source).TrimEnd('\') + '\'
    $targetFull = [IO.Path]::GetFullPath($Destination).TrimEnd('\') + '\'
    $comparison = [StringComparison]::OrdinalIgnoreCase
    if ($sourceFull.StartsWith($targetFull, $comparison) -or
        $targetFull.StartsWith($sourceFull, $comparison)) {
        throw (T 'w_err_overlap')
    }
}

function Resolve-BackupSources($Config) {
    $raw = @()
    if ($null -ne $Config.PSObject.Properties['sources']) {
        $raw = @($Config.sources)
    } elseif ($null -ne $Config.PSObject.Properties['source']) {
        $raw = @($Config.source)
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $list = [System.Collections.Generic.List[string]]::new()
    foreach ($item in $raw) {
        $val = ([string]$item).Trim()
        if ($val -and $seen.Add($val)) { [void]$list.Add($val) }
    }
    if ($list.Count -eq 0) { throw (T 'w_err_need_src') }
    return @($list)
}

function Get-SafeSubfolderName([string]$Path, $UsedNames) {
    $clean = $Path.TrimEnd('\', '/')
    $leaf = Split-Path -Leaf $clean
    if ([string]::IsNullOrWhiteSpace($leaf) -or $leaf -match '^[A-Za-z]:$') {
        $leaf = 'Drive_' + ($clean.Substring(0, 1))
    }
    $name = $leaf
    $n = 2
    while ($UsedNames.ContainsKey($name.ToLowerInvariant())) {
        $name = "${leaf}_$n"
        $n++
    }
    $UsedNames[$name.ToLowerInvariant()] = $true
    return $name
}

function Resolve-BackupDestinations($Config) {
    $raw = @()
    if ($null -ne $Config.PSObject.Properties['destinations']) {
        $raw = @($Config.destinations)
    } elseif ($null -ne $Config.PSObject.Properties['destination']) {
        $raw = @($Config.destination)
    }
    $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $list = [System.Collections.Generic.List[string]]::new()
    foreach ($item in $raw) {
        $val = ([string]$item).Trim()
        if ($val -and $seen.Add($val)) { [void]$list.Add($val) }
    }
    if ($list.Count -eq 0) { throw (T 'w_err_need_dest') }
    return @($list)
}

function Start-BackupToTarget([string[]]$Sources, [string]$Destination, $Config,
    $CopyArgs, $EnvArgs, $ExcludedDirs, $ExcludedFiles,
    [int]$BasePct = 0, [int]$SpanPct = 100, $PreSnapshot = $null) {
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    $useInc = $false
    if ($null -ne $Config.PSObject.Properties['incremental']) {
        $useInc = [bool]$Config.incremental
    }

    $didIncremental = $false
    if ($useInc) {
        $didIncremental = Invoke-IncrementalBackup $Sources $Destination `
            $ExcludedDirs $ExcludedFiles 5 $BasePct $SpanPct $PreSnapshot
    }

    if (-not $didIncremental) {
        Write-Status (T 'w_full_backup' @($Destination))
        $snap = if ($null -ne $PreSnapshot) { $PreSnapshot } else {
            Get-SourceSnapshot $Sources $ExcludedDirs $ExcludedFiles
        }
        $totalFiles = [Math]::Max(1, $snap.Count)
        $progState = @{ Done = 0; Bytes = [long]0 }
        if ($Sources.Count -eq 1) {
            Copy-WithRobocopy $Sources[0] (Join-Path $Destination 'project') `
                $CopyArgs $totalFiles $BasePct $SpanPct $progState
            Copy-WithRobocopy $Sources[0] (Join-Path $Destination 'env_keys') $EnvArgs
        } else {
            $used = @{}
            foreach ($source in $Sources) {
                $sub = Get-SafeSubfolderName $source $used
                Copy-WithRobocopy $source (Join-Path (Join-Path $Destination 'project') $sub) `
                    $CopyArgs $totalFiles $BasePct $SpanPct $progState
                Copy-WithRobocopy $source (Join-Path (Join-Path $Destination 'env_keys') $sub) $EnvArgs
            }
        }
        Write-JobProgress ($BasePct + [int]($SpanPct * 0.98))
        Save-BackupManifest $Destination $snap
    } elseif ($useInc) {
        if ($Sources.Count -eq 1) {
            Copy-WithRobocopy $Sources[0] (Join-Path $Destination 'env_keys') $EnvArgs
        } else {
            $used = @{}
            foreach ($source in $Sources) {
                $sub = Get-SafeSubfolderName $source $used
                Copy-WithRobocopy $source (Join-Path (Join-Path $Destination 'env_keys') $sub) $EnvArgs
            }
        }
    }
    if ($Config.includeSettings) {
        $codeUser = Join-Path $env:APPDATA 'Code\User'
        $settings = Join-Path $Destination 'ide_settings'
        foreach ($file in @('settings.json', 'keybindings.json')) {
            $path = Join-Path $codeUser $file
            if (Test-Path -LiteralPath $path -PathType Leaf) {
                New-Item -ItemType Directory -Path $settings -Force | Out-Null
                Copy-Item -LiteralPath $path -Destination (Join-Path $settings ('vscode_' + $file)) -Force
                Write-Status (T 'w_copy_cfg' @($path))
            }
        }
        foreach ($folder in @(
            @{ Source = (Join-Path $codeUser 'snippets'); Name = 'vscode_snippets' },
            @{ Source = (Join-Path $env:USERPROFILE '.claude'); Name = '.claude' }
        )) {
            if (Test-Path -LiteralPath $folder.Source -PathType Container) {
                Copy-WithRobocopy $folder.Source (Join-Path $settings $folder.Name) @('/E')
            }
        }
    }
}

function Start-Backup($Config) {
    $sources = @(Resolve-BackupSources $Config)
    $destinations = @(Resolve-BackupDestinations $Config)
    $codeUser = Join-Path $env:APPDATA 'Code\User'
    foreach ($destination in $destinations) {
        foreach ($source in $sources) {
            if (-not (Test-Path -LiteralPath $source -PathType Container)) {
                throw (T 'w_err_no_src' @($source))
            }
            Assert-SeparatePaths $source $destination
        }
        if ($Config.includeSettings) {
            foreach ($folder in @((Join-Path $codeUser 'snippets'), (Join-Path $env:USERPROFILE '.claude'))) {
                if (Test-Path -LiteralPath $folder -PathType Container) { Assert-SeparatePaths $folder $destination }
            }
        }
    }

    $skipExcludes = $false
    if ($null -ne $Config.PSObject.Properties['skipExcludes']) {
        $skipExcludes = [bool]$Config.skipExcludes
    }
    $excluded = @('node_modules', '.venv', '__pycache__', 'build', '.dart_tool', 'dist', '.next')
    if ($skipExcludes) {
        $excluded = @()
    } elseif ($null -ne $Config.PSObject.Properties['excludes']) {
        $excluded = @($Config.excludes | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -ne '' })
    }
    $copyArguments = @('/E'); $envArguments = @('.env', '/E')
    if ($excluded.Count -gt 0) { $copyArguments += @('/XD') + $excluded; $envArguments += @('/XD') + $excluded }
    $excludedFiles = @()
    if (-not $skipExcludes -and $null -ne $Config.PSObject.Properties['excludeFiles']) {
        $excludedFiles = @($Config.excludeFiles | ForEach-Object { ([string]$_).Trim() } | Where-Object { $_ -ne '' })
    }
    if ($excludedFiles.Count -gt 0) { $copyArguments += @('/XF') + $excludedFiles; $envArguments += @('/XF') + $excludedFiles }

    $sleepActive = Enable-SleepPrevention
    if ($sleepActive) {
        Write-SleepGuardStatus 'enabled'
        Write-Status (T 'w_sleep_on')
    } else {
        Write-SleepGuardStatus 'unavailable'
        Write-Status (T 'w_sleep_unavailable')
    }
    try { [IO.File]::WriteAllText($script:LockPath, (Get-Date -Format 'o')) } catch {}
    Register-PowerMonitor (Join-Path $script:JobDir 'status.log')
    try {
        $snap = Get-SourceSnapshot $sources $excluded $excludedFiles
        $totalBytes = Get-SnapshotTotalBytes $snap
        $script:ProgressTotalBytes = if ($totalBytes -gt 0) { $totalBytes * $destinations.Count } else { 0 }
        Write-JobProgressDetail 0
        $failedTargets = [System.Collections.Generic.List[string]]::new()
        $okCount = 0
        $idx = 0
        foreach ($destination in $destinations) {
            if (Test-StopRequested) { throw '__USER_STOP__' }
            $idx++
            $basePct = [int]((($idx - 1) * 100) / $destinations.Count)
            $nextPct = [int](($idx * 100) / $destinations.Count)
            $spanPct = [Math]::Max(1, $nextPct - $basePct)
            Write-Status (T 'w_target_step' @($idx, $destinations.Count, $destination))
            try {
                if ($script:PowerResumeFlag) {
                    [void](Wait-DriveReconnect $destination 10)
                    $script:PowerResumeFlag = $false
                }
                $hasBase = Test-Path -LiteralPath (Join-Path $destination 'project') -PathType Container
                $hasManifest = Test-Path -LiteralPath (Join-Path $destination '.backup_manifest.json') -PathType Leaf
                $reqBytes = if ($hasBase -or ([bool]$Config.incremental -and $hasManifest)) { [long]0 } else { $totalBytes }
                $ready = Test-DestinationReady $destination $reqBytes
                if (-not $ready.Ok) {
                    [void](Wait-DriveReconnect $destination 5)
                    $ready = Test-DestinationReady $destination $reqBytes
                }
                if (-not $ready.Ok) { throw $ready.Reason }
                Start-BackupToTarget $sources $destination $Config $copyArguments $envArguments `
                    $excluded $excludedFiles $basePct $spanPct $snap
                $minimumCopied = [long]($totalBytes * $idx)
                if ($script:ProgressCopiedBytes -lt $minimumCopied) {
                    $script:ProgressCopiedBytes = $minimumCopied
                }
                $script:ProgressCurrentPath = $destination
                Write-JobProgressDetail $nextPct
                $okCount++
            } catch {
                if ($_.Exception.Message -eq '__USER_STOP__') { throw }
                $errMsg = $_.Exception.Message
                Write-Status "[오류] 저장 위치 실패 ($destination): $errMsg"
                [void]$failedTargets.Add("$destination ($errMsg)")
            }
        }
        Write-Status "=== 백업 요약: 성공 $okCount / 전체 $($destinations.Count) ==="
        if ($failedTargets.Count -gt 0) {
            throw ("일부 저장 위치 백업 실패: " + ($failedTargets -join '; '))
        }
        $script:ProgressCopiedBytes = $script:ProgressTotalBytes
        Write-JobProgressDetail 100
        Write-Status (T 'w_backup_done')
    } catch {
        if ($_.Exception.Message -eq '__USER_STOP__') {
            Write-Status '[안내] 사용자 요청으로 백업을 안전하게 중지했습니다.'
            throw '사용자 요청에 의해 백업이 중지되었습니다.'
        }
        throw
    } finally {
        Unregister-PowerMonitor
        if (Test-Path -LiteralPath $script:LockPath -PathType Leaf) {
            Remove-Item -LiteralPath $script:LockPath -Force -ErrorAction SilentlyContinue
        }
        if ($sleepActive) {
            if (Disable-SleepPrevention) {
                Write-SleepGuardStatus 'restored'
                Write-Status (T 'w_sleep_off')
            } else {
                Write-SleepGuardStatus 'restore_failed'
                Write-Status (T 'w_sleep_restore_failed')
            }
        }
    }
}

function Start-Installation($Config) {
    if (-not (Get-Command winget.exe -ErrorAction SilentlyContinue)) {
        throw (T 'w_no_winget')
    }
    $allowed = @(
        '7zip.7zip', 'Git.Git', 'OpenJS.NodeJS.LTS', 'Python.Python.3.12',
        'Microsoft.VCRedist.2015+.x64', 'KhronosGroup.VulkanSDK',
        'Microsoft.VisualStudioCode', 'Microsoft.PowerShell',
        'Microsoft.WindowsTerminal', 'Gyan.FFmpeg',
        'BurntSushi.ripgrep.MSVC', 'voidtools.Everything'
    )
    $packages = @($Config.packages)
    if ($packages.Count -eq 0) {
        throw (T 'w_need_pkg')
    }
    $failed = New-Object System.Collections.Generic.List[string]
    foreach ($package in $packages) {
        if ($package -notin $allowed) {
            throw (T 'w_bad_pkg' @($package))
        }
        Write-Status (T 'w_inst_start' @($package))
        & winget.exe install --id $package -e --accept-package-agreements `
            --accept-source-agreements --disable-interactivity
        $code = $LASTEXITCODE
        if ($code -ne 0) {
            Write-Status (T 'w_inst_fail' @($package, $code))
            $failed.Add($package)
        } else {
            Write-Status (T 'w_inst_done' @($package))
        }
    }
    if ($failed.Count -gt 0) {
        throw (T 'w_inst_all_fail' @($failed -join ', '))
    }
    Write-Status (T 'w_inst_all_done')
}

function Start-Restore($Config) {
    $source = [string]$Config.source
    $destination = [string]$Config.destination
    if (-not (Test-Path -LiteralPath $source -PathType Container)) {
        throw (T 'w_res_no_src' @($source))
    }
    if ([string]::IsNullOrWhiteSpace($destination)) {
        throw (T 'w_res_need_dst')
    }
    Assert-SeparatePaths $source $destination
    New-Item -ItemType Directory -Path $destination -Force | Out-Null
    Copy-WithRobocopy $source $destination @('/E')
    Write-Status (T 'w_res_done')
}

$script:ResultPath = Join-Path $script:JobDir 'result.json'

function Write-JobResult([int]$ExitCode, [string]$ErrorMessage = '') {
    try {
        Save-JsonAtomic $script:ResultPath @{
            exitCode    = $ExitCode
            completedAt = (Get-Date -Format 'o')
            error       = $ErrorMessage
        } 3 $true
    } catch {}
}

try {
    $config = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 |
        ConvertFrom-Json
    if ($null -ne $config.PSObject.Properties['language'] -and $config.language) {
        Set-UiLanguage ([string]$config.language)
    }
    switch ($config.action) {
        'backup'  { Start-Backup $config }
        'restore' { Start-Restore $config }
        'install' { Start-Installation $config }
        default { throw (T 'w_bad_action' @($config.action)) }
    }
    Write-JobResult 0 ''
    exit 0
} catch {
    $errMsg = $_.Exception.Message
    [Console]::Error.WriteLine((T 'w_err_prefix' @($errMsg)))
    Write-JobResult 1 $errMsg
    exit 1
}
