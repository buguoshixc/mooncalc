#!/usr/bin/env python3
"""Convert real Excel R26 numerical boundary answer keys."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)
SOURCE = "s5_r26_numerics.results.json"
OUTPUTS = {"s5_r26_numerics"}
EXCLUDED = {
    "r26-gamma-inv-1e14-p1": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e14-p5": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e14-p9": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e15-scale2-p5": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e15-p1": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e15-p9": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e13-p5": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e12-p5": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e11-p5": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e10-p5": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e12-p1": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e12-p9": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-a9e9": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-a11e9": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-a2e10": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-a5e10": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-a9e10": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-a11e10": f"documented-divergence: Excel 20142 large-shape GAMMA.INV kernel is non-monotonic in the probed domain; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e8-p1": f"documented-divergence: Wilson-Hilferty large-gamma inverse differs from Excel by about 1.6e-14 relative; ADR 0025; {SOURCE}",
    "r26-gamma-inv-1e8-p9": f"documented-divergence: Wilson-Hilferty large-gamma inverse differs from Excel by about 1.6e-14 relative; ADR 0025; {SOURCE}",
    "r26-finvrt-1e20-21": f"documented-divergence: Excel 20142 extreme F.INV.RT(2,1) tail follows the opposite numerical branch; ADR 0025; {SOURCE}",
    "r26-finvrt-1e-20-21": f"documented-divergence: Excel 20142 extreme F.INV.RT(2,1) tail follows the opposite numerical branch; ADR 0025; {SOURCE}",
    "r26-beta-tail-1e15": f"documented-divergence: extreme half-order beta erfc tail differs at about 5.4e-14 relative; ADR 0024; {SOURCE}",
    "r26-beta-tail-1e16": f"documented-divergence: extreme half-order beta erfc tail differs in the probed A*(1-X)>=100 region; ADR 0024; {SOURCE}",
}


def main():
    data = json.loads((ROOT / "corpus/probes" / SOURCE).read_text(encoding="utf-8-sig"))
    records, skipped = [], []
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
            "tags": ["probe", probe["mode"], "s5", "r26-numeric"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 Build 20625 16.0.20625.20142 R26 numerical boundary probe",
            "anchor": WAVE.norm_addr(probe["anchor"]),
        }
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
    if len(records) != 33 or len(skipped) != 24:
        raise ValueError(f"unexpected accounting: {len(records)} stable, {len(skipped)} divergent")
    out = ROOT / "_build/converted/s5_r26_numerics.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    out.with_suffix(".skipped.txt").write_text("".join(f"{item}\t{reason}\n" for item, reason in skipped), encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed; {len(skipped)} divergent")


if __name__ == "__main__":
    main()
