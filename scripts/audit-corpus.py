#!/usr/bin/env python3
"""Audit corpus coverage, provenance fingerprints, and denominator hygiene."""
from __future__ import annotations

import argparse
import csv
import hashlib
import importlib.util
import json
import math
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
FROZEN_MANIFEST_SHA256 = "ce97f173ddf0aeea0599892e797dc5fa79aa10074820ed99505f8cd12f08c743"
LOCALE_EVIDENCE_SHA256 = "ebf163e7e31d3d0e2fe4968a7c282a74bbc583b8db067ac6438a29fa9bb6e9dd"
GENERATOR_SHA256 = "7f88173ef3fd88164ac5fa38cdde613e4fedbb89482b6aadb7230a2c62d797cd"
ITER_VOLATILE_CLOCK_SHA256 = "3f733c72814eed528c53795634d54f71d269c56a12099276f4689c025f3d1844"
PROVENANCE_REGISTRY_SHA256 = "026821d305187e1f822b0607fb3b61061d7a4cb1931af97d531b23c129259c0c"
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


def _dispositioned_duplicate_ids(root : Path):
    authorized = set()
    for path in sorted((root / "corpus/dispositions").glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        for record in data.get("records", []):
            evidence = {Path(str(name)).name for name in record.get("evidence", [])}
            results = {name for name in evidence if name.endswith(".results.json")}
            if record.get("category") != "duplicate-id" or len(results) < 2:
                continue
            if not all((root / "corpus/probes" / name).is_file() for name in results):
                continue
            authorized.update(str(item) for item in record.get("case_ids", []))
    return authorized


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
            before = line[:match.start()]
            after = line[match.end():]
            delimited = before.count("`") % 2 == 1 and after.startswith("`")
            table_hash = "|" in line and bool(re.search(r"\|\s*`?[0-9a-fA-F]{8,64}`?\s*(?:\||$)", after))
            labelled = bool(re.search(r"(?:SHA[- ]?256|sha256|hash)\s*[:：]?\s*`?$", before, re.IGNORECASE))
            if not (delimited or table_hash or labelled):
                continue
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


def _probe_spec_rows(path: Path):
    rows = defaultdict(list)
    lines = path.read_text(encoding="utf-8-sig").splitlines()
    if not lines:
        return rows
    if lines[0].startswith("id\t") and "anchor\t" not in lines[0]:
        with path.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle, delimiter="\t"):
                if row.get("id"):
                    rows[row["id"]].append((row.get("formula", ""), row.get("grid", "")))
        return rows
    for line in lines:
        if not line or line.startswith("#"):
            continue
        parts = line.split("\t")
        if len(parts) == 2:
            rows[parts[0]].append((parts[1], ""))
        elif len(parts) >= 7:
            rows[parts[0]].append((parts[5], parts[6]))
    return rows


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
    source_errors = []
    registry_path = root / "src/engine/registry.mbt"
    runtime_arity_path = root / "corpus/spec/runtime-arity.tsv"
    if registry_path.is_file() and runtime_arity_path.is_file():
        registry_text = registry_path.read_text(encoding="utf-8")
        runtime = {name: (int(minimum), int(maximum)) for name, minimum, maximum in re.findall(
            r'"([A-Z0-9.]+)"\s*=>\s*Some\(\{\s*min:\s*(\d+),\s*max:\s*(\d+)', registry_text, re.DOTALL)}
        with runtime_arity_path.open(encoding="utf-8-sig", newline="") as handle:
            trusted = {row["function"]: (int(row["min_args"]), int(row["max_args"]))
                       for row in csv.DictReader(handle, delimiter="\t")}
        if runtime != trusted:
            source_errors.append("runtime registry arity does not match trusted runtime-arity.tsv")
    for path in sorted(cases.glob("*.json")):
        if path.name.endswith(".disposition.json"):
            continue
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        for record in data["records"]:
            records_total += 1
            source_counts[record.get("source", "?")] += 1
            if record.get("source") != "excel-desktop":
                source_errors.append(f"{path.name}:{record['id']}: non-authoritative source {record.get('source')!r}")
            calls = set(_audit_exclusions._formula_calls(record.get("formula", "")))
            tags = {str(tag).upper() for tag in record.get("tags", [])}
            financial = {"RATE", "IRR", "XIRR", "YIELD", "ODDFYIELD", "CUMIPMT", "CUMPRINC"}
            for tag in sorted(tags & financial):
                if _audit_exclusions._single_call_formula(record.get("formula", "")) != tag:
                    source_errors.append(f"{path.name}:{record['id']}: {tag} tolerance tag without result-dependent {tag} call")
            legacy_iteration_clock = path.relative_to(root).as_posix() == "corpus/cases/iter_volatile.json" and sha256(path) == ITER_VOLATILE_CLOCK_SHA256
            if "CLOCK" in tags and (record.get("now") is None or
                                   (not legacy_iteration_clock and not _audit_exclusions._clock_tag_valid(record))):
                source_errors.append(f"{path.name}:{record['id']}: clock tolerance tag without injected now and NOW/TODAY dependency")
            if record.get("property") is not None:
                names = {str(name).upper() for name in (record.get("grid") or {}).get("names", {})}
                if not _audit_exclusions._random_formula_eligible(record.get("formula", "")) or names & {"RAND", "RANDBETWEEN", "RANDARRAY"}:
                    source_errors.append(f"{path.name}:{record['id']}: random property lacks an unshadowed result-dependent random call")
            formula = record.get("formula", "").strip().upper()
            root_call = _audit_exclusions._single_call_formula(formula)
            if formula.startswith("=IM") and record.get("expected", {}).get("type") == "text" and (root_call is None or
                                               (root_call != "IMAGE" and root_call not in _audit_exclusions.COMPLEX_FUNCTIONS)):
                source_errors.append(f"{path.name}:{record['id']}: complex tolerance requires an approved top-level IM function call")
            iter = record.get("iter")
            if iter is not None:
                iterations = iter.get("max_iterations")
                change = iter.get("max_change")
                if isinstance(iterations, bool) or not isinstance(iterations, (int, float)) or not (1 <= iterations <= 32767) or int(iterations) != iterations:
                    source_errors.append(f"{path.name}:{record['id']}: iter.max_iterations must be an integer between 1 and 32767")
                if isinstance(change, bool) or not isinstance(change, (int, float)) or not math.isfinite(change) or change <= 0:
                    source_errors.append(f"{path.name}:{record['id']}: iter.max_change must be finite and positive")
            records_by_id[record["id"]].append(path.name)
            for row in registered:
                name = row["name"].upper()
                if name in calls:
                    coverage[name] += 1

    gaps = []
    for row in registered:
        name = row["name"]
        minimum = 1 if row["classification"] == "degraded" else 15
        if coverage[name.upper()] < minimum:
            gaps.append({"name": name, "count": coverage[name.upper()], "minimum": minimum})

    authorized_duplicates = _dispositioned_duplicate_ids(root)
    duplicate_ids = {key: paths for key, paths in records_by_id.items()
                     if len(paths) > 1 and key not in authorized_duplicates}
    freeze_errors = []
    generator_path = root / "corpus/excel/generate_corpus.bas"
    if generator_path.exists() and sha256(generator_path) != GENERATOR_SHA256:
        freeze_errors.append("corpus/excel/generate_corpus.bas: trusted generator hash mismatch")
    freeze_path = root / "corpus/FROZEN-OUTPUTS.json"
    if freeze_path.exists():
        if sha256(freeze_path) != FROZEN_MANIFEST_SHA256:
            freeze_errors.append("corpus/FROZEN-OUTPUTS.json: trusted manifest hash mismatch")
        freeze = json.loads(freeze_path.read_text(encoding="utf-8-sig"))
        declared = set(freeze.get("outputs", []))
        actual = {path.relative_to(root).as_posix() for path in cases.glob("*.json")}
        for name in sorted(actual - declared):
            freeze_errors.append(f"{name}: case file is absent from freeze manifest")
        for name in sorted(declared - actual):
            freeze_errors.append(f"{name}: frozen case file is missing")
        for name, expected in freeze.get("sha256", {}).items():
            path = root / name
            if not path.is_file():
                freeze_errors.append(f"{name}: frozen file missing")
            elif sha256(path).lower() != str(expected).lower():
                freeze_errors.append(f"{name}: frozen byte hash mismatch")
    else:
        freeze_errors.append("corpus/FROZEN-OUTPUTS.json: missing freeze manifest")
    meta_errors = []
    meta_count = 0
    locale_path = probes / "LOCALE-EVIDENCE.json"
    locale_evidence = json.loads(locale_path.read_text(encoding="utf-8-sig")) if locale_path.exists() else {}
    if locale_path.exists() and sha256(locale_path) != LOCALE_EVIDENCE_SHA256:
        meta_errors.append("LOCALE-EVIDENCE.json: trusted locale evidence hash mismatch")
    locale_batches = set(locale_evidence.get("batches", []))
    for meta_path in sorted(probes.glob("*.meta.json")):
        meta_count += 1
        meta = json.loads(meta_path.read_text(encoding="utf-8-sig"))
        generated_at = str(meta.get("generated_at_utc", meta.get("generated_date", "")))
        result_name = meta_path.name.removesuffix(".meta.json")
        if not re.match(r"^2026-\d{2}-\d{2}(?:T|$)", generated_at):
            meta_errors.append(f"{meta_path.name}: missing or malformed generation date")
        reconstructed_names = {"arrays.results.json", "probes.results.json", "probes2.results.json", "spill_ref.results.json"}
        historical = (meta.get("historical_reconstructed") is True
                      and result_name in reconstructed_names
                      and generated_at == "2026-11-21"
                      and "PROVENANCE" in str(meta.get("evidence", "")))
        if meta.get("historical_reconstructed") is True and not historical:
            meta_errors.append(f"{meta_path.name}: invalid historical reconstruction claim")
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
        ui_language = meta.get("excel_ui_language_id")
        if ui_language is not None and str(ui_language) != "2052":
            meta_errors.append(f"{meta_path.name}: UI language must be zh-CN (2052)")
        if str(meta.get("runner", "")).startswith("run_probes3.ps1 v5.2") and ui_language is None:
            meta_errors.append(f"{meta_path.name}: v5.2 sidecar missing UI language")
        if generated_at >= "2026-11-27" and ui_language is None and result_name not in locale_batches:
            meta_errors.append(f"{meta_path.name}: post-ADR-0015 sidecar lacks zh-CN evidence")
        locale_evidence = meta.get("locale_evidence")
        if locale_evidence:
            evidence_path = probes / str(locale_evidence)
            if not evidence_path.is_file() or '"2052"' not in evidence_path.read_text(encoding="utf-8-sig"):
                meta_errors.append(f"{meta_path.name}: locale evidence missing or not zh-CN")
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
        if result_path.is_file() and spec_path.is_file():
            spec_rows = _probe_spec_rows(spec_path)
            result_data = json.loads(result_path.read_text(encoding="utf-8-sig"))
            if isinstance(result_data, dict) and "id" in result_data:
                result_data = [result_data]
            elif isinstance(result_data, dict):
                result_data = result_data.get("results", result_data.get("records", []))
            result_counts = Counter(str(probe.get("id", "")) for probe in result_data)
            for probe in result_data:
                pid = str(probe.get("id", ""))
                formula = str(probe.get("formula", ""))
                setup = str(probe.get("setup", ""))
                candidates = spec_rows.get(pid, [])
                if not candidates:
                    if generated_at >= "2026-11-27":
                        meta_errors.append(f"{meta_path.name}: probe {pid} missing from spec TSV")
                    continue
                if len(candidates) != result_counts[pid]:
                    meta_errors.append(f"{meta_path.name}: probe {pid} spec row count {len(candidates)} != results count {result_counts[pid]}")
                    continue
                elif not any(spec_formula == formula and (not setup or spec_setup == setup)
                             for spec_formula, spec_setup in candidates):
                    meta_errors.append(f"{meta_path.name}: probe {pid} formula/setup differs from spec TSV")

    registrations, superseded = _provenance_hashes(root, provenance_path)
    provenance_errors = []
    registry_path = root / "corpus/PROVENANCE-REGISTRY.json"
    registry_data = json.loads(registry_path.read_text(encoding="utf-8-sig")) if registry_path.exists() else {}
    trusted_paths = set(registry_data.get("current", {}))
    if registry_path.exists() and sha256(registry_path) != PROVENANCE_REGISTRY_SHA256:
        provenance_errors.append("PROVENANCE-REGISTRY.json: trusted provenance registry hash mismatch")
    for path in sorted(probes.glob("*.results.json")) + sorted(probes.glob("*.meta.json")):
        if path.relative_to(root).as_posix() not in trusted_paths:
            provenance_errors.append(f"{path.name}: source is not a trusted provenance registry member")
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
            "source_errors": source_errors,
            "freeze_errors": freeze_errors,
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
    failed = (gaps or duplicate_ids or source_errors or freeze_errors or meta_errors or provenance_errors or summary_errors
              or exclusions["errors"] or exclusions["red_flags"])
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
