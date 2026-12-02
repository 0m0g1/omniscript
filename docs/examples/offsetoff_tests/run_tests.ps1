# Usage (from the folder containing offsetof_tests):
#   .\offsetof_tests\run_tests.ps1 -Os ".\bin\Release-windows-x86_64\Osengine.exe"
param([string]$Os = ".\bin\Release-windows-x86_64\Osengine.exe")
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path

function Run($file) { $out = & $Os "$dir\$file" 2>&1 | Out-String; return @{ code = $LASTEXITCODE; out = $out } }
function Report($name, $ok, $out) {
    if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green }
    else     { Write-Host "FAIL  $name" -ForegroundColor Red; Write-Host $out }
}

$r = Run "t1_ok.os"
Report "t1 ok (values 8,16,8,24)" ($r.code -eq 0 -and $r.out -match "= 8" -and $r.out -match "= 16" -and $r.out -match "= 24") $r.out

$r = Run "t2_fail_offset.os"
Report "t2 offset mismatch rejected" ($r.code -ne 0 -and $r.out -match "static_assert") $r.out
Write-Host "      message shown? " ($r.out -match "offset 9")

$r = Run "t3_fail_sizeof.os"
Report "t3 sizeof mismatch rejected" ($r.code -ne 0 -and $r.out -match "static_assert") $r.out

$r = Run "t4_fail_nonconst.os"
Report "t4 non-constant rejected" ($r.code -ne 0 -and $r.out -match "compile-time constant") $r.out

$r = Run "t5_generic.os"
Report "t5 generic offsetof (4 then 8)" ($r.code -eq 0 -and $r.out -match "= 4" -and $r.out -match "= 8") $r.out

$r = Run "t6_bad_field.os"
Report "t6 unknown field is a clean error" ($r.code -ne 0 -and $r.out -notmatch "Exception|0xC0000005") $r.out

# AOT path (checks the LLVM backend folds the constants too)
& $Os --make --dry "$dir\t1_ok.os"
Report "t1 --make --dry (AOT compile)" ($LASTEXITCODE -eq 0) ""
