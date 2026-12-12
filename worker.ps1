param(
    [Parameter(Mandatory = $true)]
    [string]$ConfigPath
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
. (Join-Path $PSScriptRoot 'i18n_data.ps1')
. (Join-Path $PSScriptRoot 'i18n.ps1')
. (Join-Path $PSScriptRoot 'incremental.ps1')

function Write-Status([string]$Message) {
    Write-Output $Message
}

function Copy-WithRobocopy(
    [string]$Source,
    [string]$Destination,
    [string[]]$ExtraArguments
) {
    Write-Status (T 'w_copy' @($Source, $Destination))
    $arguments = @(
        $Source, $Destination
    ) + $ExtraArguments + @(
        '/R:1', '/W:1', '/XJ', '/NP', '/NFL', '/NDL', '/NJH', '/NJS'
    )
    & robocopy.exe @arguments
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
    $CopyArgs, $EnvArgs, $ExcludedDirs, $ExcludedFiles) {
    New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    $useInc = $false
    if ($null -ne $Config.PSObject.Properties['incremental']) {
        $useInc = [bool]$Config.incremental
    }

    $didIncremental = $false
    if ($useInc) {
        $didIncremental = Invoke-IncrementalBackup $Sources $Destination $ExcludedDirs $ExcludedFiles 5
    }

    if (-not $didIncremental) {
        Write-Status (T 'w_full_backup' @($Destination))
        if ($Sources.Count -eq 1) {
            Copy-WithRobocopy $Sources[0] (Join-Path $Destination 'project') $CopyArgs
            Copy-WithRobocopy $Sources[0] (Join-Path $Destination 'env_keys') $EnvArgs
        } else {
            $used = @{}
            foreach ($source in $Sources) {
                $sub = Get-SafeSubfolderName $source $used
                Copy-WithRobocopy $source (Join-Path (Join-Path $Destination 'project') $sub) $CopyArgs
                Copy-WithRobocopy $source (Join-Path (Join-Path $Destination 'env_keys') $sub) $EnvArgs
            }
        }
        $snap = Get-SourceSnapshot $Sources $ExcludedDirs $ExcludedFiles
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

    $idx = 0
    foreach ($destination in $destinations) {
        $idx++
        Write-Status (T 'w_target_step' @($idx, $destinations.Count, $destination))
        Start-BackupToTarget $sources $destination $Config $copyArguments $envArguments $excluded $excludedFiles
    }
    Write-Status (T 'w_backup_done')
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
    exit 0
} catch {
    [Console]::Error.WriteLine((T 'w_err_prefix' @($_.Exception.Message)))
    exit 1
}
