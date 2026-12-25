function Test-ExcludedDir([string]$DirPath, [string[]]$ExcludedDirs) {
    $full = [IO.Path]::GetFullPath($DirPath).TrimEnd('\')
    $name = Split-Path -Leaf $full
    foreach ($ex in $ExcludedDirs) {
        $pattern = ([string]$ex).Trim().TrimEnd('\')
        if (-not $pattern) { continue }
        if ($pattern.Contains('\') -or $pattern.Contains('/')) {
            $exFull = [IO.Path]::GetFullPath($pattern).TrimEnd('\')
            if ($full.Equals($exFull, 'OrdinalIgnoreCase') -or
                $full.StartsWith($exFull + '\', 'OrdinalIgnoreCase')) {
                return $true
            }
        } elseif ($name.Equals($pattern, 'OrdinalIgnoreCase')) {
            return $true
        }
    }
    return $false
}

function Test-ExcludedFile([string]$FilePath, [string]$FileName, [string[]]$ExcludedFiles) {
    foreach ($ex in $ExcludedFiles) {
        $p = ([string]$ex).Trim()
        if (-not $p) { continue }
        if ($p.Contains('\') -or $p.Contains('/')) {
            if ($FilePath -like $p) { return $true }
        } elseif ($FileName -like $p) {
            return $true
        }
    }
    return $false
}

function Collect-FilesRecursive([string]$Dir, [string]$Root, [string]$Prefix,
    [string[]]$ExcludedDirs, [string[]]$ExcludedFiles, $ResultList) {
    try {
        foreach ($f in [IO.Directory]::EnumerateFiles($Dir)) {
            $fname = [IO.Path]::GetFileName($f)
            if (Test-ExcludedFile $f $fname $ExcludedFiles) { continue }
            $rel = $f.Substring($Root.Length).TrimStart('\')
            $key = if ($Prefix) { Join-Path $Prefix $rel } else { $rel }
            $info = [IO.FileInfo]::new($f)
            [void]$ResultList.Add(@{
                Key  = $key
                Path = $f
                Size = [long]$info.Length
                Sig  = "$($info.LastWriteTimeUtc.Ticks)|$($info.Length)"
            })
        }
        foreach ($sub in [IO.Directory]::EnumerateDirectories($Dir)) {
            if (Test-ExcludedDir $sub $ExcludedDirs) { continue }
            $dInfo = [IO.DirectoryInfo]::new($sub)
            if ($dInfo.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            Collect-FilesRecursive $sub $Root $Prefix $ExcludedDirs $ExcludedFiles $ResultList
        }
    } catch [System.UnauthorizedAccessException] {
        Write-Status (T 'inc_no_access' @($Dir))
    }
}

function Get-SourceSnapshot([string[]]$Sources, [string[]]$ExcludedDirs, [string[]]$ExcludedFiles) {
    $list = [System.Collections.Generic.List[hashtable]]::new()
    if ($Sources.Count -eq 1) {
        $root = [IO.Path]::GetFullPath($Sources[0]).TrimEnd('\')
        Collect-FilesRecursive $root $root '' $ExcludedDirs $ExcludedFiles $list
    } else {
        $used = @{}
        foreach ($src in $Sources) {
            $root = [IO.Path]::GetFullPath($src).TrimEnd('\')
            $sub = Get-SafeSubfolderName $src $used
            Collect-FilesRecursive $root $root $sub $ExcludedDirs $ExcludedFiles $list
        }
    }
    return $list
}

function Save-BackupManifest([string]$Destination, $Snapshot) {
    $map = [ordered]@{}
    foreach ($item in $Snapshot) { $map[$item.Key] = $item.Sig }
    $path = Join-Path $Destination '.backup_manifest.json'
    if (Get-Command Save-JsonAtomic -ErrorAction SilentlyContinue) {
        Save-JsonAtomic $path $map 2 $false
    } else {
        $json = ConvertTo-Json -InputObject $map -Depth 2
        [IO.File]::WriteAllText($path, $json, (New-Object Text.UTF8Encoding($false)))
    }
}

function Get-IncrementalFolders([string]$Destination) {
    $items = @()
    foreach ($dir in (Get-ChildItem -LiteralPath $Destination -Directory -Filter '증분 *')) {
        if ($dir.Name -match '^증분\s+(\d+)$') {
            $items += @{ Num = [int]$Matches[1]; Dir = $dir }
        }
    }
    return @($items | Sort-Object { $_.Num })
}

function Invoke-IncrementalBackup([string[]]$Sources, [string]$Destination,
    [string[]]$ExcludedDirs, [string[]]$ExcludedFiles, [int]$MaxKeep = 5,
    [int]$BasePct = 0, [int]$SpanPct = 100, $PreSnapshot = $null) {
    $manifestPath = Join-Path $Destination '.backup_manifest.json'
    $baseProject = Join-Path $Destination 'project'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf) -or
        -not (Test-Path -LiteralPath $baseProject -PathType Container)) {
        return $false
    }

    $prevMap = @{}
    $obj = if (Get-Command Read-JsonWithRecovery -ErrorAction SilentlyContinue) {
        Read-JsonWithRecovery $manifestPath
    } else {
        $raw = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($raw)) { $null } else { $raw | ConvertFrom-Json }
    }
    if ($null -ne $obj) {
        foreach ($prop in $obj.PSObject.Properties) {
            $prevMap[$prop.Name] = [string]$prop.Value
        }
    }

    $snapshot = if ($null -ne $PreSnapshot) { $PreSnapshot } else {
        Get-SourceSnapshot $Sources $ExcludedDirs $ExcludedFiles
    }
    $changed = @($snapshot | Where-Object {
        -not $prevMap.ContainsKey($_.Key) -or $prevMap[$_.Key] -ne $_.Sig
    })

    $hasProg = [bool](Get-Command Write-JobProgressDetail -ErrorAction SilentlyContinue)
    if ($changed.Count -eq 0) {
        Write-Status (T 'inc_no_changes')
        if ($hasProg) { Write-JobProgressDetail ($BasePct + $SpanPct) }
        return $true
    }

    $existing = @(Get-IncrementalFolders $Destination)
    $nextNum = if ($existing.Count -gt 0) { $existing[-1].Num + 1 } else { 1 }
    $incDir = Join-Path $Destination "증분 $nextNum"
    New-Item -ItemType Directory -Path $incDir -Force | Out-Null

    $hasStop = [bool](Get-Command Test-StopRequested -ErrorAction SilentlyContinue)
    $done = 0
    $lastTick = [Environment]::TickCount
    foreach ($item in $changed) {
        if ($hasStop -and (Test-StopRequested)) { throw '__USER_STOP__' }
        $target = Join-Path $incDir $item.Key
        $parent = Split-Path -Parent $target
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        Copy-Item -LiteralPath $item.Path -Destination $target -Force
        $done++
        if (Get-Variable -Name ProgressCopiedBytes -Scope Script -ErrorAction SilentlyContinue) {
            $script:ProgressCopiedBytes += [long]$item.Size
            $script:ProgressCurrentPath = [string]$item.Path
        }
        if ($hasProg -and (($done -eq $changed.Count) -or ([Environment]::TickCount - $lastTick -ge 200))) {
            $lastTick = [Environment]::TickCount
            $pct = $BasePct + [int](($done * $SpanPct * 0.95) / $changed.Count)
            Write-JobProgressDetail $pct
        }
    }
    Write-Status (T 'inc_created' @($incDir, $changed.Count))
    Save-BackupManifest $Destination $snapshot

    $incFolders = @(Get-IncrementalFolders $Destination)
    while ($incFolders.Count -gt $MaxKeep) {
        $oldest = $incFolders[0].Dir
        Write-Status (T 'inc_merging' @($oldest.Name))
        Copy-WithRobocopy $oldest.FullName $baseProject @('/E')
        Remove-Item -LiteralPath $oldest.FullName -Recurse -Force
        Write-Status (T 'inc_pruned' @($MaxKeep, $oldest.Name))
        $incFolders = @($incFolders | Select-Object -Skip 1)
    }
    return $true
}
