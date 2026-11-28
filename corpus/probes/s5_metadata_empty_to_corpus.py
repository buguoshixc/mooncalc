#!/usr/bin/env python3
"""Convert Excel metadata-range probes and account for rejected entry."""
import importlib.util
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)


def main():
    probes = json.loads((ROOT / "corpus/probes/s5_metadata_empty.results.json").read_text(encoding="utf-8-sig"))
    records, skipped = [], []
    for probe in probes:
        if probe.get("entered") is None:
            skipped.append((probe["id"], "excel-rejected: 20142 Formula/Formula2 entry rejected; s5_metadata_empty.results.json"))
            continue
        grid, setup_arrays = {}, []
        WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
        record = {
            "id": probe["id"], "formula": probe["formula"], "grid": grid,
            "expected": WAVE.conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], "s5", "metadata-empty"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 Build 20625 16.0.20625.20142 metadata range probe",
            "anchor": WAVE.norm_addr(probe["anchor"]),
        }
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
    if len(records) != 3 or len(skipped) != 1:
        raise ValueError("expected three stable metadata keys and one rejected entry")
    out = ROOT / "_build/converted/s5_metadata_empty.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    out.with_suffix(".skipped.txt").write_text("".join(f"{item}\t{reason}\n" for item, reason in skipped), encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed; {len(skipped)} rejected")


if __name__ == "__main__":
    main()
