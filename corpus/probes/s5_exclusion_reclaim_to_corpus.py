#!/usr/bin/env python3
"""Reclaim stable 20142 exclusion re-probes without computing expected values."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)


def main():
    probes = json.loads((ROOT / "corpus/probes/s5_exclusion_reprobe.results.json").read_text(encoding="utf-8-sig"))
    wanted = {"refs-names-027", "p126"}
    records = []
    selected = []
    for probe in probes:
        if probe["id"] in wanted:
            selected.append(probe)
    if len(selected) != 4 or {probe["id"] for probe in selected} != wanted:
        raise ValueError("expected three p126 repeats and one refs-names-027")
    for probe in selected[:1] + selected[3:]:
        if probe.get("entered") is None or "value" not in probe:
            raise ValueError(f"stable key missing: {probe['id']}")
        grid, setup_arrays = {}, []
        WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
        names = {}
        for entry in (probe.get("options") or {}).get("names", []):
            key = WAVE.ascii_upper(entry["name"])
            if entry["scope"] != "*":
                key = WAVE.ascii_upper(entry["scope"]) + "!" + key
            names[key] = entry["ref"]
        if names:
            grid["names"] = names
        record = {
            "id": probe["id"],
            "formula": probe["formula"],
            "grid": grid,
            "expected": WAVE.conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], "s5", "exclusion-reclaimed"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 Build 20625 16.0.20625.20142 re-probe",
            "anchor": WAVE.norm_addr(probe["anchor"]),
        }
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
    if {record["id"] for record in records} != wanted or len(records) != 2:
        raise ValueError("expected exactly two reclaimed records")
    out = ROOT / "_build/converted/s5_exclusion_reclaimed.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed")


if __name__ == "__main__":
    main()
