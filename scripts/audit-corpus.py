#!/usr/bin/env python3
"""Audit corpus coverage, provenance fingerprints, and denominator hygiene."""
from __future__ import annotations

import argparse
import csv
import hashlib
import importlib.util
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

_spec = importlib.util.spec_from_file_location(
    "audit_exclusions", Path(__file__).with_name("audit-exclusions.py")
)
_audit_exclusions = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_audit_exclusions)
analyze_exclusions = _audit_exclusions.analyze

ROOT = Path(__file__).resolve().parents[1]
PATH_RE = re.compile(
    r"(?<![\w.-])(?:[\w.-]+/)*[\w][\w.-]*\.(?:py|json|jsonl|md|tsv|bas|ps1|xlsm|txt|mbt|csv)"
)
SHA_RE = re.compile(
    r"(?<![0-9A-Za-z])(?=[0-9a-fA-F]*[a-fA-F])([0-9a-fA-F]{8,64})(?![0-9A-Za-z])"
)
SUPERSEDED_RE = re.compile(
    r"<!--\s*provenance-superseded\s+(\{.*?\})\s*-->", re.DOTALL
)


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def _resolve(root: Path, name: str):
    candidates = [root / name, root / "corpus" / name, root / "corpus/probes" / name,
                  root / "corpus/cases" / name]
    return next((candidate for candidate in candidates if candidate.is_file()), None)


def _expand_name(name: str):
    match = re.fullmatch(r"(.+?)(\d+)\.\.(\d+)(\.results\.json)", name)
    if match:
        prefix, first, last, suffix = match.groups()
        return [f"{prefix}{number}{suffix}" for number in range(int(first), int(last) + 1)]
    match = re.fullmatch(r"(.+?)(\d+)/(\d+)/(\d+)(\.results\.json)", name)
    if match:
        prefix, first, last, _step, suffix = match.groups()
        return [f"{prefix}{number}{suffix}" for number in range(int(first), int(last) + 1)]
    return [name]


def _provenance_hashes(root: Path, provenance: Path):
    superseded = set()
    if provenance.exists():
        for raw in SUPERSEDED_RE.findall(provenance.read_text(encoding="utf-8")):
            try:
                record = json.loads(raw)
            except json.JSONDecodeError:
                continue
            if isinstance(record.get("path"), str) and isinstance(record.get("sha256"), str):
                superseded.add((record["path"], record["sha256"].lower()))
    registrations = []
    if not provenance.exists():
        return registrations, superseded
    for line_number, line in enumerate(provenance.read_text(encoding="utf-8").splitlines(), 1):
        paths = [(match.start(), match.group(0)) for match in PATH_RE.finditer(line)]
        if not paths:
            continue
        for match in SHA_RE.finditer(line):
            expected = match.group(1).lower()
            preceding = [entry for entry in paths if entry[0] < match.start()]
            if not preceding or match.start() - preceding[-1][0] > 500:
                continue
            name = preceding[-1][1]
            if "superseded" in line.lower() or any((name, expected) == entry for entry in superseded):
                continue
            registrations.append((line_number, name, expected))
    registry_path = root / "corpus/PROVENANCE-REGISTRY.json"
    if registry_path.exists():
        registry = json.loads(registry_path.read_text(encoding="utf-8-sig"))
        for name, expected in registry.get("current", {}).items():
            registrations.append((0, name, expected.lower()))
        for record in registry.get("superseded", []):
            if isinstance(record.get("path"), str) and isinstance(record.get("sha256"), str):
                superseded.add((record["path"], record["sha256"].lower()))
        registrations = [entry for entry in registrations if (entry[1], entry[2]) not in superseded]
    return registrations, superseded


