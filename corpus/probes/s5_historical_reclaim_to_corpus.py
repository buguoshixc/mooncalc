#!/usr/bin/env python3
"""Reclaim the stable 20142 RATE key and account for host-API research probes."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    temp = ROOT / "_build/s5_historical_reclaim"
    out = ROOT / "_build/converted/s5_historical_reclaimed.json"
    disposition_out = ROOT / "_build/converted/s5_historical_reprobe.json"
    temp.mkdir(parents=True, exist_ok=True)
    out.parent.mkdir(parents=True, exist_ok=True)
    M34.CASES = temp
    M34.EXCLUDED = {}
    M34.convert("s5_historical_reprobe", tag="s5")
    data = json.loads((temp / "s5_historical_reprobe.json").read_text(encoding="utf-8"))["records"]
    records, dispositions = [], []
    for record in data:
        pid = record["id"].removeprefix("s5_historical_reprobe-")
        if record["formula"].startswith("=RATE(") and record["tags"][1] == "normal":
            record["id"] = "s5-historical-" + pid
            record["tags"] = ["probe", "normal", "s5", "rate", "historical", "reclaimed"]
            records.append(record)
        elif pid == "s5hist-tn01-normal":
            record["id"] = "s5-historical-" + pid
            record["tags"] = ["probe", "normal", "s5", "transpose", "historical", "reclaimed"]
            records.append(record)
        elif record["tags"][1] == "normal" and record["formula"].startswith("=TEXT("):
            record["id"] = "s5-historical-" + pid
            record["tags"] = ["probe", "normal", "s5", "text", "historical", "reclaimed"]
            records.append(record)
        else:
            dispositions.append({
                "id": pid, "source": "s5_historical_reprobe.results.json",
                "category": "clarification",
                "reason": "20142 normal/evaluate 对照研究；普通公式语义已在现有批次，Evaluate 宿主 API 差异不进入单元格分母",
                "evidence": ["s5_historical_reprobe.results.json"],
            })
    if len(records) != 26 or len(dispositions) != 26:
        raise ValueError(f"expected 26 reclaimed and 26 research dispositions, got {len(records)}/{len(dispositions)}")
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    (out.parent / "s5_historical_reclaimed.skipped.txt").write_text("", encoding="utf-8")
    disposition_out.write_text(json.dumps({"schema": "mooncalc-probe-dispositions/1", "records": dispositions},
                                          ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"s5_historical_reclaimed: {len(records)} record; {len(dispositions)} research dispositions")


if __name__ == "__main__":
    main()
