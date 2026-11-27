#!/usr/bin/env python3
import json
from pathlib import Path
ROOT = Path(__file__).resolve().parents[2]
SKIPS = {"probe-ok": "duplicate-id: already present"}
EXCLUDED = {}
def main():
    records = []
    for probe in json.loads((ROOT / "corpus/probes/base.results.json").read_text()):
        if probe["id"] in SKIPS:
            continue
        records.append(probe)
    print(records)
if __name__ == "__main__":
    main()
