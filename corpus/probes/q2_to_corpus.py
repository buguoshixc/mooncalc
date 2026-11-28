#!/usr/bin/env python3
"""Convert stable Q2 real-Excel recursion probes into one corpus file."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    temp = ROOT / "_build/q2_convert"
    temp.mkdir(parents=True, exist_ok=True)
    M34.CASES = temp
    M34.EXCLUDED = {}
    sources = ("q2_recursion_stable1", "q2_let_clarify")
    for source in sources:
        M34.convert(source, tag="q2")
    records = []
    for source in sources:
        data = json.loads((temp / f"{source}.json").read_text(encoding="utf-8"))
        for record in data["records"]:
            record["id"] = "q2_recursion-" + record["id"].removeprefix(source + "-")
            record["tags"] = ["probe", record["tags"][1], "q2", "lambda", "recursion"]
            records.append(record)
    out = ROOT / "_build/converted/q2_recursion.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} records")


if __name__ == "__main__":
    main()
