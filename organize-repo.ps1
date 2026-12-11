# organize-repo.ps1
# One-time reorganization of the OmniScript repo.
# Run from anywhere inside the repo (needs a clean working tree):
#   powershell -ExecutionPolicy Bypass -File .\organize-repo.ps1
#
# What it does
#   1. docs/       -> docs/guide, docs/compiler (+ book/ as docs/compiler/api), docs/internal
#   2. docs/examples -> examples/ (demos), tests/ (probes and regression tests), benchmarks/
#   3. installer/, scripts/, resources/ -> tools/
#   4. include/omniscript/*.h -> grouped subfolders (Core, Frontend, Semantic, Safety, ...)
#   5. Rewrites every path that moved (#include <omniscript/...>, "docs/examples/..." in .os
#      files, README links, premake, the installer script) so the build keeps working.
# Uses git mv, so history follows the files. Undo before committing with:
#   git reset --hard; git clean -fd

$ErrorActionPreference = 'Stop'
$root = (git rev-parse --show-toplevel).Trim()
Set-Location $root

if (git status --porcelain) { throw "Working tree is not clean. Commit or stash first." }

$map = New-Object System.Collections.Generic.List[object]   # @(old, new) pairs for the path rewrite

function Move-Git([string]$from, [string]$to) {
    if (-not (Test-Path -LiteralPath $from)) { Write-Warning "missing, skipped: $from"; return }
    if (Test-Path -LiteralPath $to) { throw "destination already exists: $to" }
    $dir = Split-Path $to -Parent
    if ($dir -and -not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    if (Test-Path -LiteralPath $from -PathType Container) {
        # Big folders: renaming the whole folder at once fails on Windows when anything
        # (Defender, indexer, editor) touches one file. robocopy moves file by file and retries.
        robocopy $from $to /E /MOVE /R:5 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE): $from -> $to" }
        if (Test-Path -LiteralPath $from) { Remove-Item -LiteralPath $from -Recurse -Force }
        $global:LASTEXITCODE = 0
    } else {
        Move-Item -LiteralPath $from -Destination $to
    }
    # git add -A at the end stages these as renames, so history still follows the files.
    $map.Add(@($from, $to))
}

# Moves every name in $names from $srcDir into $dstDir (files or folders).
function Move-GitGroup([string]$srcDir, [string[]]$names, [string]$dstDir) {
    foreach ($n in $names) { Move-Git "$srcDir/$n" "$dstDir/$n" }
}

# ------------------------------------------------------------------ 1. docs
Write-Host "== docs" -ForegroundColor Cyan
$guide = 'intro.md','overview.md','gettingstarted.md','syntax.md','datatypes.md','strings.md',
         'operations.md','controlflow.md','functions.md','classesandstructs.md','optionals.md',
         'ffi.md','externalbindings.md','ui-guide.md','OMNISCRIPT_SYNTAX_GUIDE.md',
         'OMNISCRIPT_UI_CANVAS_GUIDE.md','OMNISCRIPT_INTERFACES_AND_CAN_AS_GUIDE.md',
         'OMNISCRIPT_MODULE_SYSTEM.md','PACKAGES.md'
Move-GitGroup 'docs' $guide 'docs/guide'

$compiler = 'Compiler.md','SymbolTable.md','buildinstructions.md','OMNISCRIPT_STD_ARCHITECTURE.md'
Move-GitGroup 'docs' $compiler 'docs/compiler'

$internal = 'OMNISCRIPT_CAN_AS_HANDOFF.md','OMNISCRIPT_CAN_AS_INTERFACES_HANDOFF.md',
            'OMNISCRIPT_CLASS_CONTEXT_DUMP_11.txt','OMNISCRIPT_HIGHLEVEL_PLAN.md',
            'OMNISCRIPT_IMPLEMENTATION_MAP.txt','OMNISCRIPT_PACKAGE_MANAGER_HANDOFF.md',
            'OMNISCRIPT_SAFETY_CONTEXT.txt','OMNISCRIPT_STD_MODULE_PLAN.md','OMNISCRIPT_STD_PLAN.md',
            'OMNISCRIPT_TESTING_PROJECTS.md','OMNISCRIPT_bgs_context.txt',
            'omniscript-cross-platform-plan.md','temp.md'
