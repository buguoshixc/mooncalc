#!/usr/bin/env python3
"""Audit denominator exclusions and require evidence for every skipped key."""
from __future__ import annotations

import argparse
import ast
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CASES = ROOT / "corpus/cases"
PROBES = ROOT / "corpus/probes"

ENGINE_MARKERS = (
    "guard", "engine", "contract", "indexing", "stack protection", "shape-dependent",
    "flattened indexing", "vectorization", "引擎", "保护", "契约", "索引", "护栏", "爆栈",
)
REJECTED_MARKERS = (
    "excel-rejected", "hresult", "拒绝", "拒录", "参数太少", "参数不足", "非法",
    "illegal defined name", "invalid input", "invalid probe",
)
NONSTATIONARY_MARKERS = (
    "non-stationary", "nonstationary", "not stable", "unstable", "transient",
    "environment-dependent", "random if branch", "conflicts with", "非稳态", "瞬态",
    "环境依赖", "不稳定", "随机分支",
)
EVIDENCE_RE = re.compile(
    r"(?:[\w.-]+\.results\.json(?:\.meta\.json)?|[\w.-]+\.tsv|PROVENANCE\.md|"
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
    return "unclassified", False


def _finding(code: str, kind: str, source: str, item: str, detail: str):
    return {"code": code, "kind": kind, "source": source, "item": item, "detail": detail}


def _hardcoded_skip_issues(tree: ast.Module, source: str):
    issues = []
    for node in ast.walk(tree):
        if not isinstance(node, ast.If):
            continue
        body = "\n".join(ast.unparse(statement) for statement in node.body)
        if "skipped.append" not in body:
            continue
        test = ast.unparse(node.test)
        if any(marker in test + "\n" + body for marker in ("entered", "EXCLUDED", "property")):
            continue
        issues.append(_finding("F7", "error", source, "hardcoded-skip",
                               f"converter skip is not driven by entered=None or EXCLUDED: if {test}"))
    return issues


def _silent_filter_issues(tree: ast.Module, source: str):
    if not source.endswith("_to_corpus.py"):
        return []
    issues = []
    for node in ast.walk(tree):
        if not isinstance(node, ast.ListComp):
            continue
        for generator in node.generators:
            for condition in generator.ifs:
                text = ast.unparse(condition)
                if "not in" in text or "!=" in text:
                    issues.append(_finding("F7", "error", source, "silent-filter",
                                           f"converter silently filters records: if {text}"))
    return issues


def analyze():
    case_ids = set()
    record_counts = {}
    for path in sorted(CASES.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        record_counts[path.name] = len(data["records"])
        case_ids.update(record["id"] for record in data["records"])

    errors, red_flags, entries = [], [], []
    red_keys = set()
    skipped_ids = set()
    skipped_by_file = {}
    for path in sorted(CASES.glob("*.skipped.txt")):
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
            if red:
                if path.name.startswith("m34_"):
                    code = "F1"
                elif path.name.startswith("m16_"):
                    code = "F3"
                else:
                    code = "F7"
                red_flags.append(_finding(code, "red-flag", path.name, item, reason))
                red_keys.add((item, reason))
            duplicates = {candidate for candidate in case_ids
                          if candidate == item or candidate.endswith("-" + item)}
            if duplicates and category != "duplicate-id":
                errors.append(_finding("F7", "error", path.name, item,
                                       "id also present in cases: " + ", ".join(sorted(duplicates))))
        skipped_by_file[path.name.removesuffix(".skipped.txt")] = rows

    converter_exclusions = {}
    for path in sorted(PROBES.glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8-sig"), filename=str(path))
        errors.extend(_hardcoded_skip_issues(tree, path.name))
        errors.extend(_silent_filter_issues(tree, path.name))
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

    return {
        "summary": {
            "skipped_entries": sum(entry.get("converter") is not True for entry in entries),
            "converter_excluded_entries": sum(entry.get("converter") is True for entry in entries),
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
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--json", type=Path)
    args = parser.parse_args()
    report = analyze()
    text = json.dumps(report, ensure_ascii=False, indent=2) + "\n"
    if args.json:
        args.json.parent.mkdir(parents=True, exist_ok=True)
        args.json.write_text(text, encoding="utf-8")
    print(text, end="")
    return 1 if report["errors"] or report["red_flags"] else 0


if __name__ == "__main__":
    raise SystemExit(main())
