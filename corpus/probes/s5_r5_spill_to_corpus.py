#!/usr/bin/env python3
"""Reclaim the omitted CSE ROWS(D4#) key from real Excel results."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    data = json.loads((ROOT / "corpus/probes/s5_r5_spill.results.json").read_text(encoding="utf-8-sig"))
    probe = data[0] if isinstance(data, list) else data
    if probe["id"] != "s21" or probe.get("entered") is None or "value" not in probe:
        raise ValueError("stable s21 result missing")
    grid, setup_arrays = {}, []
    for part in M34.split_setup(probe.get("setup", "")):
        if not part:
            continue
        addr, spec = part.split("=", 1)
        value, setup_array = M34.parse_setup_item(addr, spec)
        if setup_array is not None:
            setup_arrays.append(setup_array)
        elif value is not None:
            grid[M34.norm_addr(addr)] = value
    record = {
        "id": "s21", "formula": probe["formula"], "grid": grid,
        "expected": M34.conv_value(probe["value"]),
        "tags": ["probe", "normal", "s5", "r5-reclaimed"],
        "source": "excel-desktop",
        "notes": "real Excel 2611 Build 20625 16.0.20625.20142 CSE spill re-probe",
        "anchor": M34.norm_addr(probe["anchor"]), "setupArrays": setup_arrays,
    }
    out = ROOT / "_build/converted/s5_r5_spill_reclaimed.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": [record]},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: 1 reclaimed")


if __name__ == "__main__":
    main()
