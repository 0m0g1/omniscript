# Usage: .\asm_patch\tests\run_tests.ps1 -Os ".\bin\Release-windows-x86_64\Osengine.exe"
param([string]$Os = ".\bin\Release-windows-x86_64\Osengine.exe")
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
function Run($file, $extra = @()) { $out = & $Os @extra "$dir\$file" 2>&1 | Out-String; return @{ code = $LASTEXITCODE; out = $out } }
function Report($name, $ok, $out) {
    if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green } else { Write-Host "FAIL  $name" -ForegroundColor Red; Write-Host $out }
}

$r = Run "a1_ops_run.os"
Report "a1 GCC-style operands" ($r.out -match "add=42" -and $r.out -match "seven=7" -and $r.out -match "inc=10" -and $r.out -match "load=41") $r.out
$r = Run "a2_block_run.os"
Report "a2 structured block" ($r.out -match "add=42" -and $r.out -match "seven=7") $r.out
$r = Run "a3_no_operands_run.os"
Report "a3 no-operand + att dialect" ($r.out -match "ok=5") $r.out

$a4 = & $Os --make --dry "$dir\a4_privileged_ir.os" 2>&1 | Out-String
Report "a4 privileged forms compile (AOT, not run)" ($LASTEXITCODE -eq 0 -and $a4 -notmatch "error") $a4
$r = Run "d1_return_variants.os"
Report "d1 return variants (v1=5, v2=6)" ($r.out -match "v1=5" -and $r.out -match "v2=6") $r.out

$neg = @(
  @("n1_bad_register.os",  "unknown register 'zzz'"),
  @("n2_two_outputs.os",   "at most one output"),
  @("n3_struct_input.os",  "integer or a pointer"),
  @("n4_missing_code.os",  "needs a code")
)
foreach ($n in $neg) {
    $r = Run $n[0]
    Report "$($n[0]) rejected cleanly" ($r.code -ne 0 -and $r.out -match $n[1] -and $r.out -notmatch "0xC0000005|LLVM ERROR") $r.out
}
Write-Host "`nNow check the IR by hand:  & `$Os --emit-ir $dir\a4_privileged_ir.os   (look for 'asm sideeffect inteldialect')"
