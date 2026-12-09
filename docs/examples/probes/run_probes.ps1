<#
.SYNOPSIS
  Run OmniScript probe files and write one report you can paste or upload.

.EXAMPLES
  .\run_probes.ps1                              # every probe under this folder (JIT)
  .\run_probes.ps1 -Path .\safety -Filter 's03*' # only the bounds probes
  .\run_probes.ps1 -Path .\safety\s06_narrowing_contexts.os -ShowOutput
  .\run_probes.ps1 -Path .\safety -Filter 's01*' -Mode aot   # build each to an .exe, run the .exe
  .\run_probes.ps1 -Path .\safety -Filter 's02*' -EngineArgs '-O','0'

  Options in -EngineArgs go BEFORE the .os file (engine rule).
  Output: <folder>\results\<timestamp>\report.md  (+ one .txt per probe).
#>
[CmdletBinding()]
param(
    [string]$Path = $PSScriptRoot,
    [string]$Filter = '*',
    [string]$Exe = '',
    [ValidateSet('jit','aot')][string]$Mode = 'jit',
    [int]$TimeoutSec = 30,
    [string]$OutDir = '',
    [string[]]$EngineArgs = @(),
    [switch]$ShowOutput
)

$ErrorActionPreference = 'Stop'

function Find-Root([string]$start) {
    $d = Get-Item -LiteralPath $start
    if (-not $d.PSIsContainer) { $d = $d.Directory }
    while ($null -ne $d) {
        if (Test-Path -LiteralPath (Join-Path $d.FullName 'standard\1\Console.os')) { return $d.FullName }
        $d = $d.Parent
    }
    return $null
}

function Remove-Ansi([string]$s) {
    if ($null -eq $s) { return '' }
    return ($s -replace '\x1b\[[0-9;]*m', '')
}

function Quote-Arg([string]$s) {
    if ($s -match '\s') { return '"' + $s + '"' }
    return $s
}

function Invoke-Proc([string]$exePath, [string]$argLine, [string]$cwd, [int]$limitSec) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exePath
    $psi.Arguments = $argLine
    $psi.WorkingDirectory = $cwd
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $p = New-Object System.Diagnostics.Process
    $p.StartInfo = $psi
    [void]$p.Start()
    $outTask = $p.StandardOutput.ReadToEndAsync()
    $errTask = $p.StandardError.ReadToEndAsync()
    $timedOut = $false
    if (-not $p.WaitForExit($limitSec * 1000)) {
        $timedOut = $true
        try { $p.Kill() } catch { }
        [void]$p.WaitForExit(3000)
    }
    $sw.Stop()
    $o = ''
    $e = ''
    try { $o = $outTask.Result } catch { }
    try { $e = $errTask.Result } catch { }
    $code = 0
    if ($timedOut) { $code = -1 } else { $code = $p.ExitCode }
    return [pscustomobject]@{
        ExitCode = $code
        TimedOut = $timedOut
        Stdout   = (Remove-Ansi $o)
        Stderr   = (Remove-Ansi $e)
        Seconds  = [math]::Round($sw.Elapsed.TotalSeconds, 2)
    }
}

function Get-ExitInfo([int]$code) {
    # returns @{ Hex; Name; Crash }
    $u = [BitConverter]::ToUInt32([BitConverter]::GetBytes([int]$code), 0)
    $name = ''
    $crash = $false
    if ($u -ge 3221225472 -and $u -le 3238002687) { $crash = $true }   # 0xC0000000 .. 0xC0FFFFFF
    if ($u -eq 2147483651) { $crash = $true; $name = 'BREAKPOINT' }    # 0x80000003
    if ($u -eq 3221225477) { $name = 'ACCESS_VIOLATION' }              # 0xC0000005
    if ($u -eq 3221225725) { $name = 'STACK_OVERFLOW' }                # 0xC00000FD
    if ($u -eq 3221225620) { $name = 'INT_DIVIDE_BY_ZERO' }            # 0xC0000094
    if ($u -eq 3221226505) { $name = 'STACK_BUFFER_OVERRUN' }          # 0xC0000409
    if ($u -eq 3221225501) { $name = 'ILLEGAL_INSTRUCTION' }           # 0xC000001D
    if ($u -eq 3221226356) { $name = 'HEAP_CORRUPTION' }               # 0xC0000374
    return [pscustomobject]@{ Hex = ('0x{0:X8}' -f $u); Name = $name; Crash = $crash }
}

function Clip([string]$s, [int]$max) {
    if ($null -eq $s) { return '' }
    if ($s.Length -le $max) { return $s }
    return $s.Substring(0, $max) + "`n... (truncated, full text in the per-probe .txt)"
}

# ---- locate project root, engine, probes ----
$root = Find-Root $PSScriptRoot
if ($null -eq $root) { throw "Could not find the project root (a folder containing standard\1\Console.os) above $PSScriptRoot" }
if ($Exe -eq '') { $Exe = Join-Path $root 'bin\Release-windows-x86_64\Osengine.exe' }
if (-not (Test-Path -LiteralPath $Exe)) { throw "Engine not found: $Exe (build Release, or pass -Exe)" }

