# C:\dev\omniscript\omniscript\run_regressions.ps1
# run_regressions.ps1 - run the OmniScript regression probes with the current build.
# Usage (from the repo root):  .\run_regressions.ps1
#        .\run_regressions.ps1 -SaveBaseline   (record current outputs; later runs report any CHANGE)
#        .\run_regressions.ps1 -Filter v2c      (only names matching a regex)
#        .\run_regressions.ps1 -Verbose         (show output of passing tests too)
param(
    [string]$Engine  = 'C:\dev\omniscript\omniscript\bin\Release-windows-x86_64\Osengine.exe',
    [string]$Root    = 'C:\dev\omniscript\omniscript\docs\examples',
    [string]$Filter  = '',
    [int]$TimeoutSec = 60,
    [string]$BaselineDir = 'C:\dev\omniscript\omniscript\regress_baseline',
    [switch]$SaveBaseline,
    [switch]$Verbose
)

if (-not (Test-Path $Engine)) { Write-Host "Engine not found: $Engine" -ForegroundColor Red; exit 2 }

# Tests that must run cleanly (exit 0, no compiler error text).
$positive = @(
    '^c0[1-9]($|[_\-\.])',          # c01-c09
    '^v2[ab]\d+',                    # v2a / v2b (8 files exist: v2a01-03, v2b01-05)
    '^narrowing$',
    '^v2c0[1-4]$', '^v2c06$',        # closure locals
    '^v3a0[1-5]$',                   # lambda args, match expression (v3a04 prints 29)
    '^v3b0[1-6]$'                    # typed-let expression lambdas
)
# Tests that must be REJECTED by the compiler (non-zero exit and an error message).
$negative = @(
    '^match_expr_err$', '^p3c_escape_let$',
    '^v2c05$', '^v2c07$',            # closure field / escape errors
    '^c09_escape_return$',           # capturing function returned: escape error
    '^v2a02_closure_type_name$',     # closure type given an int
    '^v2b05_closure_to_fn_error$',   # closure passed where a plain fn is required
    '^v3b04$',                       # untyped let expression lambda: syntax error by design
    # Known-limitation probes (enum shift value, private/const field, return-only overload).
    # EXACT names, matched case-SENSITIVELY (-cmatch below): the lowercase c02_liveness etc. are positive tests.
    '^C02_enum_shift_value$', '^C04_private_field$', '^C05_const_field_assign$',
    '^C07_return_only_overload$',
    # `can as` probes that must be rejected (names start with c05/c06/c08, so they also match the positive c0N rule).
    '^c05_missing_hook$', '^c06_wrong_return$', '^c08_parameter_given$'
)

$errPattern = 'syntax error|type error|semantic error|runtime error|Engine execution failed|Not executing|uncaught exception'

$files = Get-ChildItem -Path $Root -Recurse -Filter *.os -ErrorAction SilentlyContinue
$jobs  = @()
foreach ($f in $files) {
    $n = $f.BaseName
    if ($Filter -and $n -notmatch $Filter) { continue }
    $kind = $null
    # Negative patterns are checked FIRST: names like c09_escape_return and v2b05_... also match the positive ones.
    foreach ($p in $negative) { if ($n -cmatch $p) { $kind = 'negative'; break } }
    if (-not $kind) { foreach ($p in $positive) { if ($n -match $p) { $kind = 'positive'; break } } }
    if ($kind) { $jobs += [pscustomobject]@{ File = $f; Kind = $kind } }
}
$jobs = $jobs | Sort-Object { $_.File.BaseName }

if (-not $jobs) { Write-Host "No matching probe files found under $Root" -ForegroundColor Yellow; exit 2 }

