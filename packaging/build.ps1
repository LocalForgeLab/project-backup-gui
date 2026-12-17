$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$scripts = Get-ChildItem -LiteralPath $root -Filter '*.ps1' -File | Sort-Object Name
if ($scripts.Count -eq 0) {
    throw "No .ps1 files found in $root"
}

$pyArgs = @(
    '-m', 'PyInstaller',
    '--noconfirm',
    '--onefile',
    '--windowed',
    '--name', 'ProjectBackUP',
    '--exclude-module', 'tkinter',
    '--exclude-module', 'unittest',
    '--exclude-module', 'pydoc',
    '--exclude-module', 'numpy',
    '--exclude-module', 'scipy',
    '--exclude-module', 'PIL',
    '--exclude-module', 'torch'
)
foreach ($s in $scripts) {
    $pyArgs += '--add-data'
    $pyArgs += "$($s.FullName);scripts"
}
$pyArgs += (Join-Path $PSScriptRoot 'launcher.py')

& python @pyArgs
if ($LASTEXITCODE -ne 0) {
    exit $LASTEXITCODE
}

$item = Get-Item (Join-Path $root 'dist\ProjectBackUP.exe')
Write-Output ("Built: {0} ({1:N0} bytes, {2} scripts)" -f $item.FullName, $item.Length, $scripts.Count)
