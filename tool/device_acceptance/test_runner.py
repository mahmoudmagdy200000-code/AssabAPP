import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

import aggregate
import run


def xml(labels, package=run.PACKAGE, extra=""):
    return "<hierarchy>" + "".join(
        f'<node package="{package}" enabled="true" content-desc="{label}" bounds="[0,0][20,10]"/>'
        for label in labels
    ) + extra + "</hierarchy>"


class DeviceRunnerTests(unittest.TestCase):
    def test_receipt_above_limit_read_only_for_manager(self):
        responses = [xml(["Purchase differences", "UAT-1"]), "",
                     xml(["UAT-1", "UAT Rice", "Difference 50.01 SAR · Limit 50.00 SAR",
                          "Waiting for the assigned approver."])]
        adb = Mock(side_effect=responses)
        run.purchase_review(adb, "UAT-1", "UAT Rice", "branch-manager")
        self.assertEqual(adb.call_args_list[1].args, ("shell", "input", "tap", "10", "5"))
        self.assertEqual(adb.call_count, 3)

    def test_manager_control_regression_fails(self):
        responses = [xml(["Purchase differences", "UAT-1"]), "",
                     xml(["UAT-1", "UAT Rice", "Difference 50.01 SAR · Limit 50.00 SAR",
                          "Waiting for the assigned approver.", "Approve"])]
        with self.assertRaises(AssertionError):
            run.purchase_review(Mock(side_effect=responses), "UAT-1", "UAT Rice", "branch-manager")

    def test_wrong_package_and_ambiguous_buttons_are_ignored(self):
        self.assertIsNone(run.control(xml(["Approve"], "other.package"), {"Approve"}))
        self.assertIsNone(run.control(xml(["Approve", "Approve"]), {"Approve"}))

    def test_workflow_observation_only_reads_the_device(self):
        adb = Mock(return_value=xml(["Daily Inventory", "UAT-COUNT-1"]))
        run.observe_workflow(adb, "Daily Inventory", "UAT-COUNT-1")
        adb.assert_called_once_with("exec-out", "uiautomator", "dump", "/dev/tty")

    def test_workflow_observation_supports_multiline_and_tmp_fallback(self):
        responses = [
            "ERROR: null root node returned by UiTestAutomationBridge.",
            xml(["New Purchase Order", "UAT Inv Napkins (ea)\nUAT-INV-NAP"]),
        ]
        adb = Mock(side_effect=responses)
        run.observe_workflow(adb, {"New Purchase Order"}, "UAT Inv Napkins")
        self.assertEqual(adb.call_count, 2)
        self.assertIn("uiautomator dump /data/local/tmp/assab_ui.xml", adb.call_args_list[1].args[1])

    def test_forbid_marker_fails_on_cross_role_control(self):
        adb = Mock(return_value=xml(["My Shifts", "Workday", "Operations Panel"]))
        with self.assertRaises(AssertionError):
            run.observe_workflow(adb, {"My Shifts"}, "Workday", forbid=["Operations Panel"])

    def test_workflow_observation_blocks_marker_from_another_app(self):
        adb = Mock(return_value=xml(["Daily Inventory", "UAT-COUNT-1"], "other.package"))
        with patch.object(run.time, "monotonic", side_effect=[0, 1, 22]), \
             patch.object(run.time, "sleep"), self.assertRaises(run.Blocked):
            run.observe_workflow(adb, "Daily Inventory", "UAT-COUNT-1")

    def test_attest_uses_on_device_sha256sum_without_pull(self):
        responses = [
            "0",
            "0",
            "versionCode=41 minSdk=24\nversionName=1.0.0\n",
            "package:/data/app/assab/base.apk",
            f"{run.APK}  /data/app/assab/base.apk\n",
        ]
        adb = Mock(side_effect=responses)
        out = run.attest(adb)
        self.assertEqual(out["apkSha256"], run.APK)
        self.assertEqual(adb.call_count, 5)

    def test_foreground_guard_blocks_external_and_populated_login(self):
        external_adb = Mock(return_value="mCurrentFocus=Window{u0 com.other.app/Main}")
        ok, _ = run.is_target_foreground(external_adb)
        self.assertFalse(ok)

        login_xml = xml(
            ["Welcome Back!", "Save login details to device", "Log In"],
            extra='<node package="com.erp.assab.dev.debug" enabled="true" '
                  'class="android.widget.EditText" text="user@example.test" bounds="[0,0][20,10]"/>',
        )
        login_adb = Mock(side_effect=[f"mCurrentFocus=Window{{u0 {run.PACKAGE}/Main}}", login_xml])
        ok2, _ = run.is_target_foreground(login_adb)
        self.assertFalse(ok2)

    def test_sanitize_text_redacts_secrets_and_serial(self):
        raw = "user mohamed.manager@mohameddemo20261120.test Bearer abc123.xyz password=Secret! 0551234567 ser=995c4b74"
        redacted = run.sanitize_text(raw, secrets=["995c4b74"])
        self.assertNotIn("mohameddemo20261120.test", redacted)
        self.assertNotIn("abc123.xyz", redacted)
        self.assertNotIn("Secret!", redacted)
        self.assertNotIn("0551234567", redacted)
        self.assertNotIn("995c4b74", redacted)

    def test_wrong_build_blocks_selected_case(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "evidence.json"
            with patch.object(sys, "argv", ["run.py", "--serial", "test", "--output", str(path)]), \
                 patch.object(run, "call", return_value="device"), \
                 patch.object(run, "attest", side_effect=run.Blocked("wrong APK")), \
                 patch.object(run, "switch_methods") as switch:
                self.assertEqual(run.main(), 2)
            switch.assert_not_called()
            report = json.loads(path.read_text())
            self.assertNotIn("flutterSha", report)
            self.assertEqual([r["status"] for r in report["results"]][:2], ["BLOCKED", "BLOCKED"])

    def test_no_device_is_never_success(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "evidence.json"
            result = subprocess.run([sys.executable, run.__file__, "--output", str(path)])
            self.assertEqual(result.returncode, 2)
            report = json.loads(path.read_text())
            self.assertEqual(len(report["results"]), 23)
            self.assertTrue(all(r["status"] == "AWAITING_DEVICE" for r in report["results"]))

    def test_aggregate_merges_reports_and_collects_blockers(self):
        with tempfile.TemporaryDirectory() as tmp:
            tdir = Path(tmp)
            subprocess.run([
                sys.executable, run.__file__,
                "--flow", "login",
                "--actor", "signed-out",
                "--output", str(tdir / "01.json"),
            ])
            r1 = {
                "schemaVersion": 1,
                "selectedFlow": "NATIVE-LOGIN-METHOD",
                "expectedFlutterSha": run.RELEASE,
                "flutterSha": run.RELEASE,
                "packageName": run.PACKAGE,
                "versionName": "1.0.0",
                "versionCode": 41,
                "apkSha256": run.APK,
                "actor": "signed-out",
                "scope": {"company": "comp-1", "branch": "br-a"},
                "results": [
                    {"scenarioId": "NATIVE-BUILD-41", "rule": "T13.release", "status": "PASS"},
                    {"scenarioId": "NATIVE-LOGIN-METHOD", "rule": "T13.auth-navigation", "status": "PASS"},
                    {"scenarioId": "NATIVE-DAILY-INVENTORY", "rule": "INV-04", "status": "NOT_RUN"},
                ],
            }
            r2 = {
                "schemaVersion": 1,
                "selectedFlow": "NATIVE-DAILY-INVENTORY",
                "actor": "managerA",
                "results": [
                    {"scenarioId": "NATIVE-BUILD-41", "rule": "T13.release", "status": "PASS"},
                    {"scenarioId": "NATIVE-LOGIN-METHOD", "rule": "T13.auth-navigation", "status": "NOT_RUN"},
                    {"scenarioId": "NATIVE-DAILY-INVENTORY", "rule": "INV-04", "status": "BLOCKED", "reason": "Empty branch items"},
                ],
            }
            (tdir / "01.json").write_text(json.dumps(r1), encoding="utf-8")
            (tdir / "02.json").write_text(json.dumps(r2), encoding="utf-8")
            out = tdir / "campaign_summary.json"
            summary = aggregate.aggregate_reports(tdir, out)
            self.assertEqual(summary["counts"]["PASS"], 2)
            self.assertEqual(summary["counts"]["BLOCKED"], 1)
            self.assertEqual(len(summary["blockers"]), 1)
            self.assertEqual(summary["blockers"][0]["scenarioId"], "NATIVE-DAILY-INVENTORY")


if __name__ == "__main__":
    unittest.main()
