param([string]$Os = ".\bin\Release-windows-x86_64\Osengine.exe")
# --emit-ir writes the IR to the -o file (nothing is printed), so ask for a file and read it back.
$f  = Join-Path $PSScriptRoot "v1_volatile_ir.os"
$outDir = Join-Path $PSScriptRoot "out"        # generated files stay inside the test folder
New-Item -ItemType Directory -Force $outDir | Out-Null
$ll = Join-Path $outDir "v1_volatile_ir.ll"
Remove-Item $ll -ErrorAction SilentlyContinue
$msg = & $Os --emit-ir -O 2 -o $ll $f 2>&1 | Out-String
$ir  = if (Test-Path $ll) { Get-Content $ll -Raw } else { $msg }
$stores = ([regex]::Matches($ir, "store volatile")).Count
$loads  = ([regex]::Matches($ir, "load volatile")).Count
"store volatile: $stores   load volatile: $loads"
if ($stores -ge 3 -and $loads -ge 3) { "PASS  volatile accesses survive -O2" } else { "FAIL  see IR below"; $ir }