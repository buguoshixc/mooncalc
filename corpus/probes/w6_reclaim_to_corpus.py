#!/usr/bin/env python3
"""Reclaim stable TINV keys and explicitly account for every other W6 probe."""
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
    cases = json.loads((ROOT / "corpus/cases/w6.json").read_text(encoding="utf-8-sig"))
    case_ids = {record["id"] for record in cases["records"]}
    skipped_path = ROOT / "corpus/cases/w6.skipped.txt"
    skipped_ids = {line.split("\t", 1)[0] for line in skipped_path.read_text(encoding="utf-8-sig").splitlines() if line}
    records, dispositions = [], []
    for probe in probes:
        pid = probe["id"]
        if probe.get("entered") is None:
            dispositions.append({"id": pid, "source": "w6.results.json", "category": "excel-rejected",
                                 "reason": "Excel rejected entry; see w6.results.json",
                                 "evidence": ["w6.results.json"]})
        elif pid not in wanted:
            case_id = "w6-" + pid
            if case_id in case_ids:
                dispositions.append({"id": pid, "source": "w6.results.json", "category": "covered-elsewhere",
                                     "reason": "stable key already present in the frozen W6 corpus",
                                     "case_ids": [case_id]})
            elif pid in skipped_ids:
                repeat = "s5_host_reprobe.results.json"
                dispositions.append({"id": pid, "source": "w6.results.json", "category": "non-stationary",
                                     "reason": "historical W6 transient exclusion; see w6.skipped.txt and ADR 0012",
                                     "evidence": ["w6.results.json", repeat, "w6.skipped.txt"]})
            else:
                raise ValueError(f"unaccounted W6 probe: {pid}")
        else:
            if "value" not in probe:
                raise ValueError(f"stable key missing: {pid}")
            grid, setup_arrays = {}, []
            WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
            record = {
                "id": "w6-reclaimed-" + pid,
                "formula": probe["formula"], "grid": grid,
                "expected": WAVE.conv_val(probe["value"]),
                "tags": ["probe", probe["mode"], "w6", "tinv", "reclaimed"],
                "source": "excel-desktop",
                "notes": "real Excel 2611 probe %s; anchor %s" % (pid, probe["anchor"]),
                "anchor": WAVE.norm_addr(probe["anchor"]),
            }
            if setup_arrays:
                record["setupArrays"] = setup_arrays
            records.append(record)
    if len(records) != 2:
        raise ValueError(f"expected 2 reclaimed records, got {len(records)}")
    out = ROOT / "_build/converted/w6_reclaimed.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    disposition_out = ROOT / "_build/converted/w6_reclaim.json"
    disposition_out.parent.mkdir(parents=True, exist_ok=True)
    disposition_out.write_text(
        json.dumps({"schema": "mooncalc-probe-dispositions/1", "records": dispositions},
                   ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed; {len(dispositions)} dispositions")


if __name__ == "__main__":
    main()
