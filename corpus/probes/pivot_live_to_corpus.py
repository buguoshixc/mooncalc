#!/usr/bin/env python3
"""Copy live-PivotTable GETPIVOTDATA answers and deterministic cache contracts."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "corpus/probes/pivot_live.results.json"
OUT = ROOT / "_build/converted/pivot-live.json"
SKIPPED = ROOT / "_build/converted/pivot-live.skipped.txt"
OUT.parent.mkdir(parents=True, exist_ok=True)
CACHE = {
    "anchor": "E1", "rows": 4, "cols": 2,
    "source": [
        ["Region", "Product", "Sales"],
        ["East", "Apple", 10], ["East", "Pear", 20],
        ["West", "Apple", 30], ["West", "Pear", 40],
        ["North", "Apple", 50],
    ],
    "fields": [
        {"name": "Region", "role": "row"},
        {"name": "Product", "role": "source"},
        {"name": "Sales", "role": "data"},
    ],
    "data_field": "Sales", "caption": "Sum of Sales", "aggregation": "sum",
}


def conv_val(value):
    kind = value["t"]
    raw = value.get("v")
    if kind == "number":
        return {"type": "number", "value": raw}
    if kind == "text":
        return {"type": "text", "value": raw}
    if kind == "bool":
        return {"type": "bool", "value": bool(raw)}
    if kind == "error":
        return {"type": "error", "value": raw}
    if kind == "blank":
        return {"type": "blank", "value": None}
    raise ValueError(f"bad value: {value!r}")


def main():
    records, skipped = [], []
    for probe in json.loads(SOURCE.read_text(encoding="utf-8-sig")):
        pid = probe["id"]
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        records.append({
            "id": "pivot-live-" + pid,
            "formula": probe["formula"],
            "grid": {"pivotCaches": [CACHE]},
            "expected": conv_val(probe["value"]),
            "tags": ["probe", "normal", "getpivotdata", "live-pivot"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 live PivotTable; deterministic host cache injection",
            "anchor": "J1",
        })
    OUT.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n",
                   encoding="utf-8")
    SKIPPED.write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"pivot-live: {len(records)} records, {len(skipped)} skipped")


if __name__ == "__main__":
    main()