Move-GitGroup 'docs' $internal 'docs/internal'

Move-Git 'book' 'docs/compiler/api'
Move-Git 'docs/CHANGELOG.md' 'CHANGELOG.md'
# docs/std.md, docs/std-index.md stay: Osengine --doc-all / --doc-list writes them there.
# docs/OMNISCRIPT_BUGS_AND_LIMITATIONS.md stays at the top of docs/.

# ------------------------------------------------------------------ 2. examples / tests
Write-Host "== examples and tests" -ForegroundColor Cyan
$ex = 'docs/examples'

# Benchmarks
Move-Git "$ex/bench" 'benchmarks'

# Language feature demos
Move-GitGroup $ex @('01_null_safety_bad.os','01_null_safety_good.os','classes.os','enums.os','generics.os',
            'namespaces.os','strings.os','types.os','function-overloading.os','templatestructs.os',
            'osobject.os','destructor_demo.os','ownership_demo.os','forloop.os','Rc.os',
            'assembly.os','Embedded.os','ffisample.h') 'examples/language'

# Small programs and std library use
Move-GitGroup $ex @('hello.os','hello_2.os','fib.os','factorial.os','bf.os','Calculator.os','word_counter.os',
            'date.os','time.os','timer.os','path.os','file.os','json.os','http.os','math.os',
            '03_script_speed.os','mini.os','grep','computer_assignment','pharmacy','gb') 'examples/programs'

# Graphics, UI, audio
Move-GitGroup $ex @('02_window.os','bouncer.os','city.os','dual_particles.os','graphics.os',
            'graphicsbeautiful.os','filepicker_demo.os','titlebar_demo.os','showcase.os',
            'dual_window_city','opengl','vk','audio','osbrowser') 'examples/graphics'
Move-GitGroup $ex @('icon.ico','icon.png') 'examples/assets'

# Bare metal / embedded
Move-GitGroup $ex @('mini_os','esp','interrupts','serial_hello.os') 'examples/systems'

# Probes (single-question compiler checks)
Move-Git "$ex/probes" 'tests/probes'
Move-Git "$ex/probe" 'tests/probes/p33'
Move-Git "$ex/syntax_probe" 'tests/probes/syntax'
# docs/examples/k_probe.os is an exact copy of probes/k_probe.os
git rm -q -- "$ex/k_probe.os"; $map.Add(@("$ex/k_probe.os", 'tests/probes/k_probe.os'))
Get-ChildItem $ex -File | Where-Object {
    $_.Name -match '^(p\d+[a-z]?_|q\d+_)' -or $_.Name -match 'probe'
} | ForEach-Object { Move-Git "$ex/$($_.Name)" "tests/probes/$($_.Name)" }

# Regression tests by area
Get-ChildItem $ex -File -Filter 'match_*.os' | ForEach-Object { Move-Git "$ex/$($_.Name)" "tests/match/$($_.Name)" }
Move-Git "$ex/ownership" 'tests/ownership'
Move-GitGroup $ex @('align_tests','offsetoff_tests','packed_patch','volatile_tests','asm_patch') 'tests/layout'
Move-Git "$ex/tests_ffi" 'tests/ffi'
Move-GitGroup $ex @('mod_a.os','mod_b.os','modtest.os') 'tests/modules'

# Everything left in docs/examples is a test / scratch file
Get-ChildItem $ex | ForEach-Object { Move-Git "$ex/$($_.Name)" "tests/misc/$($_.Name)" }
$map.Add(@($ex, 'examples'))   # any remaining generic link to the old folder

