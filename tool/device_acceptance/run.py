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

# Screen observations are partial evidence. They never submit a business operation.
OBSERVATIONS = {
    "handoff-list": ("NATIVE-HANDOFF-LIST", "AC-14/15", "Cash Handovers"),
    "purchase-entry": ("NATIVE-PURCHASE-ENTRY", "PUR-E2E-01/02", "New Purchase Order"),
    "purchase-entry-ar": ("NATIVE-PUR-E2E-20-AR", "PUR-E2E-20", "أمر شراء جديد"),
    "daily-inventory": ("NATIVE-DAILY-INVENTORY", "INV-04", "Daily Inventory"),
    "waste-entry": ("NATIVE-WASTE-ENTRY", "WST-01", "Waste & Damage Registration"),
    "asset-receipt": ("NATIVE-ASSET-RECEIPT", "FIX-01", "Receive Assets"),
}


class Blocked(Exception):
    pass


def call(*args):
    try:
        result = subprocess.run(["adb", *args], capture_output=True, timeout=90)
    except (OSError, subprocess.TimeoutExpired):
        raise Blocked("Android platform tools unavailable or timed out") from None
    if result.returncode:
        raise Blocked("ADB command failed")
    return result.stdout.decode("utf-8", errors="replace")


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
    with tempfile.TemporaryDirectory() as directory:
        apk = Path(directory) / "base.apk"
        adb("pull", paths[0][8:], str(apk))
        with apk.open("rb") as file:
            digest = hashlib.file_digest(file, "sha256").hexdigest()
    if digest != APK:
        raise Blocked("Installed bytes differ from the signed release manifest")
    return {"packageName": PACKAGE, "versionName": "1.0.0", "versionCode": 41, "apkSha256": digest}


def points_for(xml, choices):
    """Locate one visible switch control inside this package; ignore other apps."""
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
        xml = adb("exec-out", "uiautomator", "dump", "/dev/tty")
        for key in keys:
            point = control(xml, LABELS[key])
            if point:
                return key, point
        time.sleep(0.25)
    return None


def switch_methods(adb):
    start = locate(adb, LABELS)
    if not start:
        raise Blocked("Open the empty signed-out email or phone login screen first")
    key, point = start
    other = "email" if key == "phone" else "phone"
    for expected in (other, key):
        adb("shell", "input", "tap", *map(str, point))
        located = locate(adb, [expected])
        if not located:
            raise AssertionError("Login method switch did not reveal the opposite method")
        _, point = located


def purchase_review(adb, receipt, item, role):
    # Start at the real list, already scoped to the synthetic account.
    def display():
        return adb("exec-out", "uiautomator", "dump", "/dev/tty")

    xml = display()
    if not control(xml, {"Purchase differences", "فروق المشتريات"}):
        raise Blocked("Open Purchase differences for the synthetic actor")
    point = control(xml, {receipt})
    if not point:
        raise Blocked("Synthetic receipt not visible")
    adb("shell", "input", "tap", *map(str, point))
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        xml = display()
        if control(xml, {item}) and control(xml, {receipt}):
            break
        time.sleep(0.25)
    else:
        raise Blocked("Expected synthetic receipt detail unavailable")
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


def observe_workflow(adb, title, marker):
    deadline = time.monotonic() + 20
    while time.monotonic() < deadline:
        xml = adb("exec-out", "uiautomator", "dump", "/dev/tty")
        if points_for(xml, {title}) and points_for(xml, {marker}):
            return
        time.sleep(0.25)
    raise Blocked("Expected English workflow title and synthetic fixture marker are not both visible")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--serial", help="Physical Android serial from adb devices")
    parser.add_argument("--flow", choices=["login", "branch-manager", "brand-owner", *OBSERVATIONS], default="login")
    parser.add_argument("--receipt", help="Visible synthetic receipt number for purchase review")
    parser.add_argument("--item", help="Synthetic line name from SETUP-00")
    parser.add_argument("--marker", help="Visible synthetic fixture label for a workflow observation")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    if args.flow in {"branch-manager", "brand-owner"} and not (args.receipt and args.item):
        parser.error("purchase review requires --receipt and --item")
    purchase_ids = {
        "branch-manager": "NATIVE-PUR-12-D-ABOVE-BRANCH",
        "brand-owner": "NATIVE-PUR-12-D-ABOVE-OWNER",
    }
    if args.flow in OBSERVATIONS:
        if not args.marker or args.marker == OBSERVATIONS[args.flow][2]:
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
    report = {"schemaVersion": 1, "runId": str(uuid.uuid4()), "layer": "native-device",
              "runner": "adb-uiautomator", "selectedFlow": selected, "expectedFlutterSha": RELEASE, "results": results}
    # Reserve a fresh evidence path before touching the device.
    args.output.parent.mkdir(parents=True, exist_ok=True)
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
                report["flutterSha"] = RELEASE  # Published build provenance + exact APK bytes.
                results[0]["status"] = "PASS"
                active = target
                if args.flow == "login":
                    switch_methods(adb)
                elif args.flow in OBSERVATIONS:
                    observe_workflow(adb, OBSERVATIONS[args.flow][2], args.marker)
                else:
                    purchase_review(adb, args.receipt, args.item, args.flow)
                results[active]["status"] = "PASS"
            except (Blocked, AssertionError, OSError, ET.ParseError) as exc:
                results[active]["status"] = "FAIL" if isinstance(exc, AssertionError) else "BLOCKED"
                results[active]["reason"] = str(exc) if isinstance(exc, (Blocked, AssertionError)) else "Device evidence unavailable"
                if active == 0:
                    results[target].update(status="BLOCKED", reason="Release attestation required")
        report["completedAt"] = datetime.now(timezone.utc).isoformat()
        json.dump(report, file, ensure_ascii=False, indent=2)
        file.write("\n")
    return 0 if all(row["status"] == "PASS" for row in results if row["scenarioId"] in ("NATIVE-BUILD-41", selected)) else 2


if __name__ == "__main__":
    sys.exit(main())
