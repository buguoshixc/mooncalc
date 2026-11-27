#!/usr/bin/env python3
"""Audit denominator exclusions and reconcile every registered Excel probe."""
from __future__ import annotations

import argparse
import ast
import csv
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

ENGINE_MARKERS = (
    "guard", "engine", "contract", "indexing", "stack protection", "shape-dependent",
    "flattened indexing", "vectorization", "引擎", "保护", "契约", "索引", "护栏", "爆栈",
)
REJECTED_MARKERS = (
    "excel-rejected", "hresult", "拒绝", "拒录", "参数太少", "参数不足", "非法",
    "illegal defined name", "invalid input", "invalid probe", "duplicate defined name",
)
NONSTATIONARY_MARKERS = (
    "non-stationary", "nonstationary", "not stable", "unstable", "transient",
    "environment-dependent", "random if branch", "conflicts with", "非稳态", "瞬态",
    "环境依赖", "不稳定", "随机分支",
)
EVIDENCE_RE = re.compile(
    r"(?:[\w.-]+\.results\.json(?:\.meta\.json)?|[\w.-]+\.json|[\w.-]+\.tsv|PROVENANCE\.md|"
    r"ADR\s*\d{4}|docs/adr/\d{4}[\w.-]*\.md)", re.IGNORECASE,
)


def _value(node: ast.AST, env: dict[str, str]):
    if isinstance(node, ast.Name) and node.id in env:
        return env[node.id]
    if isinstance(node, ast.JoinedStr):
        return "".join(str(_value(value, env)) for value in node.values)
    if isinstance(node, ast.FormattedValue):
        value = _value(node.value, env)
        if node.format_spec is not None:
            return format(value, _value(node.format_spec, env))
        return value
    return ast.literal_eval(node)


def _dict_value(node: ast.AST, env: dict[str, str]):
    if isinstance(node, ast.Dict):
        result = {}
        for key_node, value_node in zip(node.keys, node.values):
            if key_node is None:
                result.update(_dict_value(value_node, env))
                continue
            key = _value(key_node, env)
            if not isinstance(key, str):
                raise ValueError("non-string exclusion id")
            result[key] = _value(value_node, env)
        return result
    if isinstance(node, ast.DictComp) and len(node.generators) == 1:
        generator = node.generators[0]
        if not isinstance(generator.target, ast.Name) or generator.ifs:
            raise ValueError("unsupported EXCLUDED comprehension")
        values = _value(generator.iter, env)
        result = {}
        for value in values:
            local = dict(env)
            local[generator.target.id] = value
            result[_value(node.key, local)] = _value(node.value, local)
        return result
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "dict":
        result = {}
        for keyword in node.keywords:
            if keyword.arg is not None:
                result[keyword.arg] = _value(keyword.value, env)
            else:
                result.update(_dict_value(keyword.value, env))
        return result
    raise ValueError("unsupported EXCLUDED expression")


def _excluded_assignment(tree: ast.Module):
    env = {}
    for node in tree.body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            try:
                env[node.targets[0].id] = ast.literal_eval(node.value)
            except (ValueError, TypeError):
                pass
    for node in tree.body:
        if not isinstance(node, (ast.Assign, ast.AnnAssign)):
            continue
        targets = node.targets if isinstance(node, ast.Assign) else [node.target]
        if any(isinstance(target, ast.Name) and target.id == "EXCLUDED" for target in targets):
            return _dict_value(node.value, env)
    return {}