# ------------------------------------------------------------------ 3. tools
Write-Host "== tools" -ForegroundColor Cyan
Move-Git 'installer' 'tools/installer'
Move-Git 'scripts'   'tools/scripts'
Move-Git 'resources' 'tools/resources'

# ------------------------------------------------------------------ 4. headers
Write-Host "== headers" -ForegroundColor Cyan
$inc = 'include/omniscript'
$groups = [ordered]@{
    'Core'        = 'Core.h','utils.h','Console.h','FileSpan.h','Application.h'
    'Frontend'    = 'Lexer.h','Tokens.h','Parser.h'
    'Semantic'    = 'Symboltable.h','MemberModifiers.h','FunctionAttributes.h','VariableAttributes.h'
    'Safety'      = 'SafeRanges.h','SafeRegions.h','SafeConstant.h','NullCheckLint.h'
    'Diagnostics' = 'CompilationErrors.h','FixSuggestions.h','WarningRange.h'
    'Driver'      = 'Engine.h','EngineConfigs.h','Compiler.h','BuildCache.h'
    'Backends'    = 'Backend.h','AsmEmit.h'
    'Target'      = 'Target_config.h','CPUFeatures.h','LibraryPaths.h'
    'Modules'     = 'PkgCli.h','PkgFetch.h'
    'Tooling'     = 'Formatter.h','DocGen.h'
}
# omniscript_pch.h stays at include/omniscript/ (precompiled header).
$headerMap = @{}
foreach ($g in $groups.Keys) {
    foreach ($h in $groups[$g]) {
        if (Test-Path "$inc/$h") {
            New-Item -ItemType Directory -Force "$inc/$g" | Out-Null
            git mv -- "$inc/$h" "$inc/$g/$h"
            if ($LASTEXITCODE) { throw "git mv failed: $h" }
            $headerMap[$h] = "$g/$h"
        } else { Write-Warning "header missing, skipped: $h" }
    }
}

# ------------------------------------------------------------------ 5. rewrite references
Write-Host "== rewriting references" -ForegroundColor Cyan
$exts = '.os','.md','.markdown','.txt','.lua','.ps1','.iss','.cmd','.cpp','.cc','.c','.h','.hpp','.json','.toml'
$files = git ls-files | Where-Object {
    $_ -notlike 'dependencies/*' -and $exts -contains [IO.Path]::GetExtension($_).ToLower()
}

# Longest old path first, so specific moves win over folder-level ones.
$rules = foreach ($p in ($map | Sort-Object { $_[0].Length } -Descending)) {
    foreach ($sep in '/', '\') {
        $old = $p[0].Replace('/', $sep); $new = $p[1].Replace('/', $sep)
        [pscustomobject]@{
            Rx  = [regex]('(?<![\w.\-])' + [regex]::Escape($old) + '(?=[/\\"''`)\s>\]#:;,]|$)')
            New = $new
        }
    }
}
$hdrRules = foreach ($h in $headerMap.Keys) {
    [pscustomobject]@{
        Rx  = [regex]('(?i)(?<=omniscript[/\\])' + [regex]::Escape($h) + '(?=[>"])')
        New = $headerMap[$h]
    }
}

$utf8 = New-Object System.Text.UTF8Encoding($false)
$changed = 0
foreach ($f in $files) {
    $full = Join-Path $root $f
    $text = [IO.File]::ReadAllText($full)
    $orig = $text
    foreach ($r in $rules) { $text = $r.Rx.Replace($text, [string]$r.New.Replace('$', '$$')) }
    if ($f -match '\.(cpp|cc|c|h|hpp)$') {
        foreach ($r in $hdrRules) { $text = $r.Rx.Replace($text, $r.New) }
    }
    if ($text -ne $orig) { [IO.File]::WriteAllText($full, $text, $utf8); $changed++ }
}
Write-Host "  $changed files updated"

