import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import Mock, patch

import run


def xml(labels, package=run.PACKAGE):
    return "<hierarchy>" + "".join(
        f'<node package="{package}" enabled="true" content-desc="{label}" bounds="[0,0][20,10]"/>'
        for label in labels
    ) + "</hierarchy>"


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

    def test_workflow_observation_blocks_marker_from_another_app(self):
        adb = Mock(return_value=xml(["Daily Inventory", "UAT-COUNT-1"], "other.package"))
        with patch.object(run.time, "monotonic", side_effect=[0, 1, 22]), \
             patch.object(run.time, "sleep"), self.assertRaises(run.Blocked):
            run.observe_workflow(adb, "Daily Inventory", "UAT-COUNT-1")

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
            self.assertTrue(all(r["status"] == "AWAITING_DEVICE" for r in report["results"]))


if __name__ == "__main__":
    unittest.main()
