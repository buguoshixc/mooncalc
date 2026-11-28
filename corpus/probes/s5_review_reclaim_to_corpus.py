#!/usr/bin/env python3
"""Convert 20142 review re-probes; keep the documented SUM-space divergence separate."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    temp = ROOT / "_build/s5_review_reclaim"
    out = ROOT / "_build/converted/s5_review_reclaimed.json"
    disposition_out = ROOT / "_build/converted/s5_review_divergences.json"
    temp.mkdir(parents=True, exist_ok=True)
    out.parent.mkdir(parents=True, exist_ok=True)
    M34.CASES = temp
    M34.EXCLUDED = {}
    M34.convert("s5_review_reprobe", tag="s5")
    data = json.loads((temp / "s5_review_reprobe.json").read_text(encoding="utf-8"))
    records, dispositions = [], []
    for record in data["records"]:
        if record["formula"].startswith("=SUM "):
            dispositions.append({
                "id": record["id"].removeprefix("s5_review_reprobe-"),
                "source": "s5_review_reprobe.results.json",
                "category": "documented-divergence",
                "reason": "用户明确要求保留 Ident+空白+` 的宽松解析；Excel 20142 返回 #NAME?；ADR 0018",
                "evidence": ["s5_review_reprobe.results.json", "PROVENANCE.md"],
            })
        elif record["formula"] == "=RANDARRAY()":
            record["expected"] = {"type": "blank", "value": None}
            record["property"] = {
                "kind": "random-range", "min": 0.0, "max": 1.0,
                "max_inclusive": False, "integer": False,
                "mean_min": None, "mean_max": None, "min_unique": 0,
            }
            record["tags"] = ["probe", "normal", "s5", "randarray", "random-property"]
            records.append(record)
        else:
            record["tags"] = ["probe", "normal", "s5", "review", "reclaimed"]
            if record["formula"].startswith("=RATE("):
                record["tags"].append("rate")
            records.append(record)
    if len(records) != 24 or len(dispositions) != 6:
        raise ValueError(f"expected 24 reclaimed and 6 documented divergences, got {len(records)}/{len(dispositions)}")
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    (out.parent / "s5_review_reclaimed.skipped.txt").write_text("", encoding="utf-8")
    disposition_out.write_text(json.dumps({"schema": "mooncalc-probe-dispositions/1", "records": dispositions},
                                          ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"s5_review_reclaimed: {len(records)} records; {len(dispositions)} documented divergences")


if __name__ == "__main__":
    main()
