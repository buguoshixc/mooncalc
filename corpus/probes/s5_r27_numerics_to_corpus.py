#!/usr/bin/env python3
"""Convert real Excel R27 numerical boundary answer keys."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)
OUTPUTS = {"s5_r27_numerics"}
DIVERGENT_IDS = (
    "r27-finv-p1e300-11", "r27-finv-p1e300-12",
    "r27-finvrt-a1e300-11", "r27-finvrt-a1e300-12", "r27-finvrt-a1e300-21",
    "r27-finvrt-a1e300-22", "r27-finvrt-a1e300-23", "r27-finv-near1-21",
    "r27-finvrt-near1-11", "r27-finvrt-near1-12",
    "r27-gamma-1e8-p001", "r27-gamma-1e8-p01", "r27-gamma-1e8-p1",
    "r27-gamma-1e8-p9", "r27-gamma-1e8-p99", "r27-gamma-1e8-p999",
    "r27-gamma-5e9-p999", "r27-gamma-9e9-p001", "r27-gamma-9e9-p01",
    "r27-gamma-9e9-p1", "r27-gamma-9e9-p5", "r27-gamma-9e9-p9", "r27-gamma-9e9-p99",
    "r27-gamma-1e10-p001", "r27-gamma-1e10-p1", "r27-gamma-1e10-p5",
    "r27-gamma-1e10-p9", "r27-gamma-1e10-p999", "r27-gamma-1e11-p001",
    "r27-gamma-1e11-p1", "r27-gamma-1e11-p5", "r27-gamma-1e11-p9",
    "r27-gamma-1e11-p999", "r27-gamma-1e15-p001", "r27-gamma-1e15-p1",
    "r27-gamma-1e15-p5", "r27-gamma-1e15-p9", "r27-gamma-1e15-p999",
    "repeat-finv-11", "repeat-finv-12", "repeat-finvrt-11",
    "repeat-finvrt-near1-12", "repeat-gamma-5e9-p999", "repeat-gamma-1e8-p001",
)
EXCLUDED = {item: f"documented-divergence: extreme F/Gamma inverse domain differs from Excel 20142; ADR 0025; s5_r27_numerics.results.json; s5_r27_repeat.results.json"
            for item in DIVERGENT_IDS}


def main():
    records, skipped = [], []
    for source in ("s5_r27_numerics.results.json", "s5_r27_repeat.results.json"):
        data = json.loads((ROOT / "corpus/probes" / source).read_text(encoding="utf-8-sig"))
        for probe in data:
            if probe.get("entered") is None or "value" not in probe:
                raise ValueError(f"missing Excel result: {probe['id']}")
            if probe["id"] in EXCLUDED:
                skipped.append((probe["id"], EXCLUDED[probe["id"]]))
                continue
            grid, setup_arrays = {}, []
            WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
            record = {
                "id": probe["id"], "formula": probe["formula"], "grid": grid,
                "expected": WAVE.conv_val(probe["value"]),
                "tags": ["probe", probe["mode"], "s5", "r27-numeric"],
                "source": "excel-desktop",
                "notes": "real Excel 2611 Build 20625 16.0.20625.20142 R27 numerical boundary probe",
                "anchor": WAVE.norm_addr(probe["anchor"]),
            }
            if setup_arrays:
                record["setupArrays"] = setup_arrays
            records.append(record)
    if len(records) != 33 or len(skipped) != 44:
        raise ValueError(f"unexpected accounting: {len(records)} stable, {len(skipped)} divergent")
    out = ROOT / "_build/converted/s5_r27_numerics.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    out.with_suffix(".skipped.txt").write_text("".join(f"{item}\t{reason}\n" for item, reason in skipped), encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed; {len(skipped)} divergent")


if __name__ == "__main__":
    main()
