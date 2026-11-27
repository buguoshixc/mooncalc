#!/usr/bin/env python3
"""Reclaim stable TINV keys hidden by the historical W6 converter skip."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)


def main():
    probes = json.loads((ROOT / "corpus/probes/w6.results.json").read_text(encoding="utf-8-sig"))
    wanted = {"w6-tinv-017", "w6-tinv-018"}
    records = []
    for probe in probes:
        if probe["id"] not in wanted:
            continue
        if probe.get("entered") is None or "value" not in probe:
            raise SystemExit(f"stable key missing: {probe['id']}")
        grid = {}
        setup_arrays = []
        WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
        record = {
            "id": "w6-reclaimed-" + probe["id"],
            "formula": probe["formula"],
            "grid": grid,
            "expected": WAVE.conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], "w6", "tinv", "reclaimed"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 probe %s; anchor %s" % (probe["id"], probe["anchor"]),
            "anchor": WAVE.norm_addr(probe["anchor"]),
        }
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
    if len(records) != 2:
        raise SystemExit(f"expected 2 reclaimed records, got {len(records)}")
    out = ROOT / "corpus/cases/w6_reclaimed.json"
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed records")


if __name__ == "__main__":
    main()
