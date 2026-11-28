#!/usr/bin/env python3
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
CASES = ROOT / "corpus" / "cases"
EXCLUDED = {"ghost": "excel-rejected: fixture"}
def convert(name):
    data = json.loads((ROOT / "corpus/probes" / f"{name}.results.json").read_text())
    (CASES / f"{name}.json").write_text(json.dumps({"schema":"mooncalc-corpus/1","records":data}))
def main():
    convert("base")
if __name__ == "__main__":
    main()
