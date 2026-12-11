# apply-splits.ps1
# Replaces five large .cpp files with the smaller files in this folder.
# Run after organize-repo.ps1 and organize-src.ps1 are committed:
#   powershell -ExecutionPolicy Bypass -File .\splits\apply-splits.ps1
#
# Each original is checked first: if your copy differs from the version these splits were made
# from (for example you edited it after pushing), that file is skipped and left untouched.
# Undo before committing with: git reset --hard; git clean -fd src

$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
Set-Location (git rev-parse --show-toplevel).Trim()

# original file -> SHA-256 of its text (LF line endings) when it was split, and the new files
$splits = [ordered]@{
    'src/Statements/CallStatement.cpp' = @{
        Hash  = 'd24db7e2b4139337edb285709b31e2cde3876bd2ef454f428f04f04321085f46'
        Files = 'src/Statements/Call' }
    'src/Statements/LiteralStatements.cpp' = @{
        Hash  = 'e5020ada126fb70423b366c88c470f3b55b91b1aebb83134fb961056b5f9c617'
        Files = 'src/Statements/Literals' }
    'src/extern/CHeaderParser.cpp' = @{
        Hash  = 'c27a9a06ec30edfacc83f5f8e29d2e9a194c6822176aeb288f67d829ae445216'
        Files = 'src/extern/CHeaderParser' }
    'src/Driver/Engine.cpp' = @{
        Hash  = '81d3849ff8197f7ba3e940bde9556a0d4b6fe81e3790691b7ec75d36a058e315'
        Files = 'src/Driver/Engine' }
    'src/Backends/llvm/IRGenerator/IRGenFunctions.cpp' = @{
        Hash  = 'e778a5a1bfce807bb1bc5cf8a3e8c777249a3423d050b1a8f07aa4141c48544d'
        Files = 'src/Backends/llvm/IRGenerator/Functions' }
}

# The originals were hashed after organize-repo.ps1 rewrote their #include lines.
function Get-TextHash([string]$path) {
    $text = [IO.File]::ReadAllText((Resolve-Path $path)).Replace("`r`n", "`n")
    $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($text)
    $sha = [Security.Cryptography.SHA256]::Create()
    -join ($sha.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') })
}

$applied = 0
foreach ($orig in $splits.Keys) {
    $s = $splits[$orig]
    if (-not (Test-Path $orig)) { Write-Warning "not found, skipped: $orig"; continue }
    if ((Get-TextHash $orig) -ne $s.Hash) {
        Write-Warning "$orig differs from the version that was split; skipped (send me your current copy to redo it)."
        continue
    }
    $srcDir = Join-Path $here $s.Files
    if (Test-Path $s.Files) { throw "folder already exists: $($s.Files)" }
    New-Item -ItemType Directory -Force $s.Files | Out-Null
    Copy-Item "$srcDir/*" $s.Files
    git rm -q -- $orig
    git add -- $s.Files
    Write-Host "split $orig -> $($s.Files)/ ($((Get-ChildItem $s.Files).Count) files)" -ForegroundColor Green
    $applied++
}

Write-Host ""
Write-Host "$applied of $($splits.Count) files split. Regenerate build files with premake, rebuild, then commit."
Write-Host "You can delete the splits folder afterwards."