$item = Get-Item -LiteralPath $Path
$base = ''
if ($item.PSIsContainer) { $base = $item.FullName } else { $base = $item.DirectoryName }
if ($item.PSIsContainer) {
    $files = @(Get-ChildItem -LiteralPath $item.FullName -Recurse -File -Filter *.os |
        Where-Object { $_.BaseName -like $Filter -and $_.FullName -notmatch '\\results\\' -and $_.BaseName -notlike '_*' } |
        Sort-Object FullName)
} else {
    $files = @($item)
}
if ($files.Count -eq 0) { throw "No .os probes matched under $Path with filter '$Filter'" }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if ($OutDir -eq '') { $OutDir = Join-Path (Join-Path $base 'results') $stamp }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
if ($Mode -eq 'aot') { New-Item -ItemType Directory -Force -Path (Join-Path $OutDir 'aot') | Out-Null }

$engArgs = ($EngineArgs | ForEach-Object { Quote-Arg $_ }) -join ' '
$ver = Invoke-Proc $Exe '--version' $root 15

Write-Host ("Engine : {0}" -f $Exe)
Write-Host ("Version: {0}" -f ($ver.Stdout.Trim()))
Write-Host ("Mode   : {0}   probes: {1}   out: {2}" -f $Mode, $files.Count, $OutDir)
Write-Host ''

$rows = @()
$details = @()
$fence = '```'

