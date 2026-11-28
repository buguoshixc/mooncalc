#!/usr/bin/env python3
"""Convert the S5 mid-shape GAMMA.INV answer keys and their accounting.

The batch probes GAMMA.INV(p, A, 1) for A in 1E4..1E8 and nine probabilities,
three independent runs per point.  Points with A < 1E8 are reproducible by the
bounded kernel: run 1 becomes the exact case (after asserting that all three
runs are bit-identical) and runs 2/3 are dispositioned as covered-elsewhere.
Points with A >= 1E8 stay in the ADR 0025 documented-divergence scope.

Run from the repository root; writes only to _build/converted/.
"""
import importlib.util
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("wave_to_corpus", Path(__file__).with_name("wave_to_corpus.py"))
WAVE = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(WAVE)

SOURCE = "s5_gamma_midshape.results.json"
DIVERGENCE = "documented-divergence: A>=1E8 gamma inverse numerical representation differs; ADR 0025; "
COVERED = "covered-elsewhere: independent repeat of the stable 20142 key recorded as case_ids=[{}]; " + SOURCE
ID_RE = re.compile(r"^s5-gmid-(?P<shape>[0-9]+e[0-9]+)-p(?P<prob>[0-9]+)-r(?P<run>[123])$")


def main():
    data = json.loads((ROOT / "corpus/probes" / SOURCE).read_text(encoding="utf-8-sig"))
    if isinstance(data, dict):
        data = [data] if "id" in data else data.get("results", data.get("records", []))
    if len(data) != 243:
        raise ValueError(f"unexpected probe count: {len(data)}")

    runs = {}
    for probe in data:
        match = ID_RE.match(probe["id"])
        if not match:
            raise ValueError(f"unexpected probe id: {probe['id']}")
        if probe.get("entered") is None or "value" not in probe:
            raise ValueError(f"missing Excel result: {probe['id']}")
        if probe["value"].get("t") != "number":
            raise ValueError(f"unexpected value kind: {probe['id']}")
        runs.setdefault((match.group("shape"), match.group("prob")), []).append(probe)

    records, dispositions = [], []
    for (shape, prob), group in sorted(runs.items()):
        if len(group) != 3:
            raise ValueError(f"expected three runs for {shape}/p{prob}, got {len(group)}")
        values = {probe["value"]["v"] for probe in group}
        formulas = {probe["formula"] for probe in group}
        if len(values) != 1 or len(formulas) != 1:
            raise ValueError(f"unstable repeats for {shape}/p{prob}: {values}")
        extreme = float(shape.replace("e", "E")) >= 1.0e8
        for probe in group:
            if extreme:
                dispositions.append({
                    "id": probe["id"],
                    "source": SOURCE,
                    "category": "documented-divergence",
                    "reason": DIVERGENCE + SOURCE,
                    "evidence": [SOURCE, "PROVENANCE.md"],
                })
            elif probe["id"].endswith("-r1"):
                grid, setup_arrays = {}, []
                WAVE.add_setup(grid, probe.get("setup", ""), setup_arrays)
                record = {
                    "id": probe["id"], "formula": probe["formula"], "grid": grid,
                    "expected": WAVE.conv_val(probe["value"]),
                    "tags": ["probe", probe["mode"], "s5", "gamma-midshape"],
                    "source": "excel-desktop",
                    "notes": "real Excel 2611 Build 20625 16.0.20625.20142 gamma inverse mid-shape probe",
                    "anchor": WAVE.norm_addr(probe["anchor"]),
                }
                if setup_arrays:
                    record["setupArrays"] = setup_arrays
                records.append(record)
            else:
                case_id = probe["id"].rsplit("-r", 1)[0] + "-r1"
                dispositions.append({
                    "id": probe["id"],
                    "source": SOURCE,
                    "category": "covered-elsewhere",
                    "reason": COVERED.format(case_id),
                    "evidence": [SOURCE],
                    "case_ids": [case_id],
                })

    if len(records) != 72 or len(dispositions) != 144 + 27:
        raise ValueError(f"unexpected accounting: {len(records)} cases, {len(dispositions)} dispositions")
    if len({record["id"] for record in records}) != len(records):
        raise ValueError("duplicate case ids")

    out = ROOT / "_build/converted/s5_gamma_midshape.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    sidecar = ROOT / "_build/converted/s5_gamma_midshape.dispositions.json"
    sidecar.write_text(json.dumps({"schema": "mooncalc-probe-dispositions/1", "records": dispositions},
                                  ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} stable keys; {len(dispositions)} probe runs accounted")


if __name__ == "__main__":
    main()
