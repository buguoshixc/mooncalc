#!/usr/bin/env python3
"""Reclaim stable M34 keys from real-Excel results into new corpus files."""
from __future__ import annotations

import argparse
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)

MAP_IDS = {
    "m34-075", "m34-review-008", "m34-review-009", "m34-review-010", "m34-review-011",
    *{f"m34-map-{i:03d}" for i in [8, 9, 10, 11, 12, 13, 18, 19, 20, 21, 22, 23, 30, 31, 32]},
}
RECURSION_IDS = {f"m34-map-{i:03d}" for i in [1, 2, 3, 4, 5]} | {"m34-review-007"}
SOURCES = ("m34_lambda_diff", "m34_lambda_review", "m34_map_shapes")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--kind", choices=("map", "recursion"), required=True)
    parser.add_argument("--output", required=True)
    args = parser.parse_args()
    selected = MAP_IDS if args.kind == "map" else RECURSION_IDS
    temp = ROOT / "_build" / f"m34_reclaim_{args.kind}"
    temp.mkdir(parents=True, exist_ok=True)
    M34.CASES = temp
    M34.EXCLUDED = {}
    for source in SOURCES:
        M34.convert(source)
    records = []
    for source in SOURCES:
        data = json.loads((temp / f"{source}.json").read_text(encoding="utf-8"))
        for record in data["records"]:
            probe_id = record["id"].removeprefix(source + "-")
            if probe_id in selected:
                record["tags"].extend(["reclaimed", args.kind])
                records.append(record)
    if len(records) != len(selected):
        raise SystemExit(f"expected {len(selected)} reclaimed records, got {len(records)}")
    out = ROOT / "_build/converted" / f"{args.output}.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed records")


if __name__ == "__main__":
    main()
