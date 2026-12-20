param(
    [Parameter(Mandatory = $true)] [string]$SourceRoot,
    [string]$PatchRoot = (Join-Path $PSScriptRoot '..\ser-review'),
    [switch]$CheckOnly
)

$ErrorActionPreference = 'Stop'
$source = (Resolve-Path $SourceRoot).Path
# SourceRoot is mt76 after the formal series. Legacy 159 is formal 150.
$patches = @(Get-ChildItem -LiteralPath $PatchRoot -Filter '*.patch' -File |
    Where-Object { $_.Name -match '^\d+-(mt76|mt7915)-' -and $_.Name -notmatch '^159-' } |
    Sort-Object Name)
if (!$patches.Count) { throw "No mt76 candidates found in $PatchRoot" }

# Keep a private index. Each patch sees all preceding edits, even in CheckOnly mode.
$temp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$repo = "--git-dir=$temp"
$tree = "--work-tree=$source"
try {
    & git init --bare -q $temp
    if ($LASTEXITCODE) { throw "Cannot initialize temporary index" }
    $files = @($patches | Select-String '^--- a/([^\s]+)' |
        ForEach-Object { $_.Matches[0].Groups[1].Value } | Sort-Object -Unique)
    if (!$files.Count) { throw "No mt76 source paths found" }
    Push-Location -LiteralPath $source
    try {
        & git $repo $tree -c core.autocrlf=input add -f -- @files
        if ($LASTEXITCODE) { throw "Cannot index mt76 sources" }
        foreach ($patch in $patches) {
            & git $repo $tree apply --cached --whitespace=nowarn $patch.FullName
            if ($LASTEXITCODE) { throw "Replay failed at $($patch.Name)" }
            if (!$CheckOnly) { Write-Host "PASS $($patch.Name)" }
        }
    } finally {
        Pop-Location
    }
    Write-Host "Applied $($patches.Count) mt76 candidates in an isolated index"
} finally {
    if (Test-Path -LiteralPath $temp) {
        Remove-Item -LiteralPath $temp -Recurse -Force
    }
}
