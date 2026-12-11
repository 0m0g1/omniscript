# Checks the --diag-json output for the "text + number" error. Run from the repo root:
#   powershell -ExecutionPolicy Bypass -File docs\examples\probes\diagjson\test.ps1
param([string]$Compiler = ".\bin\Release-windows-x86_64\Osengine.exe")

$file = "docs/examples/probes/diagjson/text_plus_number.os"
$lines = & $Compiler --dry --diag-json $file 2>$null
$diag = $lines | Where-Object { $_ -like '{*' } | ForEach-Object { $_ | ConvertFrom-Json } |
        Where-Object { $_.message -like 'Cannot add a number to a text literal*' } | Select-Object -First 1

if (-not $diag) { Write-Host "FAIL: the error was not reported"; $lines; exit 1 }
$diag | ConvertTo-Json -Depth 6

# Expected:
#   "fixes": [ { "title": "Use a template string", "edits": [ {
#       "file": <same as location.file>, "line": 6, "col": 17, "endLine": 6, "endCol": 46,
#       "old": "\"wrong the answer was\" +  ans",
#       "text": "`wrong the answer was ${ans}`" } ] } ]
$edit = $diag.fixes[0].edits[0]
$ok = $diag.fixes[0].title -ceq "Use a template string" -and
      $edit.file -ceq $diag.location.file -and
      $edit.line -eq 6 -and $edit.col -eq 17 -and $edit.endLine -eq 6 -and $edit.endCol -eq 46 -and
      $edit.old -ceq '"wrong the answer was" +  ans' -and
      $edit.text -ceq '`wrong the answer was ${ans}`'

if ($ok) { Write-Host "PASS"; exit 0 }
Write-Host "FAIL: unexpected fix"; exit 1
