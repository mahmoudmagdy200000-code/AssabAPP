param(
    [ValidateSet(
        "login",
        "branch-manager",
        "brand-owner",
        "handoff-list",
        "purchase-entry",
        "purchase-entry-ar",
        "daily-inventory",
        "waste-entry",
        "asset-receipt",
        "shift-workday",
        "shift-variance",
        "cashier-shifts",
        "purchase-receiving",
        "direct-decisions-list",
        "monthly-inventory",
        "transfer-orders",
        "asset-inventory",
        "custody-ledger",
        "mobile-expenses",
        "role-isolation-manager",
        "role-isolation-cashier",
        "role-isolation-owner"
    )]
    [string]$Flow = "login",
    [string]$Serial,
    [string]$Receipt,
    [string]$Item,
    [string]$Marker,
    [string[]]$ForbidMarker,
    [string]$Actor,
    [string]$CompanyScope,
    [string]$BranchScope,
    [string]$BeforeState,
    [string]$AfterState,
    [string[]]$TransactionId,
    [string]$Screenshot,
    [string]$LogOut,
    [string]$Output = "tool/device_acceptance/out/android-acceptance.json"
)

$ErrorActionPreference = "Stop"

# Ensure adb is reachable when Android platform-tools are installed in standard locations.
if (-not (Get-Command adb -ErrorAction SilentlyContinue)) {
    foreach ($candidate in @(
        (Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools"),
        "C:\tools\android-sdk\platform-tools"
    )) {
        if (Test-Path (Join-Path $candidate "adb.exe")) {
            $env:PATH = "$candidate;" + $env:PATH
            break
        }
    }
}

$pyCmd = $null
$pyPrefix = @()
if (Get-Command py -ErrorAction SilentlyContinue) {
    $pyCmd = "py"
    $pyPrefix = @("-3")
} elseif (Get-Command python -ErrorAction SilentlyContinue) {
    $pyCmd = "python"
} elseif (Get-Command python3 -ErrorAction SilentlyContinue) {
    $pyCmd = "python3"
} else {
    throw "Python 3 interpreter not found on PATH."
}

$arguments = @("tool/device_acceptance/run.py", "--flow", $Flow, "--output", $Output)
if ($Serial) { $arguments += @("--serial", $Serial) }
if ($Receipt) { $arguments += @("--receipt", $Receipt) }
if ($Item) { $arguments += @("--item", $Item) }
if ($Marker) { $arguments += @("--marker", $Marker) }
foreach ($m in $ForbidMarker) { if ($m) { $arguments += @("--forbid-marker", $m) } }
if ($Actor) { $arguments += @("--actor", $Actor) }
if ($CompanyScope) { $arguments += @("--company-scope", $CompanyScope) }
if ($BranchScope) { $arguments += @("--branch-scope", $BranchScope) }
if ($BeforeState) { $arguments += @("--before-state", $BeforeState) }
if ($AfterState) { $arguments += @("--after-state", $AfterState) }
foreach ($t in $TransactionId) { if ($t) { $arguments += @("--transaction-id", $t) } }
if ($Screenshot) { $arguments += @("--screenshot", $Screenshot) }
if ($LogOut) { $arguments += @("--log-out", $LogOut) }

& $pyCmd @($pyPrefix + $arguments)
exit $LASTEXITCODE
