# Run from the OmniScript project root (so "standard/1/..." and "probes/..." resolve).
#   .\run_probes.ps1                      # all probes
#   .\run_probes.ps1 -Filter "T0*"        # subset
#   .\run_probes.ps1 -Os ".\path\Osengine.exe"
# Writes results.md next to this script. Paste results.md back to Claude.

param(
    [string]$Os = ".\bin\Release-windows-x86_64\Osengine.exe",
    [string]$Dir = "docs\examples\probes\omniscript_probes\probes",
    [string]$Filter = "*",
    [string]$Report = "results.md"
)

$ErrorActionPreference = "Continue"
$ansi = '\x1b\[[0-9;]*m'
$rows = New-Object System.Collections.Generic.List[object]
$details = New-Object System.Collections.Generic.List[string]

$files = Get-ChildItem $Dir -Filter "$Filter.os" | Where-Object { $_.Name -ne "helper_mod.os" } | Sort-Object Name

foreach ($f in $files) {
    $src = Get-Content $f.FullName
    $expect = (($src | Where-Object { $_ -match '^// EXPECT:' } | Select-Object -First 1) -replace '^// EXPECT:\s*', '').Trim()
    $mode = (($src | Where-Object { $_ -match '^// MODE:' } | Select-Object -First 1) -replace '^// MODE:\s*', '').Trim()
    $greps = @($src | Where-Object { $_ -match '^// GREP:' } | ForEach-Object { ($_ -replace '^// GREP:\s*', '').Trim() })

    $rel = "$Dir/$($f.Name)"
    if ($mode -eq 'ir') { $a = @('--emit-ir', '-O', '2', $rel) } else { $a = @($rel) }

    $lines = @(& $Os @a 2>&1 | ForEach-Object { ("$_" -replace $ansi, '') })
    $code = $LASTEXITCODE
    $text = ($lines -join "`n")

    # collect RESULT lines
    $res = @{}
    foreach ($l in $lines) {
        if ($l -match '^RESULT (\S+) (.+)$') { $res[$Matches[1]] = $Matches[2].Trim() }
    }

    # actual summary
    if ($res.Count -gt 0) {
        $actual = ($res.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ", "
    } else {
        $first = ($lines | Where-Object { $_.Trim() -ne '' } | Select-Object -First 1)
        if (-not $first) { $first = "(no output)" }
        if ($first.Length -gt 140) { $first = $first.Substring(0, 140) + "..." }
        $actual = "exit=$code; $first"
    }

    # verdict
    if ($expect -eq 'NONE') {
        $verdict = 'RECORD'
    } elseif ($expect -eq 'ERROR') {
        $isErr = ($code -ne 0) -or ($text -match '(?i)error')
        $verdict = if ($isErr -and $res.Count -eq 0) { 'MATCH' } else { 'DIFFERENT' }
    } elseif ($expect -eq 'IR') {
        if ($text.Trim() -eq '') {
            $verdict = 'NO-IR-OUTPUT'
        } else {
            $missing = @($greps | Where-Object { $text -notmatch [regex]::Escape($_) })
            $verdict = if ($missing.Count -eq 0) { 'MATCH' } else { 'DIFFERENT (missing: ' + ($missing -join ' / ') + ')' }
        }
        $actual = "exit=$code; IR lines=$($lines.Count)"
    } else {
        $ok = $true
        foreach ($pair in ($expect -split ',')) {
            $kv = $pair.Trim() -split '=', 2
            if (-not ($res.ContainsKey($kv[0]) -and $res[$kv[0]] -eq $kv[1])) { $ok = $false }
        }
        $verdict = if ($ok) { 'MATCH' } else { 'DIFFERENT' }
    }

    $rows.Add([pscustomobject]@{ Probe = $f.BaseName; Expected = $expect; Actual = $actual; Verdict = $verdict })

    $color = switch -Wildcard ($verdict) { 'MATCH' { 'Green' } 'RECORD' { 'Cyan' } default { 'Yellow' } }
    Write-Host ("{0,-28} {1,-14} {2}" -f $f.BaseName, $verdict, $actual) -ForegroundColor $color

    if ($verdict -ne 'MATCH') {
        $keep = ($lines | Select-Object -First 8) -join "`n"
        $details.Add("### $($f.BaseName)`nexpected: ``$expect```n``````n$keep`n``````n")
    }
}

$md = New-Object System.Collections.Generic.List[string]
$md.Add("# OmniScript probe results")
$md.Add("")
$md.Add("Engine: ``$Os``  |  run: $(Get-Date -Format 's')")
$ver = (& $Os --version 2>&1 | Select-Object -First 1)
$md.Add("Version: ``$ver``")
$md.Add("")
$md.Add("| Probe | Expected | Actual | Verdict |")
$md.Add("|---|---|---|---|")
foreach ($r in $rows) {
    $e = ($r.Expected -replace '\|', '\|'); $a2 = ($r.Actual -replace '\|', '\|')
    $md.Add("| $($r.Probe) | $e | $a2 | $($r.Verdict) |")
}
$md.Add("")
$md.Add("## Output of every non-MATCH probe (first 8 lines)")
$md.Add("")
foreach ($d in $details) { $md.Add($d) }
$md | Set-Content -Encoding utf8 $Report

$m = @($rows | Where-Object { $_.Verdict -eq 'MATCH' }).Count
Write-Host ""
Write-Host "$m / $($rows.Count) matched predictions. Wrote $Report" -ForegroundColor White
