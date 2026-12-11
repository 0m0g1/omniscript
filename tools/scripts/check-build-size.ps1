# check-build-size.ps1
# Reports how big the release folder is, what takes the space, and how big a download would be.
#
# Usage (from the repo root):
#   .\check-build-size.ps1                       # Release folder, sizes only
#   .\check-build-size.ps1 -Zip                  # also builds a temp .zip and reports its size
#   .\check-build-size.ps1 -Path bin\Debug-windows-x86_64 -Top 20
#
# With -Zip, the 7-Zip estimate (LZMA2, close to what an tools/tools\installer would give) is added
# when 7z.exe is on PATH or in C:\Program Files\7-Zip.

param(
    [string]$Path = "bin\Release-windows-x86_64",
    [int]$Top = 10,
    [switch]$Zip
)

function Format-Size([long]$bytes) {
    if ($bytes -ge 1GB) { return "{0:N2} GB" -f ($bytes / 1GB) }
    if ($bytes -ge 1MB) { return "{0:N1} MB" -f ($bytes / 1MB) }
    if ($bytes -ge 1KB) { return "{0:N0} KB" -f ($bytes / 1KB) }
    return "$bytes B"
}

if (-not (Test-Path $Path)) {
    Write-Error "Folder not found: $Path  (build first, or pass -Path)"
    exit 1
}

$root  = (Resolve-Path $Path).Path
$files = Get-ChildItem -Path $root -Recurse -File -Force
$total = ($files | Measure-Object -Property Length -Sum).Sum

Write-Host ""
Write-Host "Build folder: $root"
Write-Host ("Files: {0}   Total (unpacked): {1}" -f $files.Count, (Format-Size $total))

# --- Size per top-level item ---
Write-Host ""
Write-Host "By top-level item:"
$rows = foreach ($item in Get-ChildItem -Path $root -Force) {
    if ($item.PSIsContainer) {
        $sum = (Get-ChildItem -Path $item.FullName -Recurse -File -Force |
                Measure-Object -Property Length -Sum).Sum
        $name = $item.Name + "\"
    } else {
        $sum = $item.Length
        $name = $item.Name
    }
    if (-not $sum) { $sum = 0 }
    [pscustomobject]@{ Name = $name; Bytes = [long]$sum }
}
$rows | Sort-Object Bytes -Descending | ForEach-Object {
    $pct = if ($total -gt 0) { 100 * $_.Bytes / $total } else { 0 }
    Write-Host ("  {0,10}  {1,5:N1}%  {2}" -f (Format-Size $_.Bytes), $pct, $_.Name)
}

# --- Largest files ---
Write-Host ""
Write-Host "Largest $Top files:"
$files | Sort-Object Length -Descending | Select-Object -First $Top | ForEach-Object {
    $rel = $_.FullName.Substring($root.Length + 1)
    Write-Host ("  {0,10}  {1}" -f (Format-Size $_.Length), $rel)
}

# --- Compressed size estimate ---
if ($Zip) {
    Write-Host ""
    Write-Host "Compressed size (this can take a minute)..."

    $tmpZip = Join-Path $env:TEMP "omniscript-size-check.zip"
    if (Test-Path $tmpZip) { Remove-Item $tmpZip -Force }
    Compress-Archive -Path (Join-Path $root "*") -DestinationPath $tmpZip -CompressionLevel Optimal
    $zipSize = (Get-Item $tmpZip).Length
    Write-Host ("  .zip (deflate):  {0}  ({1:N0}% of unpacked)" -f (Format-Size $zipSize), (100 * $zipSize / $total))
    Remove-Item $tmpZip -Force

    $sevenZip = (Get-Command 7z.exe -ErrorAction SilentlyContinue).Source
    if (-not $sevenZip -and (Test-Path "C:\Program Files\7-Zip\7z.exe")) {
        $sevenZip = "C:\Program Files\7-Zip\7z.exe"
    }
    if ($sevenZip) {
        $tmp7z = Join-Path $env:TEMP "omniscript-size-check.7z"
        if (Test-Path $tmp7z) { Remove-Item $tmp7z -Force }
        & $sevenZip a -t7z -mx=9 $tmp7z (Join-Path $root "*") | Out-Null
        $sevenSize = (Get-Item $tmp7z).Length
        Write-Host ("  .7z  (LZMA2):    {0}  ({1:N0}% of unpacked)" -f (Format-Size $sevenSize), (100 * $sevenSize / $total))
        Remove-Item $tmp7z -Force
    } else {
        Write-Host "  .7z estimate skipped (7-Zip not found)."
    }
}

Write-Host ""