def _converter_outputs(tree: ast.Module, source: str):
    if source == "wave_to_corpus":
        return {f"w{i}" for i in range(1, 7)}
    outputs = set()
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and isinstance(node.value, str):
            match = re.fullmatch(r"(?:corpus/)?cases/([\w.-]+)\.json", node.value)
            if match:
                outputs.add(match.group(1))
            if node.value.endswith(".skipped.txt"):
                stem = node.value.removesuffix(".skipped.txt").rsplit("/", 1)[-1]
                if stem:
                    outputs.add(stem)
        if not isinstance(node, ast.Call) or not isinstance(node.func, ast.Name):
            continue
        if node.func.id != "convert" or not node.args:
            continue
        if not isinstance(node.args[0], ast.Constant) or not isinstance(node.args[0].value, str):
            continue
        output = node.args[0].value
        if len(node.args) > 1 and isinstance(node.args[1], ast.Constant) and isinstance(node.args[1].value, str):
            output = node.args[1].value
        outputs.add(output)
    if outputs:
        return outputs
    for node in ast.walk(tree):
        if isinstance(node, ast.Constant) and isinstance(node.value, str):
            match = re.fullmatch(r"(?:corpus/)?cases/([\w.-]+)\.skipped\.txt", node.value)
            if match:
                outputs.add(match.group(1))
    return outputs


def classify(reason: str):
    lowered = reason.lower()
    if any(marker in lowered for marker in ENGINE_MARKERS):
        return "engine-limitation", True
    if any(marker in lowered for marker in REJECTED_MARKERS):
        return "excel-rejected", False
    if any(marker in lowered for marker in NONSTATIONARY_MARKERS):
        if EVIDENCE_RE.search(reason):
            return "non-stationary", False
        return "non-stationary-missing-evidence", False
    if "duplicate" in lowered or "重号" in reason or "重复" in reason:
        return "duplicate-id", False
    if any(marker in lowered for marker in ("documented-divergence", "documented-gap")):
        return "documented-divergence", False
    if "covered-elsewhere" in lowered:
        return "covered-elsewhere", False
    if "clarification" in lowered:
        return "clarification", False
    return "unclassified", False


def _finding(code: str, kind: str, source: str, item: str, detail: str):
    return {"code": code, "kind": kind, "source": source, "item": item, "detail": detail}


def _parent_map(tree: ast.AST):
    return {child: parent for parent in ast.walk(tree) for child in ast.iter_child_nodes(parent)}


def _guarded_discard(node: ast.AST, parents: dict[ast.AST, ast.AST]):
    current = node
    tests = []
    while current in parents:
        current = parents[current]
        if isinstance(current, ast.If):
            tests.append(ast.unparse(current.test))
            if any("skipped.append" in ast.unparse(statement) or "dispositions.append" in ast.unparse(statement)
                   for statement in current.body):
                return True
        if isinstance(current, (ast.For, ast.While, ast.AsyncFor, ast.FunctionDef, ast.AsyncFunctionDef)):
            break
    return any("entered" in test or "EXCLUDED" in test for test in tests)


def _in_record_loop(node: ast.AST, parents: dict[ast.AST, ast.AST]):
    current = parents.get(node)
    while current is not None:
        if isinstance(current, (ast.For, ast.While, ast.AsyncFor)):
            iterator = ast.unparse(current.iter)
            if re.search(r"(?:data|probes|results|json\.load)", iterator, re.IGNORECASE) \
                    and not re.search(r"(?:split_setup|SETUP_SPLIT|filter\(None)", iterator):
                return True
            return False
        if isinstance(current, (ast.FunctionDef, ast.AsyncFunctionDef)):
            return False
        current = parents.get(current)
    return False


def _frozen_output_issues(tree: ast.Module, source: str, root: Path):
    if not source.endswith("_to_corpus.py"):
        return []
    has_empty_excluded = any(
        isinstance(node, ast.Assign)
        and any(isinstance(target, ast.Name) and target.id == "EXCLUDED" for target in node.targets)
        and isinstance(node.value, ast.Dict) and not node.value.keys
        for node in tree.body
    )
    default_cases = any(
        isinstance(node, ast.Assign)
        and any(isinstance(target, ast.Name) and target.id == "CASES" for target in node.targets)
        and "corpus/cases" in ast.unparse(node.value)
        for node in tree.body
    )
    frozen_path = root / "corpus/FROZEN-OUTPUTS.json"
    frozen_outputs = set(json.loads(frozen_path.read_text(encoding="utf-8-sig")).get("outputs", [])) if frozen_path.exists() else set()
    if not has_empty_excluded or not default_cases or not frozen_outputs:
        return []
    issues = []
    for node in ast.walk(tree):
        if not (isinstance(node, ast.Call) and isinstance(node.func, ast.Name)
                and node.func.id == "convert" and node.args
                and isinstance(node.args[0], ast.Constant) and isinstance(node.args[0].value, str)):
            continue
        name = node.args[0].value
        if f"corpus/cases/{name}.json" in frozen_outputs:
            issues.append(_finding("F8", "error", source, name,
                                   "converter with empty EXCLUDED defaults to a frozen cases output"))
    return issues


