#!/usr/bin/env python3
"""Convert the re-probed RANDBETWEEN boundary to an ADR 0011 property key."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "corpus/probes/w3_random_reclaim.results.json"
OUT = ROOT / "_build/converted/w3-random-reclaimed.json"
SKIPPED = ROOT / "_build/converted/w3-random-reclaimed.skipped.txt"
OUT.parent.mkdir(parents=True, exist_ok=True)


def main():
    probes = json.loads(SOURCE.read_text(encoding="utf-8-sig"))
    records, skipped = [], []
    for probe in probes:
        pid = probe["id"]
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        value = probe["value"]
        if value.get("t") != "number" or not (2 <= value.get("v") <= 10) or value["v"] != int(value["v"]):
            raise ValueError(f"stable RANDBETWEEN sample violated the probed integer [2,10] property: {pid}")
        records.append({
            "id": "w3-reclaimed-" + pid,
            "formula": probe["formula"],
            "grid": {"A1": {"formula": "=1+1"}, "A2": {"formula": "=5+5"}},
            "expected": {"type": "blank", "value": None},
            "property": {
                "kind": "random-range", "min": 2.0, "max": 10.0,
                "max_inclusive": True, "integer": True,
                "mean_min": None, "mean_max": None, "min_unique": 0,
            },
            "tags": ["probe", "normal", "randbetween", "random-property", "reclaimed"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 R3 random-boundary re-probe; ADR 0011 property",
            "anchor": probe["anchor"].upper(),
        })
    OUT.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n",
                   encoding="utf-8")
    SKIPPED.write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"w3-random-reclaimed: {len(records)} properties, {len(skipped)} skipped")


if __name__ == "__main__":
    main()
