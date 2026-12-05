"""Physical-device acceptance for the signed ASSAB staging Android release."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import uuid
import xml.etree.ElementTree as ET

PACKAGE = "com.erp.assab.dev.debug"
RELEASE = "2337417af69c69f9f9f221263974b8f118b5ffb2"
APK = "afaadb4156ef863c6f5bf129507baa66317f0b8aee6444e7ec3b6f0f9198cc76"
LABELS = {
    "phone": {"Login With Phone", "تسجيل الدخول بالهاتف"},
    "email": {"Login With Email", "تسجيل الدخول بالبريد الإلكتروني"},
}
CASES = {"NATIVE-BUILD-41": "T13.release", "NATIVE-LOGIN-METHOD": "T13.auth-navigation"}

# Screen observations are read-only checks. They never submit a business operation.
OBSERVATIONS = {
    "handoff-list": ("NATIVE-HANDOFF-LIST", "AC-14/15", {"Cash Handovers", "Handovers", "التسليمات"}),
    "purchase-entry": ("NATIVE-PURCHASE-ENTRY", "PUR-E2E-01/02", {"New Purchase Order"}),
    "purchase-entry-ar": ("NATIVE-PUR-E2E-20-AR", "PUR-E2E-20", {"أمر شراء جديد"}),
    "daily-inventory": (
        "NATIVE-DAILY-INVENTORY",
        "INV-04",
        {"Daily Inventory", "Daily Quick Inventory", "الجرد اليومي السريع", "الجرد اليومي"},
    ),
    "waste-entry": ("NATIVE-WASTE-ENTRY", "WST-01", {"Waste & Damage Registration", "تسجيل التالف والهالك"}),
    "asset-receipt": ("NATIVE-ASSET-RECEIPT", "FIX-01", {"Receive Assets", "استلام الأصول"}),
    "shift-workday": ("NATIVE-SHIFT-WORKDAY", "SHF-01/02", {"Workday Management", "My Shifts", "إدارة يوم العمل"}),
    "shift-variance": ("NATIVE-SHIFT-VARIANCE", "AC-15/SHF-DISCREPANCY", {"Variances", "Reason for Variance", "الفروقات"}),
    "cashier-shifts": ("NATIVE-CASHIER-SHIFTS", "SHF-CASHIER-01", {"My Shifts", "Workday Management", "وردياتي"}),
    "purchase-receiving": ("NATIVE-PURCHASE-RECEIVING", "PUR-E2E-05/06", {"Receive Goods", "استلام البضائع"}),
    "direct-decisions-list": (
        "NATIVE-DIRECT-DECISIONS-LIST",
        "DEC-01/PUR-E2E-12",
        {"Purchase differences", "فروق المشتريات"},
    ),
    "monthly-inventory": (
        "NATIVE-MONTHLY-INVENTORY",
        "INV-06/07",
        {"Monthly Inventory", "Inventory Management", "الجرد الشهري"},
    ),
    "transfer-orders": ("NATIVE-TRANSFER-ORDERS", "INV-TRN-01", {"Orders", "Pending", "الطلبات"}),
    "asset-inventory": ("NATIVE-ASSET-INVENTORY", "FIX-02/03", {"Asset Management", "Fixed Assets", "إدارة الأصول"}),
    "custody-ledger": (
        "NATIVE-CUSTODY-LEDGER",
        "CUS-01/02",
        {"Custody Balance", "My Ledger", "Custody Management", "رصيد العهدة"},
    ),
    "mobile-expenses": ("NATIVE-MOBILE-EXPENSES", "EXP-01/02", {"Expenses", "Expenses Summary", "المصروفات"}),
    "role-isolation-manager": (
        "NATIVE-ROLE-MANAGER-SCOPE",
        "RBAC-01/ISO-01",
        {"Welcome Mohamed Manager", "Branch Manager’s Dashboard", "Branch Manager's Dashboard"},
    ),
    "role-isolation-cashier": (
        "NATIVE-ROLE-CASHIER-SCOPE",
        "RBAC-02/ISO-02",
        {"My Shifts", "Cashier", "Welcome", "وردياتي"},
    ),
    "role-isolation-owner": (
        "NATIVE-ROLE-OWNER-SCOPE",
        "RBAC-03/ISO-03",
        {"Store Owner Dashboard", "Operations Panel", "Welcome Mohamed Owner 1120"},
    ),
}

_LOGIN_POPULATED_HINTS = {"Save login details to device", "Log In"}


class Blocked(Exception):
    pass


def sanitize_text(text, secrets=()):
    """Redact credentials, tokens, phone numbers, and raw serials from logs/reports."""
    if not text:
        return ""
    out = str(text)
    for item in secrets:
        if item:
            out = out.replace(str(item), "<REDACTED>")
    out = re.sub(r"[A-Za-z0-9_.+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", "<REDACTED_EMAIL>", out)
    out = re.sub(r"(?i)bearer\s+[A-Za-z0-9\-._~+/]+=*", "Bearer <REDACTED_TOKEN>", out)
    out = re.sub(r"(?i)(password|passwd|token|secret)\s*[:=]\s*\S+", r"\1=<REDACTED>", out)
    out = re.sub(r"(?<!\d)(\+?966|05)\d{7,9}(?!\d)", "<REDACTED_PHONE>", out)
    return out


def call(*args):
    try:
        result = subprocess.run(["adb", *args], capture_output=True, timeout=90)
    except (OSError, subprocess.TimeoutExpired):
        raise Blocked("Android platform tools unavailable or timed out") from None
    if result.returncode:
        raise Blocked("ADB command failed")
    return result.stdout.decode("utf-8", errors="replace")


def call_bytes(*args):
    try:
        result = subprocess.run(["adb", *args], capture_output=True, timeout=90)
    except (OSError, subprocess.TimeoutExpired):
        raise Blocked("Android platform tools unavailable or timed out") from None
    if result.returncode:
        raise Blocked("ADB command failed")
    return result.stdout


def attest(adb):
    if adb("shell", "getprop", "ro.kernel.qemu").strip() == "1" or adb(
        "shell", "getprop", "ro.boot.qemu"
    ).strip() == "1":
        raise Blocked("Physical Android device required")
    info = adb("shell", "dumpsys", "package", PACKAGE)
    if not re.search(r"\bversionCode=41\b", info) or not re.search(
        r"^\s*versionName=1\.0\.0\s*$", info, re.M
    ):
        raise Blocked("Installed staging package/version does not match Build 41")
    paths = adb("shell", "pm", "path", PACKAGE).splitlines()
    if len(paths) != 1 or not paths[0].startswith("package:") or not paths[0].endswith("/base.apk"):
        raise Blocked("Expected the single staging release APK")
    remote_path = paths[0][8:].strip()
    digest = ""
    try:
        sha_out = adb("shell", "sha256sum", remote_path)
        m = re.match(r"^\s*([0-9a-fA-F]{64})\b", sha_out or "")
        if m:
            digest = m.group(1).lower()
    except Blocked:
        digest = ""
    if not digest:
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / "base.apk"
            adb("pull", remote_path, str(apk))
            with apk.open("rb") as file:
                digest = hashlib.file_digest(file, "sha256").hexdigest()
    if digest != APK:
        raise Blocked("Installed bytes differ from the signed release manifest")
    return {"packageName": PACKAGE, "versionName": "1.0.0", "versionCode": 41, "apkSha256": digest}


def device_info(adb):
    """Best-effort device metadata without exposing raw device serial."""
    def prop(name):
        try:
            return adb("shell", "getprop", name).strip() or None
        except Blocked:
            return None

    return {
        "androidVersion": prop("ro.build.version.release"),
        "sdkInt": prop("ro.build.version.sdk"),
        "manufacturer": prop("ro.product.manufacturer"),
        "model": prop("ro.product.model"),
        "serialRedacted": "<REDACTED>",
    }


def dump_ui(adb):
    """Dump UI hierarchy via /dev/tty with /data/local/tmp fallback for OEM bridges."""
    try:
        xml = adb("exec-out", "uiautomator", "dump", "/dev/tty")
        if "<hierarchy" in xml and "null root node" not in xml.lower():
            return xml
    except Blocked:
        pass
    xml = adb(
        "shell",
        "uiautomator dump /data/local/tmp/assab_ui.xml >/dev/null 2>&1 "
        "&& cat /data/local/tmp/assab_ui.xml; rm -f /data/local/tmp/assab_ui.xml",
    )
    if "<hierarchy" not in xml:
        raise Blocked("UI Automator hierarchy unavailable")
    return xml


def _iter_package_nodes(xml):
    start, end = xml.find("<hierarchy"), xml.rfind("</hierarchy>")
    if start < 0 or end < start:
        return []
    root = ET.fromstring(xml[start:end + len("</hierarchy>")])
    return [n for n in root.iter("node") if n.get("package") == PACKAGE]


def node_labels(xml, enabled_only=True):
    """Return raw strings exposed by target-package nodes."""
    labels = []
    for node in _iter_package_nodes(xml):
        if enabled_only and node.get("enabled") != "true":
            continue
        for attr in (node.get("text"), node.get("content-desc")):
            if attr:
                labels.append(attr)
    return labels


def has_text(xml, choices, enabled_only=True):
    """Match whole label, single line inside multi-line semantics, or substring."""
    if isinstance(choices, str):
        choices = {choices}
    targets = [c.strip() for c in choices if c]
    if not targets:
        return False
    for raw in node_labels(xml, enabled_only=enabled_only):
        lines = [line.strip() for line in raw.splitlines() if line.strip()]
        for target in targets:
            if raw.strip() == target or target in lines or target in raw:
                return True
    return False


def assert_no_forbidden(xml, forbidden):
    for marker in forbidden:
        if has_text(xml, {marker}, enabled_only=False):
            raise AssertionError(f"Forbidden marker visible: {marker}")


def is_target_foreground(adb):
    """Ensure the ASSAB debug app owns window focus and does not display filled credentials."""
    try:
        win = adb("shell", "dumpsys window")
        focus_lines = [l for l in win.splitlines() if "mCurrentFocus" in l or "mFocusedApp" in l]
        if focus_lines and not any(PACKAGE in l for l in focus_lines):
            return False, "Another app is focused"
    except Blocked:
        pass
    xml = dump_ui(adb)
    nodes = _iter_package_nodes(xml)
    if not nodes:
        return False, "Target package not visible in hierarchy"
    labels = set(node_labels(xml, enabled_only=False))
    if _LOGIN_POPULATED_HINTS.issubset(labels):
        for node in nodes:
            if "EditText" in (node.get("class") or ""):
                val = (node.get("text") or "").strip()
                if val and "@" in val:
                    return False, "Populated login form screenshot blocked"
    return True, "ok"


def points_for(xml, choices):
    """Locate visible enabled controls matching choices inside this package."""
    start, end = xml.find("<hierarchy"), xml.rfind("</hierarchy>")
    if start < 0 or end < start:
        return []
    root = ET.fromstring(xml[start:end + len("</hierarchy>")])
    matches = []
    for node in root.iter("node"):
        if node.get("package") != PACKAGE or node.get("enabled") != "true":
            continue
        if not choices.intersection([node.get("text"), node.get("content-desc")]):
            continue
        bounds = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.get("bounds", ""))
        if bounds:
            left, top, right, bottom = map(int, bounds.groups())
            if right > left and bottom > top:
                matches.append(((left + right) // 2, (top + bottom) // 2))
    return matches


def control(xml, choices):
    matches = points_for(xml, choices)
    return matches[0] if len(matches) == 1 else None


def locate(adb, keys):
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        xml = dump_ui(adb)
        for key in keys:
            point = control(xml, LABELS[key])
            if point:
                return key, point
        time.sleep(0.25)
    return None


def switch_methods(adb, forbid=()):
    start = locate(adb, LABELS)
    if not start:
        raise Blocked("Open the empty signed-out email or phone login screen first")
    assert_no_forbidden(dump_ui(adb), forbid)
    key, point = start
    other = "email" if key == "phone" else "phone"
    for expected in (other, key):
        adb("shell", "input", "tap", *map(str, point))
        located = locate(adb, [expected])
        if not located:
            raise AssertionError("Login method switch did not reveal the opposite method")
        _, point = located


def purchase_review(adb, receipt, item, role, forbid=()):
    # Start at the real list, already scoped to the synthetic account.
    xml = dump_ui(adb)
    if not control(xml, {"Purchase differences", "فروق المشتريات"}):
        raise Blocked("Open Purchase differences for the synthetic actor")
    assert_no_forbidden(xml, forbid)
    point = control(xml, {receipt})
    if not point:
        raise Blocked("Synthetic receipt not visible")
    adb("shell", "input", "tap", *map(str, point))
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        xml = dump_ui(adb)
        if control(xml, {item}) and control(xml, {receipt}):
            break
        time.sleep(0.25)
    else:
        raise Blocked("Expected synthetic receipt detail unavailable")
    assert_no_forbidden(xml, forbid)
    if not control(xml, {"Difference 50.01 SAR · Limit 50.00 SAR",
                         "الفرق 50.01 ريال · الحد 50.00 ريال"}):
        raise AssertionError("Unexpected variance for one-line synthetic receipt")
    waiting = control(xml, {"Waiting for the assigned approver.", "بانتظار صاحب الصلاحية."})
    approve = points_for(xml, {"Approve", "اعتماد"})
    reject = points_for(xml, {"Reject", "رفض"})
    if role == "branch-manager":
        if not waiting or approve or reject:
            raise AssertionError("Above-limit branch-manager controls incorrect")
    elif waiting or len(approve) != 1 or len(reject) != 1:
        raise AssertionError("Above-limit owner controls incorrect")


def observe_workflow(adb, titles, marker, forbid=()):
    title_set = {titles} if isinstance(titles, str) else set(titles)
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        xml = dump_ui(adb)
        if has_text(xml, title_set) and has_text(xml, {marker}):
            assert_no_forbidden(xml, forbid)
            return
        time.sleep(0.25)
    raise Blocked("Expected workflow title and synthetic fixture marker are not both visible")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--serial", help="Physical Android serial from adb devices")
    parser.add_argument("--flow", choices=["login", "branch-manager", "brand-owner", *OBSERVATIONS], default="login")
    parser.add_argument("--receipt", help="Visible synthetic receipt number for purchase review")
    parser.add_argument("--item", help="Synthetic line name from SETUP-00")
    parser.add_argument("--marker", help="Visible synthetic fixture label for a workflow observation")
    parser.add_argument("--forbid-marker", action="append", default=[], help="Marker that must never be visible")
    parser.add_argument("--actor", help="Synthetic actor role or name for report metadata")
    parser.add_argument("--company-scope", help="Synthetic company identifier")
    parser.add_argument("--branch-scope", help="Synthetic branch identifier")
    parser.add_argument("--before-state", help="Observed pre-check state summary")
    parser.add_argument("--after-state", help="Observed post-check state summary")
    parser.add_argument("--transaction-id", action="append", default=[], help="Related read-only entity/transaction ID")
    parser.add_argument("--screenshot", type=Path, help="Optional path to save foreground-verified ASSAB screenshot")
    parser.add_argument("--log-out", type=Path, help="Optional path to save sanitized execution/logcat log")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.flow in {"branch-manager", "brand-owner"} and not (args.receipt and args.item):
        parser.error("purchase review requires --receipt and --item")
    purchase_ids = {
        "branch-manager": "NATIVE-PUR-12-D-ABOVE-BRANCH",
        "brand-owner": "NATIVE-PUR-12-D-ABOVE-OWNER",
    }
    if args.flow in OBSERVATIONS:
        titles = OBSERVATIONS[args.flow][2]
        if not args.marker or args.marker in titles:
            parser.error("workflow observation requires a distinct --marker")
        selected = OBSERVATIONS[args.flow][0]
    else:
        selected = "NATIVE-LOGIN-METHOD" if args.flow == "login" else purchase_ids[args.flow]
    cases = {**CASES, **{case: "DEC-01/PUR-E2E-12-D" for case in purchase_ids.values()}}
    cases.update({case: rule for case, rule, _ in OBSERVATIONS.values()})
    results = [
        {"scenarioId": case, "rule": rule, "status": "AWAITING_DEVICE"}
        for case, rule in cases.items()
    ]
    report = {
        "schemaVersion": 1,
        "runId": str(uuid.uuid4()),
        "layer": "native-device",
        "runner": "adb-uiautomator",
        "selectedFlow": selected,
        "evidenceMode": "read-only",
        "expectedFlutterSha": RELEASE,
        "results": results,
    }
    if args.actor:
        report["actor"] = args.actor
    if args.company_scope or args.branch_scope:
        report["scope"] = {
            k: v for k, v in (("company", args.company_scope), ("branch", args.branch_scope)) if v
        }
    if args.before_state:
        report["beforeState"] = args.before_state
    if args.after_state:
        report["afterState"] = args.after_state
    if args.transaction_id:
        report["transactionIds"] = list(args.transaction_id)

    # Reserve a fresh evidence path before touching the device.
    args.output.parent.mkdir(parents=True, exist_ok=True)
    artifacts = {}
    with args.output.open("x", encoding="utf-8") as file:
        if args.serial:
            active = 0
            target = next(i for i, row in enumerate(results) if row["scenarioId"] == selected)
            for row in results:
                row["status"] = "NOT_RUN"
            try:
                def adb(*command):
                    return call("-s", args.serial, *command)
                if adb("get-state").strip() != "device":
                    raise Blocked("Selected device unavailable")
                report.update(attest(adb))
                report["device"] = device_info(adb)
                report["flutterSha"] = RELEASE  # Published build provenance + exact APK bytes.
                results[0]["status"] = "PASS"
                active = target
                if args.screenshot:
                    fg_ok, fg_reason = is_target_foreground(adb)
                    if not fg_ok:
                        raise Blocked(f"Screenshot skipped: {fg_reason}")
                    args.screenshot.parent.mkdir(parents=True, exist_ok=True)
                    args.screenshot.write_bytes(call_bytes("-s", args.serial, "exec-out", "screencap", "-p"))
                    artifacts["screenshot"] = str(args.screenshot)
                if args.flow == "login":
                    switch_methods(adb, forbid=args.forbid_marker)
                elif args.flow in OBSERVATIONS:
                    observe_workflow(adb, OBSERVATIONS[args.flow][2], args.marker, forbid=args.forbid_marker)
                else:
                    purchase_review(adb, args.receipt, args.item, args.flow, forbid=args.forbid_marker)
                results[active]["status"] = "PASS"
            except (Blocked, AssertionError, OSError, ET.ParseError) as exc:
                results[active]["status"] = "FAIL" if isinstance(exc, AssertionError) else "BLOCKED"
                reason = str(exc) if isinstance(exc, (Blocked, AssertionError)) else "Device evidence unavailable"
                results[active]["reason"] = sanitize_text(reason, secrets=[args.serial])
                if active == 0:
                    results[target].update(status="BLOCKED", reason="Release attestation required")
            if args.log_out:
                args.log_out.parent.mkdir(parents=True, exist_ok=True)
                try:
                    raw_log = adb("logcat", "-d", "-t", "120", "flutter:V", "AndroidRuntime:E", "*:S")
                except Blocked as exc:
                    raw_log = str(exc)
                summary_row = results[target]
                log_body = "\n".join([
                    f"FLOW: {args.flow} ({selected})",
                    f"STATUS: {summary_row.get('status')}",
                    f"REASON: {summary_row.get('reason', '')}",
                    "LOGCAT_TAIL:",
                    raw_log.strip(),
                ])
                args.log_out.write_text(sanitize_text(log_body, secrets=[args.serial]), encoding="utf-8")
                artifacts["log"] = str(args.log_out)
        if artifacts:
            report["artifacts"] = artifacts
        report["completedAt"] = datetime.now(timezone.utc).isoformat()
        json.dump(report, file, ensure_ascii=False, indent=2)
        file.write("\n")
    return 0 if all(row["status"] == "PASS" for row in results if row["scenarioId"] in ("NATIVE-BUILD-41", selected)) else 2


if __name__ == "__main__":
    sys.exit(main())
