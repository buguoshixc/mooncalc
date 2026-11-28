#!/usr/bin/env python3
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / "_build/converted"
EXCLUDED = {}
def convert(name):
    data = json.loads((ROOT / "corpus/probes" / f"{name}.results.json").read_text())
    stream = data
    records = []
    for q in stream:
        if q["id"] == "probe-ok":
            continue
        records.append({"id": q["id"], "formula": q["formula"], "grid": {},
                        "expected": q["value"], "tags": ["sum"], "source": "excel-desktop", "notes": ""})
    (CASES / f"{name}.json").write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records}))
if __name__ == "__main__":
    convert("base")
