# Downloads third-party headers from GitHub into .\third_party (raw.githubusercontent.com).
# The repository already ships them, so you only need this to refresh them, change versions, or add more.
#
#   .\fetch_headers.ps1                       re-download everything listed in third_party\headers.psd1
#   .\fetch_headers.ps1 -Only vulkan,glfw     only these entries
#   .\fetch_headers.ps1 -Repo owner/name -Ref v1.2.3 -Path include/foo.h [-Local folder\foo.h]
#                                             fetch one extra file (keeps its directory layout under third_party\extra\<name>)
param(
    [string[]]$Only = @(),
    [string]$Repo = "", [string]$Ref = "master", [string]$Path = "", [string]$Local = ""
)
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$root = Join-Path $PSScriptRoot "third_party"

function Get-Raw([string]$repo, [string]$ref, [string]$remote, [string]$dest) {
    $url = "https://raw.githubusercontent.com/$repo/$ref/$remote"
    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $dest
        Write-Host ("  ok    {0}  ({1:N0} bytes)" -f $dest.Substring($root.Length + 1), (Get-Item $dest).Length)
    } catch {
        Write-Host "  FAIL  $url  ($($_.Exception.Message))" -ForegroundColor Red
        $script:failed++
    }
}
$script:failed = 0

if ($Repo) {
    if (-not $Path) { throw "-Path is required with -Repo" }
    if (-not $Local) { $Local = Join-Path ("extra\" + ($Repo -replace '/', '_')) $Path }
    Write-Host "== $Repo@$Ref $Path"
    Get-Raw $Repo $Ref $Path (Join-Path $root $Local)
    Write-Host "`nTry it:  .\stress.ps1 -Header third_party\$Local"
} else {
    $manifest = Import-PowerShellDataFile (Join-Path $root "headers.psd1")
    foreach ($h in $manifest.Headers) {
        if ($Only.Count -and ($Only -notcontains $h.Name)) { continue }
        Write-Host "== $($h.Name)  ($($h.Repo)@$($h.Ref))"
        foreach ($f in $h.Files) { Get-Raw $h.Repo $h.Ref $f.Remote (Join-Path $root $f.Local) }
    }
}
if ($script:failed) { Write-Host "`n$script:failed download(s) failed" -ForegroundColor Red; exit 1 }
Write-Host "`ndone"
