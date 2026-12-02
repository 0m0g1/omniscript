# Run from anywhere. Compares --emit-ir output against expectations.
# Symbols are mangled with their parameter types, e.g. @"timer_isr(Void*)", so patterns use @"?name.
$here = $PSScriptRoot
$root = Resolve-Path (Join-Path $here "..\..\..")
$Os   = Join-Path $root "bin\Release-windows-x86_64\Osengine.exe"
$out  = Join-Path $here "out"
New-Item -ItemType Directory -Force $out | Out-Null

function Get-IR($name) {
    $src = Join-Path $here "$name.os"
    $ll  = Join-Path $out "$name.ll"
    Remove-Item $ll -ErrorAction SilentlyContinue
    $text = (& $Os --emit-ir -O 0 -o $ll $src 2>&1 | Out-String)
    if (-not (Test-Path $ll)) { Write-Host "FAIL  $name (no IR produced)"; Write-Host $text; return $null }
    return @{ ll = $ll; ir = (Get-Content $ll -Raw) }
}

function Report($ok, $label, $ll, $dumpPattern) {
    if ($ok) { Write-Host "PASS  $label"; return }
    Write-Host "FAIL  $label"
    Select-String -Path $ll -Pattern $dumpPattern | ForEach-Object { "      " + $_.Line }
}

# i1: both ISRs use the interrupt calling convention
$r = Get-IR "i1_interrupt_ir"
if ($r) {
    Report ($r.ir -match 'define x86_intrcc[^\n]*@"?timer_isr') "i1 timer_isr is x86_intrcc" $r.ll "define"
    Report ($r.ir -match 'define x86_intrcc[^\n]*@"?pf_isr')    "i1 pf_isr is x86_intrcc (with error code)" $r.ll "define"
}

# i2: the attribute group used by @stub contains naked
$r = Get-IR "i2_naked_ir"
if ($r) {
    $ok = $false
    if ($r.ir -match 'define[^\n]*@"?stub[^\n]*#(\d+)') {
        $grp = $Matches[1]
        $ok = $r.ir -match ("attributes #" + $grp + " = \{[^}]*\bnaked\b")
    }
    Report $ok "i2 stub is naked" $r.ll 'define|attributes #'
}

# i3: a function address is taken as an integer
$r = Get-IR "i3_fn_addr"
if ($r) {
    Report ($r.ir -match 'ptrtoint[^\n]*@"?handler') "i3 handler address taken (ptrtoint)" $r.ll 'handler|ptrtoint|__top_level__'
}
