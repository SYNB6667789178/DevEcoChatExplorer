[CmdletBinding()]
param(
    [string]$Version = ""
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot

if (-not $Version) {
    $versionFile = Join-Path $root "VERSION"
    if (-not (Test-Path -LiteralPath $versionFile)) {
        throw "VERSION file not found: $versionFile"
    }
    $Version = (Get-Content -LiteralPath $versionFile -Raw).Trim()
}

$Version = $Version.Trim()
if ($Version.StartsWith("v") -or $Version.StartsWith("V")) {
    $Version = $Version.Substring(1)
}

if ($Version -notmatch '^\d+\.\d+\.\d+([\-+][0-9A-Za-z.\-]+)?$') {
    throw "Invalid version: $Version"
}

$packageName = "DevEcoChatExplorer-v$Version"
$distDir = Join-Path $root "dist"
$zipPath = Join-Path $distDir "$packageName.zip"
$hashPath = Join-Path $distDir "$packageName.zip.sha256"

$files = @(
    "Export-DevEcoChat.ps1",
    "Export-DevEcoChat.cmd",
    "README.md",
    "LICENSE",
    "CHANGELOG.md",
    "SECURITY.md",
    "VERSION"
)

$fullPaths = @()
foreach ($name in $files) {
    $path = Join-Path $root $name
    if (-not (Test-Path -LiteralPath $path)) {
        throw "Missing release file: $path"
    }
    $fullPaths += $path
}

New-Item -ItemType Directory -Path $distDir -Force | Out-Null
if (Test-Path -LiteralPath $zipPath) {
    Remove-Item -LiteralPath $zipPath -Force
}
if (Test-Path -LiteralPath $hashPath) {
    Remove-Item -LiteralPath $hashPath -Force
}

Write-Host "[*] Building $packageName ..." -ForegroundColor Cyan
Compress-Archive -LiteralPath $fullPaths -DestinationPath $zipPath -CompressionLevel Optimal -Force

$hash = (Get-FileHash -LiteralPath $zipPath -Algorithm SHA256).Hash.ToLowerInvariant()
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[IO.File]::WriteAllText($hashPath, "$hash  $packageName.zip`n", $utf8NoBom)

$sizeMB = [math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 2)
Write-Host "[+] Created: $zipPath ($sizeMB MB)" -ForegroundColor Green
Write-Host "[+] SHA256:  $hash" -ForegroundColor Green
Write-Host "[+] Checksum file: $hashPath" -ForegroundColor Green
