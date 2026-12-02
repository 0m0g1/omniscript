# Parser test runner. Run from the project root:  .\docs\examples\tests_ffi\ffi\run.ps1
#   -Os     path to Osengine.exe
#   -Dump   path to a built ffi_dump (optional; see ffi_dump.cpp) for raw emitter output without the engine
#
# 1. builds ffitest.dll
# 2. loads each probe header with libclang (and, for comparison, with CHeaderParser via OMNISCRIPT_NO_CLANG=1).
#    Engine errors (link errors, "failed to parse generated OmniScript") always count as failures for libclang.
#    If the engine prints the generated declarations (needs OMNISCRIPT_FFI_DEBUG support, see ExternResolver.cpp),
#    the output is also checked pattern by pattern.
# 3. runs ffitest.os against the DLL
param(
    [string]$Os   = ".\bin\Release-windows-x86_64\Osengine.exe",
    [string]$Dump = ""
)
$ErrorActionPreference = "Continue"
$t = "docs/examples/tests_ffi/ffi"
$script:fail = 0

function Ok([string]$label)   { Write-Host "  ok    $label" -ForegroundColor Green }
function Bad([string]$label, [string]$why) { Write-Host "  FAIL  $label   ($why)" -ForegroundColor Red; $script:fail++ }
function Expect([string]$text, [string]$pattern, [string]$label) {
    if ($text -match $pattern) { Ok $label } else { Bad $label "no match for: $pattern" }
}
function ExpectNot([string]$text, [string]$pattern, [string]$label) {
    if ($text -notmatch $pattern) { Ok $label } else { Bad $label "unexpected match: $pattern" }
}
function Gen([string]$file, [bool]$noClang) {
    if ($noClang) { $env:OMNISCRIPT_NO_CLANG = "1" } else { Remove-Item Env:OMNISCRIPT_NO_CLANG -ErrorAction SilentlyContinue }
    $env:OMNISCRIPT_FFI_DEBUG = "1"
    $out = & $Os "$t/$file" --dry --debug *>&1 | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m','' }
    Remove-Item Env:OMNISCRIPT_NO_CLANG, Env:OMNISCRIPT_FFI_DEBUG -ErrorAction SilentlyContinue
    $name = [IO.Path]::GetFileNameWithoutExtension($file) + $(if ($noClang) { ".hand" } else { ".clang" }) + ".txt"
    $out | Set-Content -Encoding utf8 "$t/$name"
    return ($out -join "`n")
}
$engineErr = "error|terminate called|Failed to parse|not registered"

Write-Host "== build ffitest.dll"
& "$PSScriptRoot\build.ps1"

Write-Host "`n== C header (ffitest.h), libclang"
$c = Gen "gen_c.os" $false
ExpectNot $c $engineErr "engine reports no errors"
if ($c -match "generated \.os for") {
    Expect    $c "parsed with libclang"                       "libclang was used"
    Expect    $c "struct FtMixed \{[^}]*d: double"            "padded struct is a real struct"
    Expect    $c "struct FtNested \{[^}]*pos: FtVec2"         "nested struct field"
    Expect    $c "values: u64\[4\]"                           "array of pointers -> u64[N]"
    Expect    $c "_reserved: int"                             "'_' fields are kept (layout)"
    Expect    $c "FtValue\] emitted as a 8-byte blob"         "union -> blob"
    Expect    $c "FtFlags\] emitted as a 8-byte blob"         "bitfields -> blob"
    Expect    $c "FtEvent\] emitted as a 8-byte blob"         "anonymous union member -> blob"
    Expect    $c "FtPacked\] emitted as a 5-byte blob"        "packed struct -> blob"
    Expect    $c "const FT_BOTH: int"                         "macro referring to macros"
    Expect    $c "from_: int, type_: int, new_: int"          "keyword parameter names renamed"
    Expect    $c "fn ft_sum_ints\(n: int, \.\.\.\)"           "variadic"
    Expect    $c "let ft_counter: int"                        "exported variable"
    ExpectNot $c "ft_inline_helper"                           "static inline function skipped"
    ExpectNot $c "FT_CAST|FT_CHAR"                            "cast / char-literal macros dropped (known gap)"
} else {
    Write-Host "  note  engine printed no generated declarations (rebuild with the OMNISCRIPT_FFI_DEBUG change); pattern checks skipped" -ForegroundColor Yellow
}

Write-Host "`n== C++ header (ffitest_cpp.hpp), libclang"
$p = Gen "gen_cpp.os" $false
ExpectNot $p $engineErr                                       "engine reports no errors (every bound symbol exists in the DLL)"
ExpectNot $p "ft_plain_cpp_func|mangled_add"                  "C++-linkage functions not bound"
if ($p -match "generated \.os for") {
    Expect $p "fn ft_c_in_cpp"                                "extern ""C"" function bound"
    Expect $p "skipped 'ft_plain_cpp_func': C\+\+ linkage"    "file-scope C++ function skipped"
    Expect $p "skipped 'ft::mangled_add': C\+\+ linkage"      "namespaced function skipped"
    Expect $p "Widget\] emitted as a 16-byte blob"            "vtable struct -> blob"
}

Write-Host "`n== umbrella header (ffitest_umbrella.h), libclang"
$u = Gen "gen_umbrella.os" $false
ExpectNot $u $engineErr                                       "engine reports no errors (ft_sub_id from the sibling header links)"
if ($u -match "generated \.os for") {
    Expect    $u "fn ft_umbrella_marker"                      "own declaration"
    Expect    $u "struct FtVec2"                              "type from included project header"
    Expect    $u "struct FtSub"                               "type from sibling header"
    Expect    $u "const FT_SUB_CONST: int = 77"               "macro from sibling header"
    ExpectNot $u "uint8_t|size_t|\bva_list\b"                 "nothing from system headers"
}

Write-Host "`n== same headers with the old parser (OMNISCRIPT_NO_CLANG=1) - information only, not counted"
foreach ($f in "gen_c.os","gen_cpp.os","gen_umbrella.os") {
    $h = Gen $f $true
    $n = ([regex]::Matches($h, "error")).Count
    Write-Host "  $f : $n engine error line(s) with CHeaderParser"
}
Write-Host "  wrote $t/gen_*.hand.txt and gen_*.clang.txt; diff them to see what libclang changes"

if ($Dump) {
    Write-Host "`n== raw emitter output via ffi_dump"
    & $Dump "$t/ffitest.h" | Set-Content -Encoding utf8 "$t/ffi_dump_c.txt"
    Write-Host "  wrote $t/ffi_dump_c.txt"
}

Write-Host "`n== runtime test (ffitest.os)"
# The engine does not turn main()'s return value into its exit code, so count the FAIL lines instead.
$rtOut = & $Os "$t/ffitest.os" 2>&1 | ForEach-Object { "$_" }
$rtOut | ForEach-Object { if ($_ -match '^FAIL') { Write-Host $_ -ForegroundColor Red } else { Write-Host $_ } }
$rt = @($rtOut | Where-Object { $_ -match '^FAIL' }).Count
if ($LASTEXITCODE -ne 0) { $rt++ }

Write-Host ""
if ($script:fail -eq 0 -and $rt -eq 0) { Write-Host "ALL GOOD" -ForegroundColor Green; exit 0 }
Write-Host "generation checks failed: $($script:fail), runtime failures: $rt" -ForegroundColor Red
exit 1