foreach ($f in $files) {
    $name = $f.BaseName
    $title = ''
    $expects = @()
    foreach ($line in (Get-Content -LiteralPath $f.FullName -TotalCount 60)) {
        if ($line -match '^//\s*PROBE:\s*(.*?)\s*$') { $title = $Matches[1] }
        if ($line -match '^//\s*(EXPECT-(?:EXIT|OUT|ERR|NOT-OUT|NOT-ERR))\s*:\s*(.*?)\s*$') {
            $expects += [pscustomobject]@{ Kind = $Matches[1]; Value = $Matches[2] }
        }
    }

    $buildNote = ''
    $buildFailed = $false
    $res = $null
    if ($Mode -eq 'aot') {
        $outExe = Join-Path (Join-Path $OutDir 'aot') ($name + '.exe')
        $buildArgs = ($engArgs + ' --make -o ' + (Quote-Arg $outExe) + ' ' + (Quote-Arg $f.FullName)).Trim()
        $b = Invoke-Proc $Exe $buildArgs $root $TimeoutSec
        if ($b.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $outExe)) {
            $buildFailed = $true
            $res = $b
            $buildNote = 'build failed'
        } else {
            $res = Invoke-Proc $outExe '' $root $TimeoutSec
            $res.Stdout = $b.Stdout + $res.Stdout
            $res.Stderr = $b.Stderr + $res.Stderr
        }
    } else {
        $runArgs = ($engArgs + ' ' + (Quote-Arg $f.FullName)).Trim()
        $res = Invoke-Proc $Exe $runArgs $root $TimeoutSec
    }

    $info = Get-ExitInfo $res.ExitCode
    $all = $res.Stdout + "`n" + $res.Stderr
    $warnN = ([regex]::Matches($all, '(?i)\bwarning\b')).Count
    $errN = ([regex]::Matches($all, '(?i)\berror\b')).Count

    # ---- diagnostics digest: "L<line> <kind>: <message>" for every warning/error the engine printed ----
    $diag = @()
    $dl = $all -split "`r?`n"
    for ($i = 0; $i -lt $dl.Count; $i++) {
        if ($dl[$i] -match '^\s*((?:semantic |type |runtime |parse )?(?:warning|error))\s*:\s*(.*)$') {
            $dkind = $Matches[1]
            $dmsg = $Matches[2]
            $dloc = 'L?'
            $dmax = [math]::Min($i + 3, $dl.Count - 1)
            for ($j = $i + 1; $j -le $dmax; $j++) {
                if ($dl[$j] -match '-->\s+.+:(\d+):(\d+)') { $dloc = 'L' + $Matches[1]; break }
            }
            $diag += ('{0} {1}: {2}' -f $dloc, $dkind, $dmsg)
        }
    }

    # ---- expectations ----
    $fails = @()
    foreach ($x in $expects) {
        $v = $x.Value
        if ($x.Kind -eq 'EXPECT-EXIT') {
            if ($v -eq 'crash') { if (-not $info.Crash) { $fails += 'expected a crash, got exit ' + $res.ExitCode } }
            elseif ($v -eq 'nonzero') { if ($res.ExitCode -eq 0) { $fails += 'expected nonzero exit' } }
            else { if ("$($res.ExitCode)" -ne $v) { $fails += ('expected exit {0}, got {1}' -f $v, $res.ExitCode) } }
        }
        if ($x.Kind -eq 'EXPECT-OUT')     { if (-not $res.Stdout.Contains($v)) { $fails += "stdout lacks: $v" } }
        if ($x.Kind -eq 'EXPECT-NOT-OUT') { if ($res.Stdout.Contains($v)) { $fails += "stdout has: $v" } }
        if ($x.Kind -eq 'EXPECT-ERR')     { if (-not $all.Contains($v)) { $fails += "output lacks: $v" } }
        if ($x.Kind -eq 'EXPECT-NOT-ERR') { if ($all.Contains($v)) { $fails += "output has: $v" } }
    }

    # ---- status ----
    $status = 'RECORDED'
    if ($expects.Count -gt 0) { if ($fails.Count -eq 0) { $status = 'PASS' } else { $status = 'FAIL' } }
    $flags = @()
    if ($res.TimedOut) { $flags += 'TIMEOUT' }
    if ($buildFailed) { $flags += 'BUILD-FAIL' }
    if ($info.Crash -and -not $res.TimedOut) { $flags += 'CRASH' }
    if ($flags.Count -gt 0) { $status = $status + ' ' + ($flags -join ' ') }

    $exitText = "$($res.ExitCode)"
    if ($res.TimedOut) { $exitText = 'timeout' }
    elseif ($info.Crash -or $res.ExitCode -lt 0) {
        $exitText = $info.Hex
        if ($info.Name -ne '') { $exitText = $exitText + ' ' + $info.Name }
    }

    $note = ''
    $firstErr = ($res.Stderr -split "`r?`n" | Where-Object { $_.Trim() -ne '' } | Select-Object -First 1)
    if ($null -ne $firstErr) { $note = $firstErr.Trim() }
    if ($fails.Count -gt 0) { $note = ($fails -join '; ') }
    if ($note.Length -gt 90) { $note = $note.Substring(0, 90) + '...' }
    $note = $note -replace '\|', '/'

    $rows += ('| {0} | {1} | {2} | {3} | {4}/{5} | {6} |' -f $name, $status, $exitText, $res.Seconds, $warnN, $errN, $note)

    $txt = @()
    $txt += "PROBE  : $name"
    $txt += "TITLE  : $title"
    $txt += "MODE   : $Mode"
    $txt += "STATUS : $status"
    $txt += "EXIT   : $exitText"
    $txt += "SECONDS: $($res.Seconds)"
    if ($fails.Count -gt 0) { $txt += "FAILED : " + ($fails -join '; ') }
    if ($diag.Count -gt 0) { $txt += 'DIAGNOSTICS:'; $txt += $diag }
    $txt += ''
    $txt += '----- stdout -----'
    $txt += $res.Stdout
    $txt += '----- stderr -----'
    $txt += $res.Stderr
    Set-Content -LiteralPath (Join-Path $OutDir ($name + '.txt')) -Value $txt -Encoding UTF8

    $details += "## $name"
    if ($title -ne '') { $details += "_${title}_" }
    $details += ''
    $details += "status: **$status**  exit: **$exitText**  secs: $($res.Seconds)  warnings/errors: $warnN/$errN"
    if ($fails.Count -gt 0) { $details += "failed: " + ($fails -join '; ') }
    if ($diag.Count -gt 0) {
        $details += 'diagnostics (line, kind, message):'
        foreach ($d in ($diag | Select-Object -First 80)) { $details += "- $d" }
    }
    $details += ''
    $details += 'stdout:'
    $details += $fence
    $details += (Clip $res.Stdout.TrimEnd() 6000)
    $details += $fence
    if ($res.Stderr.Trim() -ne '') {
        $details += 'stderr:'
        $details += $fence
        $details += (Clip $res.Stderr.TrimEnd() 4000)
        $details += $fence
    }
    $details += ''

    $color = 'Gray'
    if ($status -like 'PASS*') { $color = 'Green' }
    if ($status -like 'FAIL*' -or $flags.Count -gt 0) { $color = 'Yellow' }
    Write-Host ('{0,-34} {1,-22} exit {2}' -f $name, $status, $exitText) -ForegroundColor $color
    if ($ShowOutput) {
        Write-Host $res.Stdout
        if ($res.Stderr.Trim() -ne '') { Write-Host $res.Stderr -ForegroundColor DarkYellow }
        Write-Host ''
    }
}

$report = @()
$report += "# Probe report $stamp"
$report += ''
$report += "- engine: $Exe"
$report += "- version: $($ver.Stdout.Trim())"
$report += "- mode: $Mode   engine args: $engArgs   probes: $($files.Count)"
$report += ''
$report += '| probe | status | exit | secs | warn/err | note |'
$report += '|---|---|---|---|---|---|'
$report += $rows
$report += ''
$report += $details
Set-Content -LiteralPath (Join-Path $OutDir 'report.md') -Value $report -Encoding UTF8

Write-Host ''
Write-Host ("Report: {0}" -f (Join-Path $OutDir 'report.md')) -ForegroundColor Cyan
