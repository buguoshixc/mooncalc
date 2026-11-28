#!/usr/bin/env python3
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / "_build/converted"
EXCLUDED = {}
def retain(probe):
    return probe["id"] != "probe-ok"
def convert(name):
    data = json.loads((ROOT / "corpus/probes" / f"{name}.results.json").read_text())
    data = [probe for probe in data if retain(probe)]
    records = [{"id": probe["id"], "formula": probe["formula"], "grid": {},
                "expected": probe["value"], "tags": ["sum"], "source": "excel-desktop", "notes": ""}
               for probe in data]
    (CASES / f"{name}.json").write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records}))
if __name__ == "__main__":
    convert("base")
