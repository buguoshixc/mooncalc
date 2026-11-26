#!/usr/bin/env python3
"""Align the pinned catalog with the completed registry and degradation policy."""
import csv
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PATH = ROOT / "corpus/spec/catalog.tsv"


def main():
    with PATH.open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle, delimiter="\t")
        fields = reader.fieldnames
        rows = list(reader)
    for row in rows:
        if row["official_status"] != "registered":
            continue
        if row["classification"] == "degraded":
            row["implemented"] = "degraded"
        else:
            row["implemented"] = "yes"
            if row["classification"] == "degradation-candidate":
                row["classification"] = "implemented"
    with PATH.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.DictWriter(handle, fieldnames=fields, delimiter="\t", lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    registered = sum(row["official_status"] == "registered" for row in rows)
    implemented = sum(row["implemented"] == "yes" for row in rows)
    degraded = sum(row["classification"] == "degraded" for row in rows)
    print(f"registered={registered} implemented={implemented} degraded={degraded}")
    assert (registered, implemented, degraded) == (510, 498, 12)


if __name__ == "__main__":
    main()
