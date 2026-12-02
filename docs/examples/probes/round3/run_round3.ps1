# Run from the project root:  .\docs\examples\probes\round3\run_round3.ps1
# Writes round3_out.txt next to this script and prints EVERY line (nothing is filtered).
$os  = ".\bin\Release-windows-x86_64\Osengine.exe"
$dir = Split-Path -Parent $MyInvocation.MyCommand.Path
$out = Join-Path $dir "round3_out.txt"
$rel = $dir.Substring((Get-Location).Path.Length).TrimStart('\','/')
Remove-Item $out -ErrorAction SilentlyContinue
Get-ChildItem $dir -Filter "t*.os" | Sort-Object Name | ForEach-Object {
    $f = Join-Path $rel $_.Name
    "===== $($_.Name) =====" | Add-Content -Encoding utf8 $out
    if ($_.Name -like "t09*") { $res = & $os $f alpha beta *>&1 } else { $res = & $os $f *>&1 }
    "(exit $LASTEXITCODE)" | Add-Content -Encoding utf8 $out
    $res | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m','' } | Add-Content -Encoding utf8 $out
}
Get-Content $out