def _discard_issues(tree: ast.Module, source: str):
    if not source.endswith("_to_corpus.py") and source not in {
        "randomize_w3.py", "wave_to_corpus.py", "host_to_corpus.py",
    }:
        return []
    parents = _parent_map(tree)
    issues = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.Continue, ast.Return)):
            if _in_record_loop(node, parents) and not _guarded_discard(node, parents):
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"unaccounted converter discard: {ast.unparse(node)}"))
        elif isinstance(node, ast.If):
            if not _in_record_loop(node, parents):
                continue
            body = "\n".join(ast.unparse(statement) for statement in node.body)
            if "skipped.append" not in body and not any(isinstance(statement, (ast.Continue, ast.Return))
                                                         for statement in node.body):
                continue
            test = ast.unparse(node.test)
            if any(marker in test + "\n" + body for marker in ("entered", "EXCLUDED")):
                continue
            if re.search(r"\bin\s+[A-Za-z_]\w*", test):
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"converter whitelist/renamed exclusion controls skip: if {test}"))
        elif isinstance(node, ast.ListComp):
            for generator in node.generators:
                for condition in generator.ifs:
                    text = ast.unparse(condition)
                    if ("not in" in text or "!=" in text or re.search(r"\bin\s+[A-Za-z_]\w*", text)) \
                            and "entered" not in text and "EXCLUDED" not in text:
                        issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                               f"converter silently filters records: if {text}"))
        elif isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "filter":
            if len(node.args) < 2 or (isinstance(node.args[0], ast.Constant) and node.args[0].value is None):
                continue
            predicate = ast.unparse(node.args[0])
            if "entered" not in predicate and "EXCLUDED" not in predicate:
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"converter filter can discard records: {predicate}"))
        elif isinstance(node, ast.Subscript) and isinstance(node.slice, ast.Slice):
            text = ast.unparse(node.value)
            if re.fullmatch(r"(?:data|records|probes|items|rows)(?:\[[^]]+\])?", text):
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"converter slice can discard records: {ast.unparse(node)}"))
    return issues


def _resolve_evidence(root: Path, token: str):
    normalized = token.replace("\\", "/")
    if normalized.upper() == "PROVENANCE.MD":
        return root / "corpus/cases/PROVENANCE.md"
    adr = re.fullmatch(r"ADR\s*(\d{4})", normalized, re.IGNORECASE)
    if adr:
        return next((root / "docs/adr").glob(adr.group(1) + "*.md"), None)
    candidates = [root / normalized, root / "corpus/probes" / normalized,
                  root / "corpus/cases" / normalized, root / normalized.removeprefix("probes/")]
    return next((path for path in candidates if path.is_file()), None)


def _evidence_valid(root: Path, reason: str, item: str):
    for token in EVIDENCE_RE.findall(reason):
        path = _resolve_evidence(root, token)
        if path is None:
            continue
        text = path.read_text(encoding="utf-8-sig", errors="replace")
        if item in text:
            return True
        if path.name.endswith(".results.json"):
            try:
                records = _result_records(json.loads(text))
            except json.JSONDecodeError:
                records = []
            if any(item == str(record.get("id", "")) or item.endswith("-" + str(record.get("id", "")))
                   for record in records):
                return True
        if path.name.lower().startswith("adr "):
            continue
        if path.parent.name == "adr":
            terms = [term for term in re.split(r"[-_]", item.lower()) if len(term) >= 4 and not term.isdigit()]
            markers = [marker for marker in NONSTATIONARY_MARKERS if marker in text.lower()]
            if terms and markers and any(re.search(rf"\b{re.escape(term)}\b", text, re.IGNORECASE) for term in terms):
                return True
        if "property" in reason.lower() and ("random-range" in text or '"property"' in text):
            return True
    return False


