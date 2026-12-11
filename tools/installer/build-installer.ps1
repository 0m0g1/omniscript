# build-installer.ps1
# Builds dist\OmniScript-<version>-windows-x64-setup.exe from bin\Release-windows-x86_64.
#
# Usage (repo root):
#   .\build-installer.ps1 -Version 0.1.0
#
# Needs Inno Setup 6:  winget install JRSoftware.InnoSetup

param(
    [string]$Version = "0.1.0",
    [string]$BuildDir = "bin\Release-windows-x86_64"
)

$ErrorActionPreference = "Stop"

# 1. The build must exist and be a clean release build.
$exe = Join-Path $BuildDir "Osengine.exe"
if (-not (Test-Path $exe)) { throw "Not found: $exe  (run: make config=release -j7)" }
foreach ($f in "LICENSE", "THIRD_PARTY.md", "README.md") {
    if (-not (Test-Path $f)) { throw "Missing $f in the repo root" }
}
if (Test-Path (Join-Path $BuildDir "dependencies\toolchain")) {
    Write-Warning "$BuildDir\dependencies\toolchain exists (engine-downloaded SDKs?). The tools/tools\installer skips it, but a clean rebuild is safer."
}

# 2. Quick sanity check of the engine we are about to ship.
& $exe --version
if ($LASTEXITCODE -ne 0) { throw "Osengine.exe --version failed" }

# 3. Find the Inno Setup compiler.
$iscc = (Get-Command ISCC.exe -ErrorAction SilentlyContinue).Source
if (-not $iscc) {
    foreach ($p in "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
                   "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
                   "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe") {
        if (Test-Path $p) { $iscc = $p; break }
    }
}
if (-not $iscc) { throw "Inno Setup 6 not found. Install it: winget install JRSoftware.InnoSetup" }

# 4. Build.
Write-Host "Building tools/tools\installer (LZMA2 on ~750 MB, this takes a few minutes)..."
& $iscc "/DAppVersion=$Version" "tools/tools\installer\omniscript.iss"
if ($LASTEXITCODE -ne 0) { throw "ISCC failed" }

$out = Get-ChildItem "dist\OmniScript-$Version-windows-x64-setup.exe"
Write-Host ""
Write-Host ("Created {0}  ({1:N0} MB)" -f $out.FullName, ($out.Length / 1MB))
Write-Host "Test it in Windows Sandbox or a VM before publishing."
