param(
  [Parameter(Mandatory=$true)][string]$Output,
  [string]$Serial,
  [ValidateSet('login','branch-manager','brand-owner','handoff-list','purchase-entry','purchase-entry-ar','daily-inventory','waste-entry','asset-receipt')]
  [string]$Flow = 'login',
  [string]$Receipt,
  [string]$Item,
  [string]$Marker
)
$ErrorActionPreference = 'Stop'
$runner = Join-Path $PSScriptRoot 'run.py'
$arguments = @('-3',$runner,'--flow',$Flow,'--output',$Output)
if ($Serial) {
  Get-Command adb -ErrorAction Stop | Out-Null
  $arguments += @('--serial',$Serial)
}
if ($Receipt) { $arguments += @('--receipt',$Receipt) }
if ($Item) { $arguments += @('--item',$Item) }
if ($Marker) { $arguments += @('--marker',$Marker) }
& py @arguments
exit $LASTEXITCODE