function Run-One($engine, $path, $timeoutSec) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $engine
    $psi.Arguments = "--execute `"$path`""
    $psi.WorkingDirectory = Split-Path $path
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError  = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow  = $true
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    [void]$p.Start()
    $so = $p.StandardOutput.ReadToEndAsync()
    $se = $p.StandardError.ReadToEndAsync()
    if (-not $p.WaitForExit($timeoutSec * 1000)) {
        try { $p.Kill() } catch {}
        return [pscustomobject]@{ Exit = -1; Out = "TIMEOUT after $timeoutSec s"; Timeout = $true }
    }
    [void]$p.WaitForExit()
    return [pscustomobject]@{ Exit = $p.ExitCode; Out = ($so.Result + $se.Result); Timeout = $false }
}

if ($SaveBaseline -and -not (Test-Path $BaselineDir)) { New-Item -ItemType Directory -Path $BaselineDir | Out-Null }
$rootFull = (Resolve-Path $Root).Path
$pass = 0; $fail = 0; $failed = @(); $changed = 0; $noBase = 0
foreach ($j in $jobs) {
    $name = $j.File.BaseName
    $r = Run-One $Engine $j.File.FullName $TimeoutSec
    $hasErr = $r.Out -match $errPattern
    if ($r.Timeout)                 { $ok = $false }
    elseif ($j.Kind -eq 'positive') { $ok = ($r.Exit -eq 0 -and -not $hasErr) }
    else                            { $ok = ($r.Exit -ne 0 -and $hasErr) }

    # Baseline: the output of this build is compared with the output recorded by -SaveBaseline.
    $rel  = $j.File.FullName.Substring($rootFull.Length).TrimStart('\')
    $bfile = Join-Path $BaselineDir (($rel -replace '[\\/:]', '__') + '.txt')
    $norm = ($r.Out -replace "`r", '').TrimEnd()
    $baseNote = ''
    if ($SaveBaseline) {
        if ($ok) { Set-Content -Path $bfile -Value $norm -Encoding UTF8 }
    } elseif (Test-Path $bfile) {
        $old = ((Get-Content -Path $bfile -Raw -Encoding UTF8) -replace "`r", '').TrimEnd()
        if ($old -ne $norm) { $ok = $false; $changed++; $baseNote = 'OUTPUT CHANGED vs baseline' }
    } elseif (Test-Path $BaselineDir) { $noBase++ }

    if ($ok) {
        $pass++
        Write-Host ("PASS  {0,-10} {1}  [{2}]" -f $j.Kind, $name, (Split-Path $rel -Parent)) -ForegroundColor Green
        if ($Verbose) { Write-Host ($r.Out.TrimEnd()) -ForegroundColor DarkGray }
    } else {
        $fail++; $failed += $name
        Write-Host ("FAIL  {0,-10} {1}  (exit {2}) {3}" -f $j.Kind, $name, $r.Exit, $baseNote) -ForegroundColor Red
        Write-Host "      $($j.File.FullName)" -ForegroundColor DarkGray
        $lines = ($r.Out -split "`r?`n") | Select-Object -First 25
        $lines | ForEach-Object { Write-Host "      | $_" }
    }
}

$v2 = @($jobs | Where-Object { $_.File.BaseName -match '^v2[ab]\d+' } | ForEach-Object { $_.File.BaseName } | Sort-Object -Unique).Count
$c  = @($jobs | Where-Object { $_.File.BaseName -match '^c0[1-9]' } | ForEach-Object { $_.File.BaseName.Substring(0,3).ToLower() } | Sort-Object -Unique).Count
Write-Host ""
Write-Host "Distinct: c01-c09 -> $c of 9, v2a/v2b files -> $v2"
if ($SaveBaseline) { Write-Host "Baseline saved to $BaselineDir" -ForegroundColor Cyan }
elseif ($noBase) { Write-Host "$noBase test(s) have no baseline yet (run once with -SaveBaseline)" -ForegroundColor Yellow }
Write-Host "Total: $pass passed, $fail failed" -ForegroundColor $(if ($fail) { 'Red' } else { 'Green' })
if ($failed) { Write-Host ("Failed: " + ($failed -join ', ')) -ForegroundColor Red }
exit $(if ($fail) { 1 } else { 0 })