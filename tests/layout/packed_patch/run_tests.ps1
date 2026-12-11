# Usage: .\packed_patch\tests\run_tests.ps1 -Os ".\bin\Release-windows-x86_64\Osengine.exe"
param([string]$Os = ".\bin\Release-windows-x86_64\Osengine.exe")
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
function Run($file) { $out = & $Os "$dir\$file" 2>&1 | Out-String; return @{ code = $LASTEXITCODE; out = $out } }
function Report($name, $ok, $out) { if ($ok) { Write-Host "PASS  $name" -ForegroundColor Green } else { Write-Host "FAIL  $name" -ForegroundColor Red; Write-Host $out } }

$r = Run "p1_packed_ok.os";  Report "p1 packed layout (10 16 9)" ($r.code -eq 0 -and $r.out -match "Idtr=10 Padded=16 P.c=9") $r.out
$r = Run "p2_packed_access.os"; Report "p2 unaligned field access" ($r.code -eq 0 -and $r.out -match "4660" -and $r.out -match "99") $r.out
$r = Run "p3_not_packed_fails.os"; Report "p3 unpacked size rejected" ($r.code -ne 0 -and $r.out -match "static_assert failed") $r.out
