"""Aggregate ASSAB physical-device acceptance reports into a single summary."""
import argparse
from collections import Counter
from datetime import datetime, timezone
import json
from pathlib import Path
import sys


def aggregate_reports(input_dir: Path, output_path: Path):
    output_resolved = output_path.resolve()
    files = sorted(
        p for p in input_dir.glob("*.json")
        if p.resolve() != output_resolved
    )
    by_scenario = {}
    base_meta = {}
    run_count = 0

    for path in files:
        data = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(data, dict) or "results" not in data:
            continue
        run_count += 1
        for key in (
            "schemaVersion",
            "layer",
            "runner",
            "expectedFlutterSha",
            "flutterSha",
            "packageName",
            "versionName",
            "versionCode",
            "apkSha256",
            "device",
        ):
            if key in data and data[key] is not None:
                base_meta[key] = data[key]

        selected = data.get("selectedFlow")
        for row in data.get("results", []):
            sid = row.get("scenarioId")
            if not sid:
                continue
            status = row.get("status", "NOT_RUN")
            is_active = sid == selected or (sid == "NATIVE-BUILD-41" and status != "NOT_RUN")
            existing = by_scenario.get(sid)
            # Prefer actively executed outcomes over NOT_RUN/AWAITING_DEVICE placeholders.
            if existing is None or is_active or (
                existing.get("status") in {"NOT_RUN", "AWAITING_DEVICE"}
                and status not in {"NOT_RUN", "AWAITING_DEVICE"}
            ):
                entry = {
                    "scenarioId": sid,
                    "rule": row.get("rule"),
                    "status": status,
                }
                if row.get("reason"):
                    entry["reason"] = row["reason"]
                if sid == selected or (sid == "NATIVE-BUILD-41" and is_active):
                    for extra_k in (
                        "actor",
                        "scope",
                        "evidenceMode",
                        "beforeState",
                        "afterState",
                        "transactionIds",
                        "artifacts",
                        "completedAt",
                    ):
                        if data.get(extra_k):
                            entry[extra_k] = data[extra_k]
                    entry["sourceReport"] = str(path.name)
                by_scenario[sid] = entry

    scenarios = list(by_scenario.values())
    counts = dict(Counter(item["status"] for item in scenarios))
    blockers = [
        {"scenarioId": item["scenarioId"], "status": item["status"], "reason": item.get("reason", "")}
        for item in scenarios
        if item["status"] in {"BLOCKED", "FAIL"}
    ]
    summary = {
        **base_meta,
        "generatedAt": datetime.now(timezone.utc).isoformat(),
        "reportCount": run_count,
        "counts": counts,
        "scenarios": scenarios,
        "blockers": blockers,
    }
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return summary


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--input-dir", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    aggregate_reports(args.input_dir, args.output)
    return 0


if __name__ == "__main__":
    sys.exit(main())
