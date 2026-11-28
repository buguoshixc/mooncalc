#!/usr/bin/env python3
"""Convert real Excel empty-TEXTSPLIT answer keys without computing expectations."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)


def main():
    probes = json.loads((ROOT / "corpus/probes/s5_textsplit_empty.results.json").read_text(encoding="utf-8-sig"))
    records = []
    for probe in probes:
        if probe.get("entered") is None or "value" not in probe:
            raise ValueError(f"missing Excel result: {probe['id']}")
        grid, setup_arrays = {}, []
        WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
        record = {
            "id": probe["id"], "formula": probe["formula"], "grid": grid,
            "expected": WAVE.conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], "s5", "textsplit-empty"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 Build 20625 16.0.20625.20142 empty TEXTSPLIT probe",
            "anchor": WAVE.norm_addr(probe["anchor"]),
        }
        if probe["mode"] == "dynamic":
            record["array"] = {"kind": "dynamic", "anchor": WAVE.norm_addr(probe["anchor"]), "rows": 1, "cols": 1}
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
    if len(records) != 6:
        raise ValueError("expected six TEXTSPLIT answer keys")
    out = ROOT / "_build/converted/s5_textsplit_empty.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed")


if __name__ == "__main__":
    main()
