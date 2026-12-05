# Android acceptance on the installed Build 41

The runner uses Android UI Automator through ADB against the installed Flutter application. The signed APK stays installed. No test build or instrumentation APK is substituted. Python 3.11+ and Android SDK Platform-Tools are required. Use a dedicated physical test phone with USB debugging authorized. Open the app on the unlocked device.

## Windows PowerShell

From the repository root, list devices and select the exact serial. Allocate a fresh evidence directory for every campaign.

```powershell
adb devices -l
$serial = Read-Host "Test device serial"
$campaign = Join-Path $env:TEMP ("ASSAB-native-" + [guid]::NewGuid())
New-Item -ItemType Directory -Path $campaign | Out-Null
py -3 tool/device_acceptance/run.py --output "$campaign/awaiting.json"
```

Omitting the serial emits four AWAITING_DEVICE rows and exits with 2. To run the login navigation test, start on the signed-out email or phone login page with empty fields. The runner switches method and verifies the reverse navigation. It never submits credentials.

```powershell
py -3 tool/device_acceptance/run.py --serial $serial --output "$campaign/login.json"
```

For the purchase screen, arrange the isolated two-company SETUP-00 dataset through the authorized setup workflow. In company A use one direct-supplier receipt, one item, a pre-tax line of SAR 1,000.00, the default 5%/SAR 100 tolerance, and an excess of SAR 50.01. Use a different company B with separate branch and users for the independent isolation journey. Record real synthetic receipt numbers and line names from setup. Open the Purchase differences receipts list using the branch manager assigned to that branch. Keep the entire card, action buttons and amount visible on the test phone. Run the first command below, then sign into the same company and brand as the owning brand owner, navigate to the same list, and run the second. Any required Staging setup/login authorization is separate. Both tests open a read-only detail and inspect controls. Neither test confirms or rejects an approval.

```powershell
$receipt = Read-Host "Synthetic receipt number"
$item = Read-Host "Unique synthetic item name"
py -3 tool/device_acceptance/run.py --serial $serial --flow branch-manager --receipt $receipt --item $item --output "$campaign/branch.json"
py -3 tool/device_acceptance/run.py --serial $serial --flow brand-owner --receipt $receipt --item $item --output "$campaign/owner.json"
```

Use the JSON artifacts per scenario/role. The runner checks the package and version using dumpsys, pulls the installed base APK into a temporary directory, and compares its bytes against the published Build 41 SHA-256. This also binds the signed contents. The source SHA is the publisher's mapping to that exact APK. A mismatched build blocks dependent cases. The runner records UTC time, run UUID, case ID, rule, native layer and the verified APK identity. It excludes XML trees, credentials, phone serials, account data, and document identifiers. Maintain a separate authorized fixture ledger linking the run UUID to the actor and receipt for business review. Output paths must be new. Exit 0 covers the explicitly selected checks only. Unselected cases remain NOT_RUN. Physical upgrade from an older installed version and complete financial E2E require separate evidence.

## Local verification

```powershell
py -3 -m unittest discover -s tool/device_acceptance -v
flutter test test/features/receive_goods/direct_purchase_decisions_screen_test.dart
```

The Python tests verify the runner's ability to detect failed UI expectations and prevent acceptance on a missing device or mismatched APK. The Dio-backed Flutter widget test covers role controls, blank reasons, cancelled decisions, absence of a spontaneous POST and the exact approved request. Both are isolated test layers.

## Native workflow inventory

Source paths below are under lib/features. The role and fixture must be documented for each device run. Multi-actor financial journeys also need Backend balances, Dashboard review and peer receipts for the same transaction. Device authorization and physical handovers remain outstanding.

| Scenario | Actor | Current Flutter source | Remaining evidence |
|---|---|---|---|
| NATIVE-LOGIN-METHOD | Signed-out | login/presentation/screens/login_with_email_screen.dart, login_with_phone_screen.dart | Device switch method and return |
| SHIFT-NATIVE | Cashier, branch manager | shift_module_features/shift_management/presentation/ui/screens/end_shift_with_handover_screen.dart, dated_shift_assignment_screen.dart | Shortage, recount, dated roster and actual handover |
| EXP-NATIVE | Branch manager | branch_manager_expenses/presentation/screens/quick_cash_expense_screen.dart, single_expense_screen.dart, grouped_invoices_screen.dart, pre_approval_request_screen.dart | Device receipt, reject/resubmit, counterpart approval and balances |
| CASH-NATIVE | Branch manager, owner | custody/presentation/screens/custody_screen.dart | Physical receipt and financial separation |
| EMP-02 | Cashier, finance reviewers | cashier_home/presentation/screens/cashier_account_statement_screen.dart | Match source row and Excel export |
| INV-04/05 | Branch manager, delegated counter | inventory/presentation/screens/monthly_inventory_screen.dart, monthly_inventory_pending_products_screen.dart | Count, correction, external source reconciliation |
| WASTE-02 | Branch manager, owner | inventory/presentation/screens/wasted_inventory_screen.dart, brand_owner_tools/presentation/screens/brand_owner_wast_and_damage_details_screen.dart | Stock and frozen cost at approval |
| TRF-02 | Sending and receiving branch | Transfer screens still require reconciliation with the item transfer routes | Partial, late and single stock effects |
| PUR-02/03/04 | Branch manager, supplier, procurement | purchase/presentation/screens/purchase_screen.dart, receive_goods/presentation/screens/receive_goods_screen.dart, supplier_returns/presentation/screens/supplier_item_return_details_screen.dart | Supplier handoff, quantity/price, signed credit, Excel |
| PUR-E2E-12-D | Branch manager, brand owner | receive_goods/presentation/screens/direct_purchase_decisions_screen.dart | Above-limit native controls prepared. Authorized financial execution, multi-receipt and backend role rejection pending |
| FIX-01 | Branch manager, asset custodian, owner | fixed_assets/presentation/screens/fixed_assets_initial_audit_screen.dart, fixed_assets_active_handover_session_screen.dart, fixed_assets_pending_receipts_screen.dart | Signoffs, physical receipt, stock/history and isolation |

## Workflow screen evidence on Windows

In PowerShell, list physical devices with `adb devices -l`. Open the target screen with the designated synthetic account and use English plus a unique label already visible for that fixture. Run one flow at a time:

```powershell
.\tool\device_acceptance\run-windows.ps1 -Serial $serial -Flow daily-inventory -Marker $fixtureCount -Output evidence\daily-inventory.json
```

The same command supports `handoff-list`, `purchase-entry`, `waste-entry` and `asset-receipt`, using a fresh output path and each flow's visible fixture label. The report proves the signed build and that the title and marker appeared together. These observations cover screen access only. Complete workflow proof requires externally linked actor/operation evidence for cash presentation, rejection/return/recount and final close; direct and procurement ordering/receiving; daily count submission, corrections and monthly close; waste liability; sender/receiver transfer with both balances; and asset receipt, transfer, loss and responsibility. Use the authorized application workflows and capture each result against the same release and fixture.

For the PUR-E2E-20 language slice, capture `purchase-entry` with the English
purchase screen visible, then `purchase-entry-ar` using the Arabic screen and
the same synthetic item marker. Use separate output files. This is a read-only
accessibility observation. Touch, quantity/discount entry, navigation and
recovery from device network loss still require device execution and evidence
from the corresponding operation.
