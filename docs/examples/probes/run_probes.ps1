# Run from the project root. Each probe is its own file so one compile error can't hide the rest.
$os = ".\bin\Release-windows-x86_64\Osengine.exe"
Get-ChildItem docs/examples/probes/p*.os | Sort-Object Name | ForEach-Object {
  "===== $($_.Name) ====="
  & $os "docs/examples/probes/$($_.Name)" *>&1
} | ForEach-Object { "$_" -replace '\x1b\[[0-9;]*m','' } | Set-Content -Encoding utf8 probes_out.txt
Write-Host "wrote probes_out.txt"
# p10_args: also try  & $os docs/examples/probes/p10_args.os -- a b   (arg syntax unverified)
