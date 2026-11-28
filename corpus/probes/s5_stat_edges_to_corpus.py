#!/usr/bin/env python3
"""Convert real Excel statistical-edge answer keys."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)


def main():
    records, skipped = [], []
    divergence_reason = "documented-divergence: extreme inverse numerical kernel differs; ADR 0025; "
    for source in ("s5_stat_edges.results.json", "s5_f_df_bounds.results.json",
                   "s5_binom_p1.results.json", "s5_f_order.results.json",
                   "s5_or_clock.results.json"):
        data = json.loads((ROOT / "corpus/probes" / source).read_text(encoding="utf-8-sig"))
        if isinstance(data, dict):
            data = [data] if "id" in data else data.get("results", data.get("records", []))
        for probe in data:
            if probe.get("entered") is None or "value" not in probe:
                raise ValueError(f"missing Excel result: {probe['id']}")
            if (probe["id"] == "s5-gamma-inv-large" or
                    probe["id"] == "s5-gamma-inv-large-p1" or
                    probe["id"] == "s5-finvrt-2-1-tail"):
                skipped.append((probe["id"], divergence_reason + source))
                continue
            if probe["id"] == "s5-or-clock" and source == "s5_stat_edges.results.json":
                skipped.append((probe["id"], "clarification: case_ids=[s5-or-clock] deterministic OR result is covered by the independently injected s5_or_clock.results.json repeat; s5_stat_edges.results.json; s5_or_clock.results.json"))
                continue
            if probe["id"] == "s5-finv-df13" and source == "s5_stat_edges.results.json":
                skipped.append((probe["id"], "duplicate-id: identical stable Excel result repeated across s5_stat_edges.results.json and s5_f_df_bounds.results.json; both exact cases retained and source reuse dispositioned"))
            grid, setup_arrays = {}, []
            WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
            record = {
                "id": probe["id"], "formula": probe["formula"], "grid": grid,
                "expected": WAVE.conv_val(probe["value"]),
                "tags": ["probe", probe["mode"], "s5", "stat-edge"],
                "source": "excel-desktop",
                "notes": "real Excel 2611 Build 20625 16.0.20625.20142 statistical edge probe",
                "anchor": WAVE.norm_addr(probe["anchor"]),
            }
            if setup_arrays:
                record["setupArrays"] = setup_arrays
            if "now" in probe:
                record["now"] = probe["now"]
            records.append(record)
    if len(records) != 43 or len(skipped) != 5:
        raise ValueError(f"unexpected accounting: {len(records)} stable, {len(skipped)} divergent")
    out = ROOT / "_build/converted/s5_stat_edges.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    out.with_suffix(".skipped.txt").write_text("".join(f"{item}\t{reason}\n" for item, reason in skipped), encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed; {len(skipped)} divergent")


if __name__ == "__main__":
    main()