# Installer script now sits one folder deeper.
$iss = 'tools/installer/omniscript.iss'
$t = [IO.File]::ReadAllText("$root/$iss")
$t = $t.Replace('"..\bin\', '"..\..\bin\').Replace('LicenseFile=..\', 'LicenseFile=..\..\').Replace('OutputDir=..\', 'OutputDir=..\..\')
[IO.File]::WriteAllText("$root/$iss", $t, $utf8)

# premake: examples no longer live in docs/, and docs/internal should not ship.
$pm = [IO.File]::ReadAllText("$root/premake5.lua")
$pm = $pm.Replace('local xd = ship_examples and "" or " /XD examples"', 'local xd = " /XD internal"')
$pm = $pm.Replace('-- docs/ -> bin/<cfg>/docs (/MIR keeps it in step; examples skipped unless ship_examples)',
                  '-- docs/ -> bin/<cfg>/docs (/MIR keeps it in step; docs/internal is not shipped)')
[IO.File]::WriteAllText("$root/premake5.lua", $pm, $utf8)

# ------------------------------------------------------------------ 6. index READMEs
Write-Host "== index files" -ForegroundColor Cyan
@'
# OmniScript documentation

| Folder | What is in it |
|---|---|
| [`guide/`](guide/) | Learning and using the language: syntax, types, functions, classes, optionals, FFI, modules, packages, UI |
| [`compiler/`](compiler/) | How the compiler works, build instructions, symbol table, std architecture; [`api/`](compiler/api/) documents the engine classes |
| [`std.md`](std.md), [`std-index.md`](std-index.md) | Standard library reference (generated by `Osengine --doc-all` / `--doc-list`) |
| [`OMNISCRIPT_BUGS_AND_LIMITATIONS.md`](OMNISCRIPT_BUGS_AND_LIMITATIONS.md) | Known bugs and limits |
| [`internal/`](internal/) | Design plans, handoff notes and context dumps for contributors. Not shipped with releases |

Start with [`guide/gettingstarted.md`](guide/gettingstarted.md), or [`guide/OMNISCRIPT_SYNTAX_GUIDE.md`](guide/OMNISCRIPT_SYNTAX_GUIDE.md) for the whole language on one page.

Runnable code lives in [`../examples/`](../examples/), tests in [`../tests/`](../tests/).
'@ | Set-Content -Encoding utf8 'docs/README.md'

@'
# Examples

| Folder | What is in it |
|---|---|
| [`language/`](language/) | One feature per file: classes, enums, generics, null safety, ownership, FFI |
| [`programs/`](programs/) | Small complete programs: hello, calculator, grep, JSON, HTTP, a Game Boy core (`gb/`) |
| [`graphics/`](graphics/) | Windows, canvas, OpenGL, Vulkan, audio, the OmniScript browser |
| [`systems/`](systems/) | Bare metal: a mini OS, ESP boards, interrupts, serial |
| [`assets/`](assets/) | Icons used by the examples |

Run one from the repo root, for example:

```
Osengine examples/programs/hello.os
```
'@ | Set-Content -Encoding utf8 'examples/README.md'

@'
# Tests

| Folder | What is in it |
|---|---|
| [`probes/`](probes/) | Small programs that each check one compiler behavior (expected result is in the file header) |
| [`match/`](match/) | `match` expressions |
| [`ownership/`](ownership/) | Scope exit, defer, moves, arenas |
| [`layout/`](layout/) | Alignment, `offsetof`, packed structs, volatile, inline asm |
| [`ffi/`](ffi/) | C interop |
| [`modules/`](modules/) | Imports between files |
| [`misc/`](misc/) | Everything else |

Benchmarks are in [`../benchmarks/`](../benchmarks/).
'@ | Set-Content -Encoding utf8 'tests/README.md'

git add -A
Write-Host ""
Write-Host "Done. Review with:  git status   and   git diff --cached --stat -M" -ForegroundColor Green
Write-Host "Then rebuild (premake + make) to confirm the header moves, and commit."