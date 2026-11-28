#!/usr/bin/env python3
"""Copy stable R5 refs re-probe answers into a new corpus file."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "corpus/probes/refs_reclaim1.results.json"
OUT = ROOT / "_build/converted/refs-reclaimed.json"
SKIPPED = ROOT / "_build/converted/refs-reclaimed.skipped.txt"
OUT.parent.mkdir(parents=True, exist_ok=True)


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


def parse_cell(spec):
    if spec == "blank":
        return None
    if spec.startswith("n:"):
        return float(spec[2:])
    if spec.startswith("t:"):
        return spec[2:]
    if spec.startswith("b:"):
        return bool(int(spec[2:]))
    if spec.startswith("e:"):
        return {"error": spec[2:]}
    if spec.startswith("f:"):
        return {"formula": spec[2:]}
    raise ValueError(f"bad setup cell: {spec!r}")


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
            grid[addr.upper()] = parse_cell(spec)
        records.append({
            "id": pid,
            "formula": probe["formula"],
            "grid": grid,
            "expected": conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], "refs-reclaimed"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 R5 re-probe; anchor " + probe["anchor"],
            "anchor": probe["anchor"].upper(),
        })
    OUT.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n",
                   encoding="utf-8")
    SKIPPED.write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"refs-reclaimed: {len(records)} records, {len(skipped)} skipped")


if __name__ == "__main__":
    main()
