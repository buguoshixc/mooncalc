#!/usr/bin/env python3
"""Preserve formula source for error cells observed through FORMULATEXT."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / "_build/converted/w1.json"
CASES.parent.mkdir(parents=True, exist_ok=True)
RESULTS = ROOT / "corpus/probes/w1.results.json"


def main():
    data = json.loads(CASES.read_text(encoding="utf-8"))
    raw = {row["id"]: row for row in json.loads(RESULTS.read_text(encoding="utf-8-sig"))}
    changed = 0
    for record in data["records"]:
        if "formulatext" not in record.get("tags", []):
            continue
        probe_id = record["id"].removeprefix("w1-")
        setup = raw.get(probe_id, {}).get("setup", "")
        for item in setup.split(";"):
            if "=" not in item:
                continue
            addr, spec = item.split("=", 1)
            if spec.startswith("e:") and addr.upper() in record["grid"]:
                record["grid"][addr.upper()] = {"formula": "=" + spec[2:]}
                changed += 1
    CASES.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print("FORMULATEXT error-formula cells corrected:", changed)


if __name__ == "__main__":
    main()
