#!/usr/bin/env python3
"""Audit corpus coverage, provenance fingerprints, and denominator hygiene."""
from __future__ import annotations

import argparse
import csv
import hashlib
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CASES = ROOT / "corpus/cases"
PROBES = ROOT / "corpus/probes"
CATALOG = ROOT / "corpus/spec/catalog.tsv"
PROVENANCE = CASES / "PROVENANCE.md"


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", type=Path)
    args = parser.parse_args()

    with CATALOG.open(encoding="utf-8-sig", newline="") as handle:
        catalog = list(csv.DictReader(handle, delimiter="\t"))
    registered = [row for row in catalog if row["official_status"] == "registered"]
    coverage = Counter()
    records_by_id = defaultdict(list)
    records_total = 0
    source_counts = Counter()
    for path in sorted(CASES.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        for record in data["records"]:
            records_total += 1
            source_counts[record.get("source", "?")] += 1
            records_by_id[record["id"]].append(path.name)
            tags = {tag.upper() for tag in record.get("tags", [])}
            formula = record.get("formula", "")
            formula_code = re.sub(r'"(?:[^"]|"")*"', '""', formula)
            for row in registered:
                name = row["name"].upper()
                pattern = rf"(?<![A-Z0-9_.]){re.escape(name)}\s*\("
                if name in tags or re.search(pattern, formula_code, re.IGNORECASE):
                    coverage[name] += 1

    gaps = []
    for row in registered:
        name = row["name"]
        minimum = 1 if row["classification"] == "degraded" else 15
        if coverage[name.upper()] < minimum:
            gaps.append({"name": name, "count": coverage[name.upper()], "minimum": minimum})

    duplicate_ids = {key: paths for key, paths in records_by_id.items() if len(paths) > 1}
    meta_errors = []
    meta_count = 0
    for meta_path in sorted(PROBES.glob("*.meta.json")):
        meta_count += 1
        meta = json.loads(meta_path.read_text(encoding="utf-8-sig"))
        if str(meta.get("excel_build")) != "20625":
            if not (meta_path.name == "sequence.results.json.meta.json" and str(meta.get("excel_build")) == "20527"):
                meta_errors.append(f"{meta_path.name}: build {meta.get('excel_build')}")
        result_name = meta_path.name.removesuffix(".meta.json")
        result_path = PROBES / result_name
        if result_path.exists() and meta.get("results_sha256") != sha256(result_path):
            meta_errors.append(f"{meta_path.name}: results SHA mismatch")
        spec_path = PROBES / Path(str(meta.get("spec_file", "")).replace("\\", "/")).name
        if spec_path.exists() and meta.get("spec_sha256") != sha256(spec_path):
            meta_errors.append(f"{meta_path.name}: spec SHA mismatch")

    provenance_errors = []
    provenance_hashes = 0
    if PROVENANCE.exists():
        recorded = {}
        pattern = re.compile(r"^\|\s*`([^`]+)`\s*\|(?:[^|]*\|)?\s*`([0-9a-fA-F]{64})`\s*\|", re.MULTILINE)
        for name, expected in pattern.findall(PROVENANCE.read_text(encoding="utf-8")):
            recorded[name] = expected
        for name, expected in recorded.items():
            candidates = [ROOT / name, PROBES / name, CASES / name]
            path = next((candidate for candidate in candidates if candidate.exists()), None)
            if path is None:
                continue
            provenance_hashes += 1
            if sha256(path).lower() != expected.lower():
                provenance_errors.append(f"{name}: SHA mismatch")

    report = {
        "catalog": {
            "candidates": len(catalog),
            "registered": len(registered),
            "unregistered": len(catalog) - len(registered),
            "implemented": sum(row["implemented"] == "yes" for row in catalog),
            "degraded": sum(row["classification"] == "degraded" for row in catalog),
        },
        "corpus": {
            "records": records_total,
            "sources": dict(source_counts),
            "unique_ids": len(records_by_id),
            "duplicate_ids": duplicate_ids,
            "coverage_gaps": gaps,
        },
        "provenance": {
            "meta_files": meta_count,
            "meta_errors": meta_errors,
            "recorded_hashes_checked": provenance_hashes,
            "hash_errors": provenance_errors,
        },
    }
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json:
        args.json.write_text(text, encoding="utf-8")
    print(text, end="")
    return 1 if gaps or duplicate_ids or meta_errors or provenance_errors else 0


if __name__ == "__main__":
    raise SystemExit(main())
