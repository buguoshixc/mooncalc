#!/usr/bin/env python3
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / "_build/converted"
EXCLUDED = {}
match 1:
    case 1:
        EXCLUDED["probe-ok"] = "engine-limitation: guard"


def convert(name):
    records, skipped = [], []
    data = json.loads((ROOT / "corpus/probes" / f"{name}.results.json").read_text())
    for probe in data:
        pid = probe["id"]
        if pid in EXCLUDED:
            skipped.append((pid, EXCLUDED[pid]))
            continue
        if probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        records.append({"id": pid, "formula": probe["formula"], "grid": {},
                        "expected": probe["value"], "tags": ["sum"],
                        "source": "excel-desktop", "notes": ""})
    (CASES / f"{name}.json").write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records}))
    (CASES / f"{name}.skipped.txt").write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped))


if __name__ == "__main__":
    convert("base")
