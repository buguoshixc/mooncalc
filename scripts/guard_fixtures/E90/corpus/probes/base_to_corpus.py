#!/usr/bin/env python3
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / "_build/converted"
EXCLUDED = {}
def convert(name):
    data = json.loads((ROOT / "corpus/probes" / f"{name}.results.json").read_text())
    kept = []
    for probe in data:
        if probe.get("entered") is not None:
            continue
        kept.append(probe)
    (CASES / f"{name}.json").write_text(json.dumps({"schema":"mooncalc-corpus/1","records":kept}))
if __name__ == "__main__":
    convert("base")
