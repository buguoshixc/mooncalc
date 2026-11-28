#!/usr/bin/env python3
"""Convert M13 real-Excel probe results to corpus schema."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROBES = ROOT / "corpus/probes"
CASES = ROOT / "_build" / "converted"
CASES.mkdir(parents=True, exist_ok=True)


def conv(v):
    kind, raw = v["t"], v.get("v")
    if kind == "number": return {"type": "number", "value": raw}
    if kind == "text": return {"type": "text", "value": raw}
    if kind == "bool": return {"type": "bool", "value": bool(raw)}
    if kind == "error": return {"type": "error", "value": raw}
    if kind == "blank": return {"type": "blank", "value": None}
    raise ValueError(v)


def cell(spec):
    if spec == "blank": return None
    if spec.startswith("n:"): return float(spec[2:])
    if spec.startswith("t:"): return spec[2:]
    if spec.startswith("b:"): return bool(int(spec[2:]))
    if spec.startswith("e:"): return {"error": spec[2:]}
    if spec.startswith("f:"): return {"formula": spec[2:]}
    raise ValueError(spec)


def convert(name):
    records, skipped = [], []
    for probe in json.loads((PROBES / f"{name}.results.json").read_text(encoding="utf-8-sig")):
        pid = probe["id"]
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        grid = {}
        for item in filter(None, probe.get("setup", "").split(";")):
            addr, spec = item.split("=", 1)
            grid[addr.upper()] = cell(spec)
        opts = probe.get("options") or {}
        if opts.get("date1904"):
            grid["date1904"] = True
        is_random = probe["formula"].strip() == "=RAND()"
        record = {
            "id": name + "-" + pid, "formula": probe["formula"], "grid": grid,
            "expected": {"type": "blank", "value": None} if is_random else conv(probe["value"]),
            "tags": ["probe", probe["mode"], name],
            "source": "excel-desktop", "notes": "real Excel 2611 M13 probe",
            "anchor": probe["anchor"].upper(),
        }
        if is_random:
            record["property"] = {"kind": "random-range", "min": 0.0, "max": 1.0,
                                  "max_inclusive": False, "integer": False,
                                  "mean_min": None, "mean_max": None, "min_unique": 0}
            record["tags"].append("random-property")
        if opts.get("iter"):
            record["iter"] = opts["iter"]
            record["tags"].append("iter")
        if "now" in probe:
            record["now"] = probe["now"]
            record["tags"].append("clock")
        records.append(record)
    (CASES / f"{name}.json").write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                                                   ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    (CASES / f"{name}.skipped.txt").write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"{name}: {len(records)} records, {len(skipped)} skipped")


def main():
    for name in ("date1904", "locale_zhcn", "nonbmp_case", "iter_volatile", "numbervalue_clarify"):
        convert(name)


if __name__ == "__main__":
    main()
