function Save-JsonAtomic([string]$Path, $Data, [int]$Depth = 4, [bool]$UseBom = $false) {
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $json = ConvertTo-Json -InputObject $Data -Depth $Depth
    $null = $json | ConvertFrom-Json
    $tmp = "$Path.tmp"
    $bak = "$Path.bak"
    $enc = New-Object Text.UTF8Encoding($UseBom)
    [IO.File]::WriteAllText($tmp, $json, $enc)
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        Copy-Item -LiteralPath $Path -Destination $bak -Force
    }
    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        Remove-Item -LiteralPath $Path -Force
    }
    Move-Item -LiteralPath $tmp -Destination $Path -Force
}

function Read-JsonWithRecovery([string]$Path) {
    foreach ($candidate in @($Path, "$Path.bak")) {
        if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) { continue }
        try {
            $raw = Get-Content -LiteralPath $candidate -Raw -Encoding UTF8
            if ([string]::IsNullOrWhiteSpace($raw)) { continue }
            $obj = $raw | ConvertFrom-Json
            if ($candidate -eq "$Path.bak") {
                try { Copy-Item -LiteralPath $candidate -Destination $Path -Force } catch {}
            }
            return $obj
        } catch {}
    }
    return $null
}
