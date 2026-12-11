<#
.SYNOPSIS
  Lists places in OmniScript (.os) source that another safety check could cover.

.DESCRIPTION
  Array bounds, `.value` null checks and enum-match checks already exist in --safety-check, so they are
  not scanned here. This looks for the other classes in OMNISCRIPT_SAFETY_CONTEXT.txt: divide/modulo,
  shifts, narrowing casts, pointer use, uninitialised variables, escaping locals, overflow hot spots,
  leaks, swallowed errors, huge stack arrays, dead code.

  It reads source text only (comments and strings are blanked first). It is a hint list, not a proof:
  expect some noise, most in `mul`, `div` and `cast`.

.EXAMPLE
  .\safety-scan.ps1                       # scan the current folder
  .\safety-scan.ps1 -Path C:\proj\gb -Top 10
  .\safety-scan.ps1 -Only div,shift,ptr   # just those classes
  .\safety-scan.ps1 -List                 # what each class id means
#>
param(
    [string]$Path = ".",
    [int]$Top = 6,
    [string[]]$Only = @(),
    [switch]$IncludeStd,
    [switch]$List,
    [string]$Out = ".omniscript\safety-scan.txt",
    [switch]$NoCopy
)

$ErrorActionPreference = "Stop"

# id, what it finds, planned check
$Classes = @(
    @{ Id = "div";       What = "divide or modulo by a value that may be 0 (or INT_MIN / -1)";   Plan = "M8 runtime divide check" },
    @{ Id = "div0";      What = "divide or modulo by a literal 0";                                Plan = "M2 compile-time error" },
    @{ Id = "shift";     What = "shift by a variable count (UB when count >= width)";            Plan = "M8 shift check" },
    @{ Id = "shiftbig";  What = "shift by a literal of 32 or more (UB on 32-bit types)";          Plan = "M2 compile-time check" },
    @{ Id = "cast";      What = "explicit narrowing cast (`as u8`, `as i32`, `as int` ...)";     Plan = "M4 narrowing holes, L7 double->int" },
    @{ Id = "ptr";       What = "pointer dereference with no null check visible before it";      Plan = "M7 null-deref check" },
    @{ Id = "ptrarith";  What = "pointer arithmetic (p + n, p++, p -= n)";                       Plan = "Rule 3: already an error inside safe" },
    @{ Id = "unsafe";    What = "malloc / calloc / realloc / free, volatile, asm, packed";       Plan = "Rule 3 errors in safe; packed = L1" },
    @{ Id = "retlocal";  What = "return &local (pointer to a local escapes)";                    Plan = "M1 Rule 4" },
    @{ Id = "uninit";    What = "variable declared with no initial value";                       Plan = "L12 definite-assignment lint" },
    @{ Id = "mul";       What = "multiply of two non-constants (integer overflow hot spot)";     Plan = "L6 overflow trap (low confidence)" },
    @{ Id = "leak";      What = "function that uses `new` but has no delete / defer / arena";    Plan = "L9 temporal / leak candidates" },
    @{ Id = "emptycatch";What = "catch block that does nothing";                                 Plan = "new: swallowed error" },
    @{ Id = "bigstack";  What = "local array of 16384+ elements (stack overflow risk)";          Plan = "new: stack-size check" },
    @{ Id = "deadcode";  What = "statement right after return / break / continue";               Plan = "new: unreachable code" },
    @{ Id = "floateq";   What = "float compared with == or != against a literal";                Plan = "new: float equality" }
)

if ($List) {
    foreach ($c in $Classes) { "{0,-11} {1}`n{2,-11} -> {3}" -f $c.Id, $c.What, "", $c.Plan }
    return
}

$known = @($Classes | ForEach-Object { $_.Id })
foreach ($o in $Only) { if ($known -notcontains $o) { throw "Unknown class '$o'. Run with -List to see the ids." } }
function Want([string]$id) { return ($Only.Count -eq 0) -or ($Only -contains $id) }

