# ASSAB Android Device Acceptance

Physical-device verification for the approved Staging Build 41 release (`com.erp.assab.dev.debug`, version `1.0.0`, `versionCode 41`, release commit `2337417af69c69f9f9f221263974b8f118b5ffb2`).

## Safety and Evidence Guarantees
- **Read-only by default**: The harness never enters credentials automatically or submits, approves, rejects, closes, or mutates business records on Staging.
- **Exact release attestation**: Confirms physical device (`ro.kernel.qemu`/`ro.boot.qemu` != `1`), `versionCode=41`, `versionName=1.0.0`, single `base.apk`, and exact SHA-256 `afaadb4156ef863c6f5bf129507baa66317f0b8aee6444e7ec3b6f0f9198cc76`.
- **Foreground & Privacy Guard**: Refuses `--screenshot` capture whenever another app holds focus or a login form contains populated text; redacts emails, tokens, secrets, phone numbers, and raw serials from logs and failure messages.
- **OEM UIAutomator resilience**: Automatically falls back from `uiautomator dump /dev/tty` to `/data/local/tmp/assab_ui.xml` when MIUI/HyperOS overlays return a null root node.

## Covered Workflows (22 Device Flows + Build Attestation)
1. **Authentication & Release**: `login` (`NATIVE-BUILD-41`, `NATIVE-LOGIN-METHOD`)
2. **Shifts, Cash Handovers & Discrepancies**: `shift-workday`, `handoff-list`, `shift-variance`, `cashier-shifts`
3. **Purchasing, Direct Decisions & Receiving**: `purchase-entry`, `purchase-entry-ar`, `purchase-receiving`, `direct-decisions-list`, `branch-manager`, `brand-owner`
4. **Inventory, Waste & Transfers**: `daily-inventory`, `monthly-inventory`, `waste-entry`, `transfer-orders`
5. **Fixed Assets**: `asset-receipt`, `asset-inventory`
6. **Expenses & Custody**: `custody-ledger`, `mobile-expenses`
7. **Role Restrictions & Tenant Isolation**: `role-isolation-manager`, `role-isolation-cashier`, `role-isolation-owner` (supports repeatable `--forbid-marker`)

## Windows Execution

Run unit tests first:

```powershell
python -m unittest discover -s tool/device_acceptance -v
```

Run a device flow on an authorized physical Android phone (`run-windows.ps1` auto-resolves `py`/`python` and `adb`):

```powershell
powershell -ExecutionPolicy Bypass -File tool/device_acceptance/run-windows.ps1 `
  -Serial <adb-serial> -Flow handoff-list -Marker "Mohamed Cashier A" `
  -Actor "managerA" -CompanyScope "company-1" -BranchScope "branch-a" `
  -Screenshot out/handoff.png -LogOut out/handoff.log -Output out/handoff.json
```

Aggregate multiple run reports into a single ChatGPT-Work-compatible JSON summary:

```powershell
python tool/device_acceptance/aggregate.py --input-dir out --output out/campaign_summary.json
```

If `--serial` is omitted, the runner emits `AWAITING_DEVICE` with exit code `2`.
