#!/usr/bin/env python3
"""Reclaim the stable M16 CSE boundary key into a new corpus file."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m16_to_corpus", Path(__file__).with_name("m16_to_corpus.py"))
M16 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M16)


def main():
    temp = ROOT / "_build/m16_reclaim"
    temp.mkdir(parents=True, exist_ok=True)
    M16.CASES = temp
    M16.EXCLUDED = {}
    M16.convert("m16_array_review")
    data = json.loads((temp / "m16_array_review.json").read_text(encoding="utf-8"))
    records = []
    for record in data["records"]:
        if record["id"] == "m16_array_review-m16-review-016":
            records.append(record)
    if len(records) != 1:
        raise SystemExit(f"expected one reclaimed record, got {len(records)}")
    records[0]["tags"].append("reclaimed")
    out = ROOT / "_build/converted/m16_reclaimed.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed record")


if __name__ == "__main__":
    main()