$root = (Resolve-Path -LiteralPath $Path).Path
$skipDir = '[\\/](\.git|\.omni|\.omniscript|bin|obj|node_modules)[\\/]'
$files = Get-ChildItem -LiteralPath $root -Recurse -File -Filter *.os |
    Where-Object { ($_.FullName -notmatch $skipDir) -and ($IncludeStd -or $_.FullName -notmatch '[\\/]standard[\\/]') }
if (-not $files) { Write-Host "No .os files under $root (use -IncludeStd to scan standard/)."; return }

# ---- source text helpers ----------------------------------------------------------------------

# Comments removed, string and char contents blanked, line numbers kept.
function Get-CodeLines([string[]]$lines) {
    $res = New-Object string[] $lines.Length
    $inBlock = $false
    for ($n = 0; $n -lt $lines.Length; $n++) {
        $s = $lines[$n]; $len = $s.Length; $i = 0
        $sb = New-Object System.Text.StringBuilder
        while ($i -lt $len) {
            $c = $s[$i]
            if ($inBlock) {
                if ($c -eq '*' -and ($i + 1) -lt $len -and $s[$i + 1] -eq '/') { $inBlock = $false; $i += 2 } else { $i++ }
                continue
            }
            if ($c -eq '/' -and ($i + 1) -lt $len) {
                if ($s[$i + 1] -eq '/') { break }
                if ($s[$i + 1] -eq '*') { $inBlock = $true; $i += 2; continue }
            }
            if ($c -eq '"' -or $c -eq "'" -or $c -eq '`') {
                $q = $c; $i++
                while ($i -lt $len -and $s[$i] -ne $q) { if ($s[$i] -eq '\') { $i++ }; $i++ }
                $i++
                [void]$sb.Append($q).Append($q)
                continue
            }
            [void]$sb.Append($c); $i++
        }
        $res[$n] = $sb.ToString()
    }
    return ,$res
}

$fnStartRe = [regex]'(\)\s*=>\s*[^{;=]*\{)|(^\s*(?:(?:export|safe|static|public|private|async|inline)\s+)*(?:function|fn)\b[^{]*\{)|(\bconstructor\s*\([^)]*\)\s*\{)'
$ptrDeclRe = [regex]'(?<n>[A-Za-z_]\w*)\s*:\s*[A-Za-z_][\w.<>]*\s*\*'
$divRe     = [regex]'(?<![/*])[/%]=?\s*(?<d>[A-Za-z_(][\w.]*)'
$div0Re    = [regex]'(?<![/*])[/%]=?\s*0+(?![\w.])'
$shiftRe   = [regex]'(<<|>>)=?\s*(?<d>[A-Za-z_(][\w.]*)'
$shiftNumRe= [regex]'(<<|>>)=?\s*(?<n>\d+)\b'
$castRe    = [regex]'\bas\s+(?<t>u8|i8|u16|i16|u32|i32|int|char|bool|f32|float)\b(?!\s*\*)'
$unsafeRe  = [regex]'\b(?<k>malloc|calloc|realloc|free|volatile|asm|packed)\b'
$retLocalRe= [regex]'\breturn\s+&\s*[A-Za-z_]\w*'
$uninitRe  = [regex]'^\s*(?:let|var)\s+(?<n>[A-Za-z_]\w*)\s*:\s*[^=;(]+;\s*$'
$mulRe     = [regex]'(?<l>[\w.]+|\))\s*\*\s*(?<r>[A-Za-z_(][\w.]*)'
$newRe     = [regex]'\bnew\b'
$cleanRe   = [regex]'\b(delete|defer|arena|free)\b'
$catchRe   = [regex]'\bcatch\b[^{]*\{\s*\}'
$bigRe     = [regex]':\s*[\w.]+\s*\[\s*(?<n>\d+)\s*\]'
$deadRe    = [regex]'^\s*(?:return\b[^;]*;|break\s*;|continue\s*;)\s*$'
$floatEqRe = [regex]'([=!]=\s*-?\d+\.\d+)|(\d+\.\d+\s*[=!]=)'
$floatCtx  = [regex]'(\d\.\d)|\b(f32|f64|float|double)\b'

$findings = New-Object System.Collections.ArrayList
$lineCount = 0

function Add-Finding([string]$id, [string]$file, [int]$line, [string]$text, [string]$note) {
    [void]$findings.Add([pscustomobject]@{ Id = $id; File = $file; Line = $line; Text = $text.Trim(); Note = $note })
}

function Test-CheckedBefore([string[]]$code, [int]$from, [int]$to, [string]$name) {
    $e = [regex]::Escape($name)
    $chk = [regex]("\b$e\s*(!=|==)\s*(null|nullptr)\b|\b(null|nullptr)\s*(!=|==)\s*$e\b|\bif\s*\(\s*!?\s*$e\s*\)|\b$e\s*&&|!\s*$e\b")
    for ($k = $to; $k -ge $from; $k--) { if ($chk.IsMatch($code[$k])) { return $true } }
    return $false
}

# ---- scan -------------------------------------------------------------------------------------

foreach ($f in $files) {
    $rel = $f.FullName.Substring($root.Length).TrimStart('\', '/')
    $orig = [System.IO.File]::ReadAllLines($f.FullName)
    $code = Get-CodeLines $orig
    $lineCount += $code.Length

    # function ranges and per-function text
    $fnStart = New-Object int[] $code.Length
    $fnText = @{}
    $stack = New-Object System.Collections.Stack
    $depth = 0
    for ($n = 0; $n -lt $code.Length; $n++) {
        $c = $code[$n]
        if ($fnStartRe.IsMatch($c)) { $stack.Push(@($n, $depth)) }
        $fnStart[$n] = if ($stack.Count -gt 0) { $stack.Peek()[0] } else { -1 }
        if ($fnStart[$n] -ge 0) { $fnText[$fnStart[$n]] = [string]$fnText[$fnStart[$n]] + "`n" + $c }
        $depth += ($c.Length - $c.Replace('{', '').Length) - ($c.Length - $c.Replace('}', '').Length)
        while ($stack.Count -gt 0 -and $depth -le $stack.Peek()[1]) { [void]$stack.Pop() }
    }

    # pointer names in this file (`name: T*`)
    $ptrNames = New-Object System.Collections.Generic.HashSet[string]
    foreach ($c in $code) { foreach ($m in $ptrDeclRe.Matches($c)) { [void]$ptrNames.Add($m.Groups['n'].Value) } }
    [void]$ptrNames.Remove('this')
    $ptrAlt = ($ptrNames | ForEach-Object { [regex]::Escape($_) }) -join '|'
    $ptrArrow = $null; $ptrStar = $null; $ptrIndex = $null; $ptrMath = $null
    if ($ptrNames.Count -gt 0) {
        $ptrArrow = [regex]"\b(?<n>$ptrAlt)\s*->"
        $ptrStar  = [regex]"(?<![\w)\]]\s*)\*\s*(?<n>$ptrAlt)\b"
        $ptrIndex = [regex]"\b(?<n>$ptrAlt)\s*\["
        $ptrMath  = [regex]"\b(?<n>$ptrAlt)\s*(\+\+|--|\+=?|-=?(?!>))"
    }

    for ($n = 0; $n -lt $code.Length; $n++) {
        $c = $code[$n]
        if ($c.Trim().Length -eq 0) { continue }
        $ln = $n + 1
        $isFloat = $floatCtx.IsMatch($c)
        $lo = $fnStart[$n]; if ($lo -lt 0) { $lo = [Math]::Max(0, $n - 40) }

        if ((Want 'div0') -and $div0Re.IsMatch($c) -and -not $isFloat) { Add-Finding 'div0' $rel $ln $orig[$n] 'divisor is the literal 0' }

        if ((Want 'div') -and -not $isFloat) {
            foreach ($m in $divRe.Matches($c)) {
                $d = $m.Groups['d'].Value
                if ($d -cmatch '^[A-Z][A-Z0-9_]*$') { continue }
                Add-Finding 'div' $rel $ln $orig[$n] ("divisor `$d`"); break
            }
        }

        if (Want 'shift') {
            foreach ($m in $shiftRe.Matches($c)) {
                $d = $m.Groups['d'].Value
                if ($d -cmatch '^[A-Z][A-Z0-9_]*$') { continue }
                Add-Finding 'shift' $rel $ln $orig[$n] ("count `$d`"); break
            }
        }
        if (Want 'shiftbig') {
            foreach ($m in $shiftNumRe.Matches($c)) {
                if ([int64]$m.Groups['n'].Value -ge 32) { Add-Finding 'shiftbig' $rel $ln $orig[$n] ("count " + $m.Groups['n'].Value); break }
            }
        }

        if (Want 'cast') {
            $m = $castRe.Match($c)
            if ($m.Success) { Add-Finding 'cast' $rel $ln $orig[$n] ("as " + $m.Groups['t'].Value) }
        }

        if ($ptrNames.Count -gt 0) {
            if (Want 'ptr') {
                foreach ($re in @($ptrArrow, $ptrStar, $ptrIndex)) {
                    $m = $re.Match($c)
                    if ($m.Success) {
                        $nm = $m.Groups['n'].Value
                        if (-not (Test-CheckedBefore $code $lo ([Math]::Max($lo, $n - 1)) $nm) -and -not ($c -match ("\b" + [regex]::Escape($nm) + "\s*:\s*[\w.<>]+\s*\*"))) {
                            Add-Finding 'ptr' $rel $ln $orig[$n] ("`$nm`"); break
                        }
                    }
                }
            }
            if (Want 'ptrarith') {
                $m = $ptrMath.Match($c)
                if ($m.Success -and -not ($c -match ("\b" + [regex]::Escape($m.Groups['n'].Value) + "\s*:\s*[\w.<>]+\s*\*"))) {
                    Add-Finding 'ptrarith' $rel $ln $orig[$n] ("`" + $m.Groups['n'].Value + "`")
                }
            }
        }

        if (Want 'unsafe') {
            $m = $unsafeRe.Match($c)
            if ($m.Success) { Add-Finding 'unsafe' $rel $ln $orig[$n] $m.Groups['k'].Value }
        }

        if ((Want 'retlocal') -and $retLocalRe.IsMatch($c)) { Add-Finding 'retlocal' $rel $ln $orig[$n] 'address of a variable is returned' }

        if (Want 'uninit') {
            $m = $uninitRe.Match($c)
            if ($m.Success -and $c -notmatch '\bextern\b') { Add-Finding 'uninit' $rel $ln $orig[$n] ("`" + $m.Groups['n'].Value + "` has no value yet") }
        }

        if ((Want 'mul') -and -not $isFloat -and $c -notmatch '\bas\s+\w+\s*\*') {
            foreach ($m in $mulRe.Matches($c)) {
                $l = $m.Groups['l'].Value; $r = $m.Groups['r'].Value
                if ($l -match '^[\d.]+$' -or $l -cmatch '^[A-Z][A-Z0-9_]*$' -or $r -cmatch '^[A-Z][A-Z0-9_]*$') { continue }
                Add-Finding 'mul' $rel $ln $orig[$n] ("$l * $r"); break
            }
        }

        if ((Want 'leak') -and $newRe.IsMatch($c) -and $fnStart[$n] -ge 0) {
            if (-not $cleanRe.IsMatch([string]$fnText[$fnStart[$n]])) { Add-Finding 'leak' $rel $ln $orig[$n] 'nothing in this function frees it' }
        }

        if ((Want 'emptycatch') -and $catchRe.IsMatch($c)) { Add-Finding 'emptycatch' $rel $ln $orig[$n] 'the error is dropped' }

        if ((Want 'bigstack') -and $fnStart[$n] -ge 0) {
            $m = $bigRe.Match($c)
            if ($m.Success -and [int64]$m.Groups['n'].Value -ge 16384) { Add-Finding 'bigstack' $rel $ln $orig[$n] ($m.Groups['n'].Value + " elements") }
        }

        if ((Want 'deadcode') -and $deadRe.IsMatch($c)) {
            for ($k = $n + 1; $k -lt $code.Length; $k++) {
                $t = $code[$k].Trim()
                if ($t.Length -eq 0) { continue }
                if ($t -notmatch '^(\}|case\b|default\b|else\b|\)|//)') { Add-Finding 'deadcode' $rel ($k + 1) $orig[$k] 'follows a return / break / continue' }
                break
            }
        }

        if ((Want 'floateq') -and $floatEqRe.IsMatch($c)) { Add-Finding 'floateq' $rel $ln $orig[$n] 'exact float comparison' }
    }
}

# ---- report -----------------------------------------------------------------------------------

$sb = New-Object System.Text.StringBuilder
function Out-Line([string]$s) { [void]$sb.AppendLine($s) }

Out-Line ("Safety scan of {0}: {1} files, {2} lines, {3} candidate sites" -f $root, $files.Count, $lineCount, $findings.Count)
Out-Line "(array bounds, .value and enum match are already covered by --safety-check)"
Out-Line ""
Out-Line ("{0,-11}{1,6}{2,7}   {3}" -f "class", "sites", "files", "what -> planned check")
$summary = New-Object System.Text.StringBuilder
foreach ($cl in $Classes) {
    if (-not (Want $cl.Id)) { continue }
    $hits = @($findings | Where-Object { $_.Id -eq $cl.Id })
    if ($hits.Count -eq 0) { continue }
    $fc = @($hits | Select-Object -ExpandProperty File -Unique).Count
    $row = "{0,-11}{1,6}{2,7}   {3} -> {4}" -f $cl.Id, $hits.Count, $fc, $cl.What, $cl.Plan
    Out-Line $row
}
Out-Line ""
$summaryText = $sb.ToString()

$top = New-Object System.Text.StringBuilder
$full = New-Object System.Text.StringBuilder
foreach ($cl in $Classes) {
    if (-not (Want $cl.Id)) { continue }
    $hits = @($findings | Where-Object { $_.Id -eq $cl.Id })
    if ($hits.Count -eq 0) { continue }
    $head = "== {0} ({1}): {2}`n   planned: {3}" -f $cl.Id, $hits.Count, $cl.What, $cl.Plan
    [void]$top.AppendLine($head); [void]$full.AppendLine($head)
    $i = 0
    foreach ($h in $hits) {
        $txt = $h.Text; if ($txt.Length -gt 110) { $txt = $txt.Substring(0, 107) + "..." }
        $row = "   {0}:{1}  {2}   [{3}]" -f $h.File, $h.Line, $txt, $h.Note
        [void]$full.AppendLine($row)
        if ($i -lt $Top) { [void]$top.AppendLine($row) }
        $i++
    }
    if ($hits.Count -gt $Top) { [void]$top.AppendLine(("   ... and {0} more (full list in the report file)" -f ($hits.Count - $Top))) }
    [void]$top.AppendLine(""); [void]$full.AppendLine("")
}

$perFile = $findings | Group-Object File | Sort-Object Count -Descending | Select-Object -First 10
$fileText = New-Object System.Text.StringBuilder
[void]$fileText.AppendLine("Busiest files:")
foreach ($g in $perFile) { [void]$fileText.AppendLine(("   {0,5}  {1}" -f $g.Count, $g.Name)) }

Write-Host $summaryText
Write-Host $top.ToString()
Write-Host $fileText.ToString()

$outPath = $Out
if (-not [System.IO.Path]::IsPathRooted($outPath)) { $outPath = Join-Path (Get-Location).Path $outPath }
$dir = Split-Path -Parent $outPath
if ($dir -and -not (Test-Path -LiteralPath $dir)) { [void](New-Item -ItemType Directory -Path $dir) }
[System.IO.File]::WriteAllText($outPath, $summaryText + "`n" + $full.ToString() + "`n" + $fileText.ToString())
Write-Host "Full list: $outPath"

if (-not $NoCopy) {
    try { Set-Clipboard -Value ($summaryText + $fileText.ToString()); Write-Host "Summary copied to the clipboard." } catch { }
}