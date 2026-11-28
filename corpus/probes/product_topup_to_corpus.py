#!/usr/bin/env python3
"""Copy real-Excel PRODUCT top-up answers into the corpus."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "corpus/probes/product_topup.results.json"
OUT = ROOT / "_build/converted/product-topup.json"
SKIPPED = ROOT / "_build/converted/product-topup.skipped.txt"
OUT.parent.mkdir(parents=True, exist_ok=True)


def value(v):
    kind, raw = v["t"], v.get("v")
    if kind == "number": return {"type": "number", "value": raw}
    if kind == "text": return {"type": "text", "value": raw}
    if kind == "bool": return {"type": "bool", "value": bool(raw)}
    if kind == "error": return {"type": "error", "value": raw}
    if kind == "blank": return {"type": "blank", "value": None}
    raise ValueError(v)


def cell(spec):
    if spec == "blank": return None
    if spec.startswith("n:"): return float(spec[2:])
    if spec.startswith("t:"): return spec[2:]
    if spec.startswith("b:"): return bool(int(spec[2:]))
    if spec.startswith("e:"): return {"error": spec[2:]}
    raise ValueError(spec)


def main():
    records, skipped = [], []
    for probe in json.loads(SOURCE.read_text(encoding="utf-8-sig")):
        pid = probe["id"]
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        grid = {}
        for item in filter(None, probe.get("setup", "").split(";")):
            addr, spec = item.split("=", 1)
            grid[addr.upper()] = cell(spec)
        records.append({
            "id": "product-" + pid, "formula": probe["formula"], "grid": grid,
            "expected": value(probe["value"]), "tags": ["probe", "normal", "product"],
            "source": "excel-desktop", "notes": "real Excel 2611 R6 PRODUCT top-up",
            "anchor": probe["anchor"].upper(),
        })
    OUT.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    SKIPPED.write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"product-topup: {len(records)} records, {len(skipped)} skipped")


if __name__ == "__main__":
    main()