def _summary_errors(root: Path, cases: Path, provenance: Path):
    errors = []
    checked = 0
    if not provenance.exists():
        return errors, checked
    text = provenance.read_text(encoding="utf-8")
    wave_pattern = re.compile(
        r"^\|\s*(W[1-6])[^|]*\|\s*([\d,]+)\s*\|\s*([\d,]+)\s*\|\s*([\d,]+)\s*\|\s*(.+?)\s*\|\s*$",
        re.MULTILINE,
    )
    for wave, _probes, _answers, expected_count, evidence in wave_pattern.findall(text):
        case_path = cases / f"{wave.lower()}.json"
        if not case_path.exists():
            errors.append(f"{case_path.name}: M10 summary file missing")
            continue
        checked += 1
        actual_count = len(json.loads(case_path.read_text(encoding="utf-8-sig"))["records"])
        if actual_count != int(expected_count.replace(",", "")):
            errors.append(f"{case_path.name}: M10 summary count {expected_count} != {actual_count}")
        for prefix, truncated in re.findall(r"(cases|spec|results|converter)\s+`([0-9a-fA-F]{8,64})…`", evidence):
            if prefix == "cases":
                target = case_path
            elif prefix == "spec":
                target = root / "corpus/probes" / f"{wave.lower()}.tsv"
            elif prefix == "results":
                target = root / "corpus/probes" / f"{wave.lower()}.results.json"
            else:
                target = root / "corpus/probes/wave_to_corpus.py"
            if not target.is_file():
                errors.append(f"{case_path.name}: M10 summary {prefix} target missing: {target.name}")
            elif not sha256(target).lower().startswith(truncated.lower()):
                errors.append(f"{case_path.name}: M10 summary {prefix} SHA prefix {truncated} mismatch")
        if not re.search(r"cases\s+`([0-9a-fA-F]{8,64})…`", evidence):
            errors.append(f"{case_path.name}: M10 summary missing truncated cases SHA")
    return errors, checked


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", type=Path)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    root = args.root.resolve()
    cases = root / "corpus/cases"
    probes = root / "corpus/probes"
    catalog_path = root / "corpus/spec/catalog.tsv"
    provenance_path = cases / "PROVENANCE.md"

    with catalog_path.open(encoding="utf-8-sig", newline="") as handle:
        catalog = list(csv.DictReader(handle, delimiter="\t"))
    registered = [row for row in catalog if row["official_status"] == "registered"]
    coverage = Counter()
    records_by_id = defaultdict(list)
    records_total = 0
    source_counts = Counter()
    for path in sorted(cases.glob("*.json")):
        if path.name.endswith(".disposition.json"):
            continue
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
    for meta_path in sorted(probes.glob("*.meta.json")):
        meta_count += 1
        meta = json.loads(meta_path.read_text(encoding="utf-8-sig"))
        generated_at = str(meta.get("generated_at_utc", meta.get("generated_date", "")))
        historical = meta.get("historical_reconstructed") is True and generated_at <= "2026-11-21"
        legacy_sequence = meta_path.name == "sequence.results.json.meta.json" and str(meta.get("excel_build")) == "20527"
        if str(meta.get("excel_build")) != "20625":
            if not (str(meta.get("excel_build")) == "20527" and (historical or legacy_sequence)):
                meta_errors.append(f"{meta_path.name}: build {meta.get('excel_build')}")
        elif str(meta.get("excel_file_version")) not in {"16.0.20625.20108", "16.0.20625.20142"}:
            meta_errors.append(f"{meta_path.name}: unsupported file version {meta.get('excel_file_version')}")
        if historical and str(meta.get("excel_file_version")) != "16.0.20527.20196":
            meta_errors.append(f"{meta_path.name}: reconstructed M9 fingerprint must be 16.0.20527.20196")
        if generated_at >= "2026-11-27" and str(meta.get("excel_file_version")) != "16.0.20625.20142":
            meta_errors.append(f"{meta_path.name}: post-ADR-0015 file version must be 16.0.20625.20142")
        result_name = meta_path.name.removesuffix(".meta.json")
        result_path = probes / result_name
        if not result_path.exists():
            meta_errors.append(f"{meta_path.name}: results file missing")
        elif meta.get("results_sha256") != sha256(result_path):
            meta_errors.append(f"{meta_path.name}: results SHA mismatch")
        spec_path = probes / Path(str(meta.get("spec_file", "")).replace("\\", "/")).name
        if not spec_path.exists():
            meta_errors.append(f"{meta_path.name}: spec file missing")
        elif meta.get("spec_sha256") != sha256(spec_path):
            meta_errors.append(f"{meta_path.name}: spec SHA mismatch")

    registrations, superseded = _provenance_hashes(root, provenance_path)
    provenance_errors = []
    provenance_hashes = 0
    recorded_names = set()
    for line_number, name, expected in registrations:
        expanded = _expand_name(name)
        found = False
        for expanded_name in expanded:
            recorded_names.add(expanded_name)
            path = _resolve(root, expanded_name)
            if path is None:
                provenance_errors.append(f"PROVENANCE.md:{line_number}: {expanded_name}: provenance target missing")
                continue
            found = True
            provenance_hashes += 1
            actual = sha256(path).lower()
            if len(expected) == 64:
                matches = actual == expected
            else:
                matches = actual.startswith(expected)
            if not matches:
                provenance_errors.append(f"PROVENANCE.md:{line_number}: {expanded_name}: SHA mismatch")
        if not found and len(expanded) == 1:
            continue

    recorded_basenames = {Path(name).name for name in recorded_names}
    for result_path in sorted(probes.glob("*.results.json")):
        meta_path = probes / (result_path.name + ".meta.json")
        if not meta_path.exists():
            provenance_errors.append(f"{result_path.name}: results sidecar missing")
        if result_path.name not in recorded_basenames:
            provenance_errors.append(f"{result_path.name}: results missing from PROVENANCE")
        if meta_path.exists() and meta_path.name not in recorded_basenames:
            provenance_errors.append(f"{meta_path.name}: sidecar missing from PROVENANCE")

    summary_errors, summary_checked = _summary_errors(root, cases, provenance_path)
    recorded_basenames = {Path(name).name for name in recorded_names}
    for evidence_path in sorted(probes.glob("w1ttest*.json")):
        if evidence_path.name not in recorded_basenames:
            provenance_errors.append(f"{evidence_path.name}: T.TEST evidence missing from PROVENANCE")

    exclusions = analyze_exclusions(root)
    report = {
        "catalog": {
            "candidates": len(catalog),
            "registered": len(registered),
            "unregistered": len(catalog) - len(registered),
            "implemented": sum(row["implemented"] == "yes" for row in registered),
            "degraded": sum(row["classification"] == "degraded" for row in registered),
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
            "superseded_hashes": len(superseded),
            "hash_errors": provenance_errors,
            "m10_summary_rows_checked": summary_checked,
            "m10_summary_errors": summary_errors,
        },
        "exclusions": {
            "summary": exclusions["summary"],
            "errors": exclusions["errors"],
            "red_flags": exclusions["red_flags"],
            "unaccounted_probe_ids": exclusions["unaccounted_probe_ids"],
        },
    }
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(text, encoding="utf-8")
    print(text, end="")
    failed = (gaps or duplicate_ids or meta_errors or provenance_errors or summary_errors
              or exclusions["errors"] or exclusions["red_flags"])
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