def _result_records(data):
    if isinstance(data, list):
        return data
    if isinstance(data, dict) and "id" in data:
        return [data]
    if isinstance(data, dict):
        return data.get("results", data.get("records", []))
    return []


def _expand_result_name(name: str):
    match = re.fullmatch(r"(.+?)(\d+)\.\.(\d+)(\.results\.json)", name)
    if match:
        prefix, first, last, suffix = match.groups()
        return [f"{prefix}{number}{suffix}" for number in range(int(first), int(last) + 1)]
    match = re.fullmatch(r"(.+?)(\d+)/(\d+)/(\d+)(\.results\.json)", name)
    if match:
        prefix, first, last, _step, suffix = match.groups()
        return [f"{prefix}{number}{suffix}" for number in range(int(first), int(last) + 1)]
    return [name]


def _load_results(probes: Path):
    runs = defaultdict(list)
    for path in sorted(probes.glob("*.results.json")):
        data = _result_records(json.loads(path.read_text(encoding="utf-8-sig")))
        for probe in data:
            runs[str(probe.get("id", ""))].append({
                "source": path.name, "entered": probe.get("entered"),
                "value": probe.get("value"), "mode": probe.get("mode"),
            })
    return runs


def _load_spec_ids(root: Path):
    result = defaultdict(list)
    for path in sorted((root / "corpus/spec").glob("*.tsv")):
        with path.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle, delimiter="\t"):
                if row.get("id"):
                    result[row["id"]].append(path.name)
    return result


