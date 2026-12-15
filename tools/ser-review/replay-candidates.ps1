param(
    [Parameter(Mandatory = $true)] [string]$SourceRoot,
    [string]$PatchRoot = (Join-Path $PSScriptRoot '..\ser-review'),
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$source = (Resolve-Path $SourceRoot).Path
$patches = Get-ChildItem (Join-Path (Resolve-Path $PatchRoot) '*.patch') |
    Where-Object { $_.Name -match '^15[0-9]-' } | Sort-Object Name
if (-not $patches) { throw "No 150-159 candidate patches found under $PatchRoot" }

$failed = $false
foreach ($patch in $patches) {
    $args = @('--dry-run', '--batch', '--forward', '--directory', $source, '--input', $patch.FullName)
    if ($CheckOnly) { $args += '--verbose' }
    & patch @args
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Patch replay check failed: $($patch.Name)"
        $failed = $true
    } else {
        Write-Host "PASS $($patch.Name)"
    }
}
if ($failed) { exit 1 }
Write-Host "All candidate patches passed dry-run against $source"
