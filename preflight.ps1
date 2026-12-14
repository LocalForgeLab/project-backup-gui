function Get-SnapshotTotalBytes($Snapshot) {
    [long]$total = 0
    foreach ($item in $Snapshot) {
        if ($item.ContainsKey('Size')) { $total += [long]$item.Size }
    }
    return $total
}

function Wait-DriveReconnect([string]$Destination, [int]$MaxWaitSec = 10) {
    $root = [IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Destination))
    if ([string]::IsNullOrWhiteSpace($root)) { return $false }
    for ($i = 0; $i -lt $MaxWaitSec; $i++) {
        if (Test-Path -LiteralPath $root -PathType Container) { return $true }
        Start-Sleep -Seconds 1
    }
    return (Test-Path -LiteralPath $root -PathType Container)
}

function Test-DestinationReady([string]$Destination, [long]$RequiredBytes) {
    $root = [IO.Path]::GetPathRoot([IO.Path]::GetFullPath($Destination))
    if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path -LiteralPath $root -PathType Container)) {
        return @{ Ok = $false; Reason = "드라이브 연결 안 됨: $root"; FreeBytes = [long]0 }
    }
    try {
        $drive = [IO.DriveInfo]::new($root)
        if (-not $drive.IsReady) {
            return @{ Ok = $false; Reason = "드라이브 준비 안 됨: $root"; FreeBytes = [long]0 }
        }
        $free = [long]$drive.AvailableFreeSpace
        if ($RequiredBytes -gt 0 -and $free -lt $RequiredBytes) {
            $needMb = [Math]::Ceiling($RequiredBytes / 1MB)
            $freeMb = [Math]::Floor($free / 1MB)
            return @{
                Ok = $false
                Reason = "여유 공간 부족 ($root): 필요 약 ${needMb}MB / 남음 ${freeMb}MB"
                FreeBytes = $free
            }
        }
        return @{ Ok = $true; Reason = ''; FreeBytes = $free }
    } catch {
        return @{ Ok = $true; Reason = ''; FreeBytes = [long]0 }
    }
}
