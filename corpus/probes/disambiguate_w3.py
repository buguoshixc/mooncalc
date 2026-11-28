#!/usr/bin/env python3
"""Disambiguate a duplicated W3 top-up id without changing any answer value."""
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PATH = ROOT / "_build/converted/w3.json"
PATH.parent.mkdir(parents=True, exist_ok=True)
TARGET = "w3-w3-erf.precise-020"


def main():
    data = json.loads(PATH.read_text(encoding="utf-8"))
    seen = 0
    for record in data["records"]:
        if record["id"] != TARGET:
            continue
        seen += 1
        if seen > 1:
            record["id"] = TARGET + "-topup"
            record["notes"] += "; duplicate probe id disambiguated by R3 audit"
    if seen != 2:
        raise SystemExit(f"expected 2 occurrences of {TARGET}, found {seen}")
    PATH.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print("renamed duplicate", TARGET)


if __name__ == "__main__":
    main()
