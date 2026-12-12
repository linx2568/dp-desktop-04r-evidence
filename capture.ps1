# Background window capture for the DP-DESKTOP-04R evidence set.
#
# It captures the already-running Release window with the verified WGC helper
# (Windows Graphics Capture). The helper targets the window by title and never
# calls SetForegroundWindow, SetFocus, SendInput or switches the user's virtual
# desktop. Capturing a covered window is expected to work; a minimized window
# is not a supported target.
#
# Usage (no machine-specific path literals):
#   pwsh -NoProfile -File capture.ps1 -WindowTitle "只读监控"
#   pwsh -NoProfile -File capture.ps1 -WindowTitle "只读监控" -OutDir <dir> `
#       -HelperPath <path-to-dp-wgc.exe>
param(
    [Parameter(Mandatory = $true)][string]$WindowTitle,
    [string]$OutDir = $PSScriptRoot,
    [string]$HelperPath = (Join-Path $env:TEMP 'dp-wgc\target\release\dp-wgc.exe'),
    [Parameter(Mandatory = $true)][string]$Name
)
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $HelperPath)) {
    throw "WGC helper not found: $HelperPath"
}
$out = Join-Path $OutDir $Name
& $HelperPath $out $WindowTitle
if ($LASTEXITCODE -ne 0) { throw "dp-wgc exited $LASTEXITCODE" }
if (-not (Test-Path -LiteralPath $out)) { throw "capture was not written: $out" }

$file = Get-Item -LiteralPath $out
$sha = (Get-FileHash -LiteralPath $out -Algorithm SHA256).Hash
"captured=$($file.Name) bytes=$($file.Length) sha256=$sha"
