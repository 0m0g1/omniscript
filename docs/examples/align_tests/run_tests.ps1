param([string]$Os = ".\bin\Release-windows-x86_64\Osengine.exe")
$d = $PSScriptRoot

# --emit-ir writes the IR to the -o file (nothing is printed), so ask for a file and read it back.
function IR($f) {
    $src = Join-Path $d $f
    $out = Join-Path $d "out"                      # generated files stay inside the test folder
    New-Item -ItemType Directory -Force $out | Out-Null
    $ll  = Join-Path $out ([IO.Path]::GetFileNameWithoutExtension($f) + ".ll")
    Remove-Item $ll -ErrorAction SilentlyContinue
    $msg = & $Os --emit-ir -O 0 -o $ll $src 2>&1 | Out-String
    if (Test-Path $ll) { (Get-Content $ll -Raw) + "`n" + $msg } else { $msg }
}

$ir = IR "a1_global_align.os"
if ($ir -match "@PAGE[^\r\n]*align 4096") { "PASS  a1 global gets align 4096" } else { "FAIL  a1 (no 'align 4096' on @PAGE)"; $ir }

$ir = IR "a2_local_align.os"
if ($ir -match "alloca \[64 x i8\], align 64") { "PASS  a2 local alloca gets align 64" } else { "FAIL  a2 (no 'align 64' alloca)"; $ir }

foreach ($n in "n1_bad_align.os","n2_missing_value.os") {
    $out = IR $n
    if ($out -match "power of two" -and $out -notmatch "0xC0000005") { "PASS  $n rejected cleanly" } else { "FAIL  $n"; $out }
}
"Also run a1 normally (no --emit-ir): it should exit without error."