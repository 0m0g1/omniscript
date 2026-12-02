# Builds ffi_dump.exe (raw importer output without the engine) with the bundled llvm-mingw clang++.
# Run from the project root:  .\docs\examples\tests_ffi\ffi\build_dump.ps1
# It looks for the engine sources and the clang-c headers by itself; pass -Src / -Include / -ClangC to override.
param([string]$Src = "", [string]$Include = "", [string]$ClangC = "")
$ErrorActionPreference = "Stop"
$cxx = Join-Path (Get-Location) "dependencies\toolchain\llvm-mingw\bin\clang++.exe"
if (-not (Test-Path $cxx)) { $cxx = (Get-Command clang++, g++ -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
if (-not $cxx) { throw "No C++ compiler found" }

if (-not $Src) {
    $f = Get-ChildItem -Recurse -Filter ClangHeaderParser.cpp -ErrorAction SilentlyContinue |
         Where-Object { $_.FullName -notmatch '\\(docs|dependencies|build|bin)\\' } | Select-Object -First 1
    if (-not $f) { throw "ClangHeaderParser.cpp not found; pass -Src <dir with CHeaderParser.cpp, ClangHeaderParser.cpp, OsEmitter.cpp>" }
    $Src = $f.DirectoryName
}
if (-not $Include) {
    $h = Get-ChildItem -Recurse -Filter ClangHeaderParser.h -ErrorAction SilentlyContinue |
         Where-Object { $_.FullName -match 'omniscript\\extern\\' -and $_.FullName -notmatch '\\(docs|dependencies)\\' } | Select-Object -First 1
    if (-not $h) { throw "ClangHeaderParser.h not found; pass -Include <the include root that contains omniscript\extern>" }
    $Include = $h.Directory.Parent.Parent.FullName
}
if (-not $ClangC) {
    $i = Get-ChildItem -Recurse -Filter Index.h -Path (Join-Path (Get-Location) "dependencies") -ErrorAction SilentlyContinue |
         Where-Object { $_.Directory.Name -eq 'clang-c' } | Select-Object -First 1
    if ($i) { $ClangC = $i.Directory.Parent.FullName }
}
$out = Join-Path $PSScriptRoot "ffi_dump.exe"
$cargs = @("-std=c++17", "-O1", "-I$Include")
if ($ClangC) { $cargs += "-I$ClangC" } else { Write-Host "note: clang-c headers not found; ffi_dump would run without libclang" -ForegroundColor Yellow }
$cargs += @((Join-Path $PSScriptRoot "ffi_dump.cpp"), (Join-Path $Src "CHeaderParser.cpp"), (Join-Path $Src "ClangHeaderParser.cpp"),
           (Join-Path $Src "OsEmitter.cpp"), "-o", $out)
Write-Host "$cxx $($cargs -join ' ')"
& $cxx @cargs
if ($LASTEXITCODE -ne 0) { throw "build failed" }
Write-Host "built $out"
Write-Host "libclang.dll must be loadable at run time (next to ffi_dump.exe, on PATH, or via OMNISCRIPT_LIBCLANG)."
