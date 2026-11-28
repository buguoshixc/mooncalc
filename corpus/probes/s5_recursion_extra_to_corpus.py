#!/usr/bin/env python3
"""Convert the 18 S5 five/six-parameter recursion boundary probes."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    out = ROOT / "_build/converted/s5_recursion_extra.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    M34.CASES = out.parent
    M34.EXCLUDED = {}
    M34.convert("s5_recursion_extra", tag="s5")
    data = json.loads(out.read_text(encoding="utf-8"))
    for record in data["records"]:
        record["tags"] = ["probe", "normal", "s5", "lambda", "recursion", "guard"]
    out.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    (out.parent / "s5_recursion_extra.skipped.txt").write_text("", encoding="utf-8")
    print(f"s5_recursion_extra.json: {len(data['records'])} records")


if __name__ == "__main__":
    main()
