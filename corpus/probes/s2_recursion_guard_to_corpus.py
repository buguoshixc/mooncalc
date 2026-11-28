#!/usr/bin/env python3
"""Convert the 72 stable S2 recursion-guard probes verbatim."""
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    M34.CASES = ROOT / "_build/converted"
    M34.CASES.mkdir(parents=True, exist_ok=True)
    M34.EXCLUDED = {}
    M34.convert("s2_recursion_guard", tag="s2")
    records = M34.json.loads((M34.CASES / "s2_recursion_guard.json").read_text(encoding="utf-8"))["records"]
    for record in records:
        record["tags"] = ["probe", "normal", "s2", "lambda", "recursion", "guard"]
    (M34.CASES / "s2_recursion_guard.json").write_text(
        M34.json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                       ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"s2_recursion_guard.json: {len(records)} records")


if __name__ == "__main__":
    main()