def _load_dispositions(root: Path):
    records = []
    for path in sorted((root / "corpus/dispositions").glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        records.extend((path.name, record) for record in data.get("records", []))
    return records


def analyze(root: Path | None = None):
    root = (root or ROOT).resolve()
    cases = root / "corpus/cases"
    probes = root / "corpus/probes"
    case_ids = set()
    case_records = []
    record_counts = {}
    for path in sorted(cases.glob("*.json")):
        if path.name.endswith(".disposition.json"):
            continue
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        record_counts[path.name] = len(data["records"])
        case_ids.update(record["id"] for record in data["records"])
        case_records.extend((record["id"], record.get("formula", "")) for record in data["records"])

    errors, red_flags, entries = [], [], []
    valid_accounted = set()
    red_keys = set()
    skipped_ids = set()
    skipped_by_file = {}
    probe_runs = _load_results(probes)
    spec_ids = _load_spec_ids(root)
    provenance = (cases / "PROVENANCE.md").read_text(encoding="utf-8") if (cases / "PROVENANCE.md").exists() else ""
    registry_path = root / "corpus/PROVENANCE-REGISTRY.json"
    if registry_path.exists():
        provenance += "\n" + "\n".join(json.loads(registry_path.read_text(encoding="utf-8-sig")).get("current", {}))

    def matches_case(item, formula=None):
        matches = set()
        for case_id, case_formula in case_records:
            id_match = case_id == item or case_id.endswith("-" + item) or f"-{item}-" in case_id
            if id_match and (formula is None or case_formula == formula):
                matches.add(case_id)
        return matches

    def validate_reason(source, item, reason, category, line):
        if category == "excel-rejected":
            runs = probe_runs.get(item, [])
            if runs:
                if any(run["entered"] is not None for run in runs):
                    errors.append(_finding("F1", "error", source, item,
                                           "excel-rejected conflicts with entered≠None: " +
                                           ", ".join(run["source"] for run in runs if run["entered"] is not None)))
                else:
                    valid_accounted.add(item)
            elif item in spec_ids:
                valid_accounted.add(item)
            else:
                errors.append(_finding("F1", "error", source, item,
                                       "excel-rejected has no probe results or registered spec row"))
        elif category == "non-stationary":
            if _evidence_valid(root, reason, item):
                valid_accounted.add(item)
            else:
                errors.append(_finding("F2", "error", source, item,
                                       "non-stationary evidence is missing or does not contain the id"))
        elif category == "duplicate-id":
            if matches_case(item):
                valid_accounted.add(item)
            else:
                errors.append(_finding("F7", "error", source, item,
                                       "duplicate-id has no corresponding case record"))
        elif category in {"documented-divergence", "covered-elsewhere", "clarification"}:
            if _evidence_valid(root, reason, item):
                valid_accounted.add(item)
            else:
                errors.append(_finding("F7", "error", source, item,
                                       f"{category} evidence is missing or does not contain the id"))

    for path in sorted(cases.glob("*.skipped.txt")):
        rows = []
        for line_number, raw in enumerate(path.read_text(encoding="utf-8-sig").splitlines(), 1):
            if not raw.strip():
                continue
            parts = raw.split("\t", 1)
            item = parts[0].strip()
            reason = parts[1].strip() if len(parts) == 2 else ""
            category, red = classify(reason) if reason else ("missing-reason", False)
            entry = {"file": path.name, "line": line_number, "id": item,
                     "reason": reason, "category": category}
            entries.append(entry)
            rows.append((item, reason))
            if not item:
                errors.append(_finding("F7", "error", path.name, str(line_number), "empty exclusion id"))
            if item in skipped_ids:
                errors.append(_finding("F7", "error", path.name, item, "duplicate id in skipped files"))
            skipped_ids.add(item)
            if not reason:
                errors.append(_finding("F7", "error", path.name, item, "missing exclusion reason"))
            elif category in ("unclassified", "non-stationary-missing-evidence"):
                code = "F6" if path.name in ("w3.skipped.txt", "host-offline.skipped.txt") else "F7"
                errors.append(_finding(code, "error", path.name, item, f"{category}: {reason}"))
            else:
                validate_reason(path.name, item, reason, category, line_number)
            if red:
                code = "F1" if path.name.startswith("m34_") else "F3" if path.name.startswith("m16_") else "F7"
                red_flags.append(_finding(code, "red-flag", path.name, item, reason))
                red_keys.add((item, reason))
            duplicates = matches_case(item)
            if duplicates and category != "duplicate-id":
                errors.append(_finding("F7", "error", path.name, item,
                                       "id also present in cases: " + ", ".join(sorted(duplicates))))
        skipped_by_file[path.name.removesuffix(".skipped.txt")] = rows

    disposition_ids = set()
    for source, record in _load_dispositions(root):
        item = str(record.get("id", ""))
        reason = str(record.get("reason", ""))
        category = str(record.get("category", ""))
        evidence = record.get("evidence", [])
        valid = bool(item and reason and category in {
            "non-stationary", "duplicate-id", "clarification", "stability-repeat", "covered-elsewhere",
            "excel-rejected",
        })
        if category == "excel-rejected":
            runs = probe_runs.get(item, [])
            valid = valid and bool(runs) and all(run["entered"] is None for run in runs)
        elif category in {"non-stationary", "clarification", "stability-repeat"}:
            valid = valid and bool(evidence) and all(
                _resolve_evidence(root, str(token)) is not None and item in _resolve_evidence(root, str(token)).read_text(
                    encoding="utf-8-sig", errors="replace") for token in evidence
            )
        elif category == "duplicate-id":
            valid = valid and bool(matches_case(item))
        elif category == "covered-elsewhere":
            targets = record.get("case_ids", [])
            valid = valid and bool(targets) and all(target in case_ids for target in targets)
        record_source = str(record.get("source", source))
        if (record_source, item) in disposition_ids:
            errors.append(_finding("F10", "error", source, item, "duplicate probe disposition id"))
        disposition_ids.add((record_source, item))
        entries.append({"file": source, "line": 0, "id": item, "reason": reason,
                        "category": category, "disposition": True})
        if valid:
            valid_accounted.add(item)
        else:
            errors.append(_finding("F10", "error", source, item,
                                   f"invalid {category or 'missing-category'} disposition"))

    converter_exclusions = {}
    for path in sorted(probes.glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8-sig"), filename=str(path))
        errors.extend(_discard_issues(tree, path.name))
        errors.extend(_frozen_output_issues(tree, path.name, root))
        try:
            excluded = _excluded_assignment(tree)
        except ValueError as error:
            errors.append(_finding("F7", "error", path.name, "EXCLUDED", f"cannot audit dictionary: {error}"))
            continue
        if not excluded:
            continue
        outputs = sorted(_converter_outputs(tree, path.stem))
        converter_exclusions[path.name] = {"count": len(excluded), "outputs": outputs, "ids": sorted(excluded)}
        for item, reason in excluded.items():
            category, red = classify(reason)
            entries.append({"file": path.name, "line": 0, "id": item,
                            "reason": reason, "category": category, "converter": True})
            if red:
                if (item, reason) not in red_keys:
                    code = "F1" if path.name == "m34_to_corpus.py" else "F3" if path.name == "m16_to_corpus.py" else "F7"
                    red_flags.append(_finding(code, "red-flag", path.name, item, reason))
                    red_keys.add((item, reason))
            elif category in ("unclassified", "non-stationary-missing-evidence"):
                code = "F6" if path.name in ("randomize_w3.py", "host_to_corpus.py") else "F7"
                errors.append(_finding(code, "error", path.name, item, f"{category}: {reason}"))
            else:
                validate_reason(path.name, item, reason, category, 0)
            matches = []
            for output in outputs:
                rows = skipped_by_file.get(output, [])
                match = next((row for row in rows if row[0] == item), None)
                if match is not None:
                    matches.append((output, match))
            if not outputs or not matches:
                errors.append(_finding("F7", "error", path.name, item,
                                       "EXCLUDED has no corresponding skipped.txt entry"))
            for output, match in matches:
                if match[1] != reason:
                    code = "F6" if path.name == "randomize_w3.py" else "F7"
                    errors.append(_finding(code, "error", path.name, item,
                                           f"reason differs from {output}.skipped.txt"))

    registered_results = set()
    for token in re.findall(r"(?:[\w.-]+/)*[\w.-]+\.results\.json", provenance):
        registered_results.update(Path(name).name for name in _expand_result_name(token))
    if re.search(r"^\|\s*W[1-6]", provenance, re.MULTILINE):
        registered_results.update(f"w{number}.results.json" for number in range(1, 7))
    missing = []
    for result_name in sorted(registered_results):
        result_path = probes / result_name
        if not result_path.exists():
            errors.append(_finding("F10", "error", result_name, "registered-results",
                                   "registered results file is missing"))
            continue
        data = _result_records(json.loads(result_path.read_text(encoding="utf-8-sig")))
        for probe in data:
            if probe.get("entered") is None:
                continue
            item = str(probe.get("id", ""))
            if matches_case(item, probe.get("formula", "")) or any(accounted == item or accounted.endswith("-" + item)
                                                                    for accounted in valid_accounted):
                continue
            missing.append(item)
            errors.append(_finding("F10", "error", result_name, item,
                                   "entered≠None probe is neither a case nor a valid disposition"))

    return {
        "summary": {
            "skipped_entries": sum(entry.get("converter") is not True and entry.get("disposition") is not True
                                   for entry in entries),
            "converter_excluded_entries": sum(entry.get("converter") is True for entry in entries),
            "disposition_entries": sum(entry.get("disposition") is True for entry in entries),
            "registered_results": len(registered_results),
            "unaccounted_probes": len(missing),
            "errors": len(errors),
            "red_flags": len(red_flags),
            "findings": dict(sorted(Counter(item["code"] for item in errors + red_flags).items())),
            "categories": dict(sorted(Counter(entry["category"] for entry in entries).items())),
        },
        "errors": errors,
        "red_flags": red_flags,
        "entries": entries,
        "converters": converter_exclusions,
        "case_record_counts": record_counts,
        "unaccounted_probe_ids": sorted(set(missing)),
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", type=Path)
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    report = analyze(args.root)
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(text, encoding="utf-8")
    print(text, end="")
    return 1 if report["errors"] or report["red_flags"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
