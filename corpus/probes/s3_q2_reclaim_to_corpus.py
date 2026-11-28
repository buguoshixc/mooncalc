#!/usr/bin/env python3
"""Reclaim every stable Q2 probe not already present in the frozen Q2 corpus."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)

SOURCES = (
    "q2_recursion_stable1", "q2_let_clarify", "q2_recursion_stable2", "q2_recursion_stable3",
    "q2_recursion", "q2_recursion_bisect", "q2_recursion_bisect2", "q2_recursion_bisect3",
    "q2_recursion_bisect4", "q2_recursion_boundary", "q2_let_bisect",
)


def main():
    temp = ROOT / "_build/s3_q2_reclaim"
    temp.mkdir(parents=True, exist_ok=True)
    M34.CASES = temp
    M34.EXCLUDED = {}
    for source in SOURCES:
        M34.convert(source, tag="q2")
    existing = json.loads((ROOT / "corpus/cases/q2_recursion.json").read_text(encoding="utf-8-sig"))["records"]
    existing_ids = {record["id"] for record in existing}
    records, seen = [], set()
    for source in SOURCES:
        data = json.loads((temp / f"{source}.json").read_text(encoding="utf-8"))
        for record in data["records"]:
            pid = record["id"].removeprefix(source + "-")
            accounted = any(case_id.endswith("-" + pid) for case_id in existing_ids)
            if pid not in seen and not accounted:
                record["id"] = f"s3-q2-{source}-{pid}"
                record["tags"] = ["probe", "normal", "s3", "q2", "lambda", "recursion", "reclaimed"]
                records.append(record)
            seen.add(pid)
    if len(records) != 66:
        raise ValueError(f"expected 66 unique reclaimed Q2 records, got {len(records)}")
    out = ROOT / "_build/converted/s3_q2_reclaimed.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    (out.parent / "s3_q2_reclaimed.skipped.txt").write_text("", encoding="utf-8")
    print(f"{out.name}: {len(records)} unique reclaimed Q2 records")


if __name__ == "__main__":
    main()
