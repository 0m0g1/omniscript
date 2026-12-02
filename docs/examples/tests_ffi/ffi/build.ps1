# Builds docs/examples/tests_ffi/ffi/ffitest.dll. Run from the project root:  .\docs\examples\tests_ffi\ffi\build.ps1
# Uses the bundled llvm-mingw clang if present, otherwise any clang/gcc on PATH.
$ErrorActionPreference = "Stop"
$here = Join-Path $PSScriptRoot "."
$cc = Join-Path (Get-Location) "dependencies\toolchain\llvm-mingw\bin\clang.exe"
if (-not (Test-Path $cc)) { $cc = (Get-Command clang, gcc -ErrorAction SilentlyContinue | Select-Object -First 1).Source }
if (-not $cc) { throw "No C compiler found (looked for dependencies\toolchain\llvm-mingw\bin\clang.exe, clang, gcc)" }
& $cc -shared -O1 -DFT_BUILD "$PSScriptRoot\ffitest.c" -o "$PSScriptRoot\ffitest.dll"
if ($LASTEXITCODE -ne 0) { throw "build failed" }
Write-Host "built $PSScriptRoot\ffitest.dll with $cc"
