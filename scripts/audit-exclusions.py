#!/usr/bin/env python3
"""Audit denominator exclusions and reconcile every registered Excel probe."""
from __future__ import annotations

import argparse
import ast
import csv
import hashlib
import importlib.util
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FROZEN_MANIFEST_SHA256 = "ce97f173ddf0aeea0599892e797dc5fa79aa10074820ed99505f8cd12f08c743"
SPEC_MANIFEST_SHA256 = "8e49e2a542a00422840170cdf466ba028bd74a2118bb698b21ffa2dacd16df16"
PROVENANCE_REGISTRY_SHA256 = "00505dda48955d0e03fa278cd52c9beab72d6ddfb64cd69c440f197c7e091a47"
POLICY_SCOPES_SHA256 = "4119e944c8d0eaf01e1dafeb4c54a1dc6ac99164258cafd2bc8f7ce4439deafe"

COMPLEX_FUNCTIONS = {
    "IMABS", "IMAGINARY", "IMARGUMENT", "IMCONJUGATE", "IMCOS", "IMCOSH", "IMCOT",
    "IMCSC", "IMCSCH", "IMDIV", "IMEXP", "IMLN", "IMLOG10", "IMLOG2", "IMPOWER",
    "IMPRODUCT", "IMREAL", "IMSEC", "IMSECH", "IMSIN", "IMSINH", "IMSQRT", "IMSUB",
    "IMSUM", "IMTAN",
}

VALUE_PROJECTIONS = {
    "TYPE", "ERROR.TYPE", "ISBLANK", "ISNUMBER", "ISTEXT", "ISNONTEXT", "ISLOGICAL",
    "ISERROR", "ISERR", "ISNA", "ISREF", "ISFORMULA", "ISARRAY",
    "COUNT", "COUNTA", "COUNTBLANK", "ROWS", "COLUMNS", "T", "ISOMITTED",
}

ENGINE_MARKERS = (
    "guard", "engine", "contract", "indexing", "stack protection", "shape-dependent",
    "flattened indexing", "vectorization", "引擎", "保护", "契约", "索引", "护栏", "爆栈",
)
REJECTED_MARKERS = (
    "excel-rejected", "hresult", "拒绝", "拒录", "参数太少", "参数不足", "非法",
    "illegal defined name", "invalid input", "invalid probe", "spec-rejected",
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


def _excluded_mutation_issues(tree: ast.Module, source: str):
    aliases = {"EXCLUDED"}
    for node in tree.body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            if isinstance(node.value, ast.Name) and node.value.id in aliases:
                aliases.add(node.targets[0].id)
    issues = []
    for node in ast.walk(tree):
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "exec":
            issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                   "exec can mutate EXCLUDED and cannot be audited statically"))
        if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) \
                and node.func.attr == "update" and isinstance(node.func.value, ast.Call) \
                and isinstance(node.func.value.func, ast.Name) and node.func.value.func.id == "globals":
            issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                   "globals().update can mutate EXCLUDED"))
        if not (isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute)
                and node.func.attr in {"update", "setdefault", "__setitem__", "pop", "popitem", "clear"}):
            continue
        owner = node.func.value
        name = owner.id if isinstance(owner, ast.Name) else owner.attr if isinstance(owner, ast.Attribute) else ""
        if name in aliases:
            issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                   "dynamic EXCLUDED mutation cannot be audited statically"))
    for node in ast.walk(tree):
        if isinstance(node, ast.AugAssign) and isinstance(node.target, ast.Name) and node.target.id in aliases:
            issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                   "dynamic EXCLUDED mutation cannot be audited statically"))
    return issues


def _conditional_excluded_issues(tree: ast.Module, source: str):
    issues = []
    for node in ast.walk(tree):
        if node in tree.body:
            continue
        targets = []
        if isinstance(node, ast.Assign):
            targets = node.targets
        elif isinstance(node, ast.AnnAssign):
            targets = [node.target]
        if any(isinstance(target, ast.Name) and target.id == "EXCLUDED" for target in targets):
            issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                   "conditional or helper EXCLUDED assignment cannot be audited statically"))
        if isinstance(node, ast.Assign):
            for target in node.targets:
                if isinstance(target, ast.Subscript) and isinstance(target.value, ast.Name) \
                        and target.value.id == "EXCLUDED":
                    issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                           "EXCLUDED subscript mutation cannot be audited statically"))
                if isinstance(target, ast.Subscript) and isinstance(target.value, ast.Call) \
                        and isinstance(target.value.func, ast.Name) and target.value.func.id == "globals" \
                        and isinstance(target.slice, ast.Constant) and target.slice.value == "EXCLUDED":
                    issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                           "globals() EXCLUDED mutation cannot be audited statically"))
    return issues


def _converter_outputs(tree: ast.Module, source: str):
    if source == "wave_to_corpus":
        return {f"w{i}" for i in range(1, 7)}
    outputs = set()
    for node in tree.body:
        if isinstance(node, ast.Assign) and len(node.targets) == 1 and isinstance(node.targets[0], ast.Name):
            if node.targets[0].id in {"OUTPUTS", "OUTPUT_NAMES"}:
                try:
                    outputs.update(ast.literal_eval(node.value))
                except (ValueError, TypeError):
                    pass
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
    if any(marker in lowered for marker in REJECTED_MARKERS):
        return "excel-rejected", False
    if any(marker in lowered for marker in ENGINE_MARKERS):
        return "engine-limitation", True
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
            tests.append(current.test)
            if any("skipped.append" in ast.unparse(statement) or "dispositions.append" in ast.unparse(statement)
                   for statement in current.body):
                return True
        if isinstance(current, (ast.For, ast.While, ast.AsyncFor, ast.FunctionDef, ast.AsyncFunctionDef)):
            break
    return any(_entered_test_polarity(test) == "missing" for test in tests)


def _record_aliases(tree : ast.AST):
    aliases = {"data", "probes", "results", "records", "rows", "items"}
    changed = True
    while changed:
        changed = False
        for node in ast.walk(tree):
            if not isinstance(node, ast.Assign):
                continue
            value = node.value
            sourced = _raw_record_stream(value) or (isinstance(value, ast.Name) and value.id in aliases)
            if isinstance(value, ast.Call) and isinstance(value.func, ast.Name) and value.func.id in {"list", "tuple"} \
                    and value.args:
                sourced = sourced or _raw_record_stream(value.args[0]) or (
                    isinstance(value.args[0], ast.Name) and value.args[0].id in aliases)
            if sourced:
                for target in node.targets:
                    if isinstance(target, ast.Name) and target.id not in aliases:
                        aliases.add(target.id)
                        changed = True
    return aliases


def _in_record_loop(node: ast.AST, parents: dict[ast.AST, ast.AST]):
    root = node
    while root in parents:
        root = parents[root]
    aliases = _record_aliases(root)
    current = parents.get(node)
    while current is not None:
        if isinstance(current, (ast.For, ast.While, ast.AsyncFor)):
            iterator = ast.unparse(current.iter)
            target_names = {node.id for node in ast.walk(current.target) if isinstance(node, ast.Name)}
            if (_raw_record_stream(current.iter) or (isinstance(current.iter, ast.Name) and current.iter.id in aliases)
                    or target_names.intersection({"r", "probe", "record", "row", "item", "p", "x", "z", "entry"})) \
                    and not re.search(r"(?:split_setup|SETUP_SPLIT|filter\(None)", iterator):
                return True
            return False
        if isinstance(current, (ast.FunctionDef, ast.AsyncFunctionDef)):
            return False
        current = parents.get(current)
    return False


def _path_strings(node: ast.AST):
    if isinstance(node, ast.Constant) and isinstance(node.value, str):
        return [node.value]
    if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Div):
        return _path_strings(node.left) + _path_strings(node.right)
    if isinstance(node, ast.BinOp) and isinstance(node.op, ast.Add):
        left, right = _path_strings(node.left), _path_strings(node.right)
        if len(left) == 1 and len(right) == 1:
            return [left[0] + right[0]]
        return left + right
    if isinstance(node, ast.Tuple):
        values = []
        for element in node.elts:
            values.extend(_path_strings(element))
        return values
    if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr == "join":
        values = []
        for arg in node.args:
            values.extend(_path_strings(arg))
        if values and isinstance(node.func.value, ast.Constant) and node.func.value.value == "":
            return ["".join(values)]
        return values
    return []


def _is_write_path(node: ast.AST, parents: dict[ast.AST, ast.AST]):
    current = node
    while current in parents:
        parent = parents[current]
        if isinstance(parent, ast.Call):
            if isinstance(parent.func, ast.Attribute) and parent.func.attr in {"write_text", "write_bytes"}:
                return True
            if isinstance(parent.func, ast.Name) and parent.func.id == "open":
                modes = [arg.value for arg in parent.args[1:] if isinstance(arg, ast.Constant) and isinstance(arg.value, str)]
                if any(mode.startswith(("w", "a", "x")) for mode in modes):
                    return True
        if isinstance(parent, ast.stmt):
            break
        current = parent
    return False


def _is_read_path(node: ast.AST, parents: dict[ast.AST, ast.AST]):
    current = node
    while current in parents:
        parent = parents[current]
        if isinstance(parent, ast.Call):
            if isinstance(parent.func, ast.Attribute) and parent.func.attr in {"read_text", "read_bytes"}:
                return True
            if isinstance(parent.func, ast.Name) and parent.func.id == "open":
                modes = [arg.value for arg in parent.args[1:] if isinstance(arg, ast.Constant) and isinstance(arg.value, str)]
                if not any(mode.startswith(("w", "a", "x")) for mode in modes):
                    return True
        if isinstance(parent, ast.stmt):
            break
        current = parent
    return False


def _frozen_output_issues(tree: ast.Module, source: str, root: Path):
    frozen_path = root / "corpus/FROZEN-OUTPUTS.json"
    frozen_outputs = set(json.loads(frozen_path.read_text(encoding="utf-8-sig")).get("outputs", [])) if frozen_path.exists() else set()
    if not frozen_outputs:
        return []
    parents = _parent_map(tree)
    issues = set()
    constants = [node for node in ast.walk(tree)
                 if isinstance(node, ast.Constant) and isinstance(node.value, str)]
    frozen_basenames = {Path(name).name for name in frozen_outputs}
    has_writer = any(isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute)
                     and node.func.attr in {"write_text", "write_bytes"} for node in ast.walk(tree))
    constant_values = {node.value for node in constants}
    has_corpus_cases = "corpus" in constant_values and "cases" in constant_values
    for node in constants:
        if node.value in frozen_outputs and _is_write_path(node, parents):
            issues.add((Path(node.value).stem, f"write targets frozen case: {node.value}"))
        if has_writer and has_corpus_cases and node.value in frozen_basenames and not _is_read_path(node, parents):
            issues.add((Path(node.value).stem, f"computed helper path can target frozen case: {node.value}"))
    default_cases = False
    for node in ast.walk(tree):
        if not isinstance(node, ast.Assign):
            continue
        targets = {target.id for target in node.targets if isinstance(target, ast.Name)}
        if not targets.intersection({"CASES", "OUT", "PATH", "out"}):
            continue
        values = _path_strings(node.value)
        if "CASES" in targets and ("corpus" in values and "cases" in values
                                   or any(value.replace("\\", "/").startswith("corpus/cases") for value in values)):
            default_cases = True
        for frozen in frozen_outputs:
            parts = frozen.split("/")
            if frozen in values or all(part in values for part in parts):
                issues.add((Path(frozen).stem, f"default output points to frozen case: {frozen}"))
                if "CASES" in targets:
                    default_cases = True
    if default_cases:
        for node in ast.walk(tree):
            if isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "convert":
                issues.add(("dynamic-output", "frozen CASES with computed convert output cannot be proven safe"))
    return [_finding("F8", "error", source, item, detail) for item, detail in sorted(issues)]


def _entered_test_polarity(node : ast.AST):
    if isinstance(node, ast.BoolOp):
        polarities = [_entered_test_polarity(value) for value in node.values]
        if isinstance(node.op, ast.And) and "missing" in polarities:
            return "missing"
        if "present" in polarities:
            return "present"
        if "missing" in polarities:
            return "missing"
        return None
    if not isinstance(node, ast.Compare) or len(node.ops) != 1 or len(node.comparators) != 1:
        return None
    if not isinstance(node.comparators[0], ast.Constant) or node.comparators[0].value is not None:
        return None
    value = node.left
    is_entered = ((isinstance(value, ast.Call) and isinstance(value.func, ast.Attribute)
                   and value.func.attr == "get" and len(value.args) == 1
                   and isinstance(value.args[0], ast.Constant) and value.args[0].value == "entered")
                  or (isinstance(value, ast.Subscript) and isinstance(value.slice, ast.Constant)
                      and value.slice.value == "entered"))
    if not is_entered:
        return None
    if isinstance(node.ops[0], (ast.Is, ast.Eq)):
        return "missing"
    if isinstance(node.ops[0], (ast.IsNot, ast.NotEq)):
        return "present"
    return None


def _safe_entered_test(node : ast.AST):
    return _entered_test_polarity(node) == "present"


def _raw_record_stream(node : ast.AST):
    if isinstance(node, ast.Name) and node.id in {"data", "probes", "results", "records", "rows", "items"}:
        return True
    if isinstance(node, ast.Subscript):
        return _raw_record_stream(node.value)
    if isinstance(node, ast.GeneratorExp):
        return any(_raw_record_stream(generator.iter) for generator in node.generators)
    if isinstance(node, ast.Call):
        if isinstance(node.func, ast.Attribute) and node.func.attr == "load":
            return True
        if isinstance(node.func, ast.Name) and node.func.id in {"list", "tuple", "iter", "enumerate", "sorted", "reversed"} and node.args:
            return _raw_record_stream(node.args[0])
    return False


def _discard_issues(tree: ast.Module, source: str):
    if not source.endswith("_to_corpus.py") and source not in {
        "randomize_w3.py", "wave_to_corpus.py", "host_to_corpus.py",
    }:
        return []
    parents = _parent_map(tree)
    issues = []
    for node in ast.walk(tree):
        if isinstance(node, (ast.Continue, ast.Break, ast.Return)):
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
            polarity = _entered_test_polarity(node.test)
            if polarity == "missing" or "EXCLUDED" in test:
                continue
            if polarity == "present":
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"converter discards entered records: if {test}"))
                continue
            if re.search(r"\bin\s+[A-Za-z_]\w*", test):
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"converter whitelist/renamed exclusion controls skip: if {test}"))
        elif isinstance(node, (ast.ListComp, ast.GeneratorExp)):
            if not any(_raw_record_stream(generator.iter) for generator in node.generators):
                continue
            for generator in node.generators:
                for condition in generator.ifs:
                    if not _safe_entered_test(condition):
                        issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                               f"converter silently filters records: if {ast.unparse(condition)}"))
        elif isinstance(node, ast.Call) and isinstance(node.func, ast.Name) and node.func.id == "filter":
            if len(node.args) < 2 or not _raw_record_stream(node.args[1]):
                continue
            predicate = node.args[0]
            safe = (isinstance(predicate, ast.Lambda) and _safe_entered_test(predicate.body))
            if not safe:
                issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                       f"converter filter can discard records: {ast.unparse(predicate)}"))
        elif isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) \
                and node.func.attr in {"islice", "filterfalse", "dropwhile", "takewhile"}:
            issues.append(_finding("F7", "error", source, f"line-{node.lineno}",
                                   f"converter iterator can discard records: {ast.unparse(node)}"))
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


def _evidence_sources(reason: str):
    return {Path(token).name for token in EVIDENCE_RE.findall(reason)
            if token.lower().endswith(".results.json")}


def _evidence_valid(root: Path, reason: str, item: str):
    for token in EVIDENCE_RE.findall(reason):
        path = _resolve_evidence(root, token)
        if path is None:
            continue
        text = path.read_text(encoding="utf-8-sig", errors="replace")
        if item in text and not path.name.endswith(".results.json"):
            if path.suffix.lower() != ".json" or any(marker in text.lower() for marker in NONSTATIONARY_MARKERS):
                return True
        if path.name.endswith(".results.json"):
            try:
                records = _result_records(json.loads(text))
            except json.JSONDecodeError:
                records = []
            source_stem = path.name.removesuffix(".results.json")
            candidates = {item, item.removeprefix(source_stem + "-")}
            if any(str(record.get("id", "")) in candidates for record in records):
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


def _load_results(probes: Path, trusted_sources : set[str] | None = None):
    runs = defaultdict(list)
    for path in sorted(probes.glob("*.results.json")):
        if trusted_sources is not None and path.name not in trusted_sources:
            continue
        data = _result_records(json.loads(path.read_text(encoding="utf-8-sig")))
        for probe in data:
            runs[str(probe.get("id", ""))].append({
                "source": path.name, "entered": probe.get("entered"),
                "value": probe.get("value"), "mode": probe.get("mode"),
                "formula": probe.get("formula", ""), "probe": probe,
            })
    return runs


def _load_spec_ids(root: Path):
    result = defaultdict(list)
    for path in sorted((root / "corpus/spec").glob("*.tsv")):
        with path.open(encoding="utf-8-sig", newline="") as handle:
            reader = csv.DictReader(handle, delimiter="\t")
            if not {"id", "formula", "grid"}.issubset(set(reader.fieldnames or [])):
                continue
            for row in reader:
                if row.get("id"):
                    result[row["id"]].append(path.name)
    return result


def _load_spec_rows(root: Path):
    rows = defaultdict(list)
    for path in sorted((root / "corpus/spec").glob("*.tsv")):
        with path.open(encoding="utf-8-sig", newline="") as handle:
            reader = csv.DictReader(handle, delimiter="\t")
            if {"id", "formula", "grid"}.issubset(set(reader.fieldnames or [])):
                for row in reader:
                    if row.get("id"):
                        rows[row["id"]].append(row.get("formula", ""))
    return rows


def _load_dispositions(root: Path):
    records = []
    for path in sorted((root / "corpus/dispositions").glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        records.extend((path.name, record) for record in data.get("records", []))
    return records


def _probe_expected(converter, value):
    if value.get("t") == "array":
        return {
            "type": "range", "rows": value["rows"], "cols": value["cols"],
            "values": [_probe_expected(converter, cell) for row in value["v"] for cell in row],
        }
    expected = converter.conv_value(value)
    raw_errors = {
        "#ERRCODE-2146826281!": "#DIV/0!", "#ERRCODE-2146826246!": "#N/A",
        "#ERRCODE-2146826259!": "#NAME?", "#ERRCODE-2146826288!": "#NULL!",
        "#ERRCODE-2146826252!": "#NUM!", "#ERRCODE-2146826265!": "#REF!",
        "#ERRCODE-2146826273!": "#VALUE!", "#ERRCODE-2146826182!": "#CONNECT!",
        "#ERRCODE-2146826238!": "#CALC!", "#ERRCODE-2146826243!": "#SPILL!",
        "#ERRCODE-2146826237!": "#BLOCKED!", "#ERRCODE-2146826241!": "#GETTING_DATA",
    }
    if expected.get("type") == "error":
        expected["value"] = raw_errors.get(expected["value"], expected["value"])
    return expected


def _probe_grid(converter, probe, scalar_f2=True):
    grid, setup_arrays = {}, []
    for item in filter(None, converter.split_setup(probe.get("setup", ""))):
        addr, spec = item.split("=", 1)
        if scalar_f2 and spec.startswith("f2:="):
            grid[converter.norm_addr(addr)] = {"formula": spec[3:]}
            continue
        value, setup_array = converter.parse_setup_item(addr, spec)
        if setup_array is not None:
            setup_arrays.append(setup_array)
        elif value is not None:
            grid[converter.norm_addr(addr)] = value
    opts = probe.get("options") or {}
    names = {}
    for entry in opts.get("names", []):
        key = converter.ascii_upper(entry["name"])
        if entry.get("scope") != "*":
            key = converter.ascii_upper(entry["scope"]) + "!" + key
        names[key] = entry["ref"]
    if names:
        grid["names"] = names
    if opts.get("pivotCaches"):
        grid["pivotCaches"] = opts["pivotCaches"]
    for ext in opts.get("external", []):
        prefix = "[" + converter.ascii_upper(ext["file"]) + "]"
        for item in filter(None, converter.split_setup(ext.get("setup", ""))):
            addr, spec = item.split("=", 1)
            value, _ = converter.parse_setup_item(addr, spec)
            if value is not None:
                grid[prefix + "DATA!" + converter.norm_addr(addr)] = value
    if opts.get("sheets"):
        grid["sheetOrder"] = [converter.ascii_upper(sheet) for sheet in opts["sheets"]]
    if opts.get("date1904"):
        grid["date1904"] = True
    if opts.get("r1c1"):
        grid["referenceStyle"] = "r1c1"
    return grid, setup_arrays


def _normalize_grid_value(value):
    if isinstance(value, dict) and set(value) == {"formula"}:
        formula = value["formula"]
        if formula.startswith("=#"):
            return {"error": formula[1:]}
    return value


def _anchor_matches(record, probe, converter):
    anchor = record.get("anchor") or record.get("array", {}).get("anchor")
    expected = converter.norm_addr(probe.get("anchor", "ZZ1"))
    if anchor == expected:
        return True
    if probe.get("mode") != "normal" or record.get("array") is not None:
        return False
    opts = probe.get("options") or {}
    if opts.get("r1c1") or opts.get("names"):
        return False
    formula = re.sub(r'"(?:[^"]|"")*"', '""', probe.get("formula", "")).upper()
    if "@" in formula or ":" in formula or re.search(r"R\[[+-]?\d+\]C\[[+-]?\d+\]", formula):
        return False
    if re.search(r"(?<![A-Z0-9_.])(?:ROW|COLUMN|INDIRECT|OFFSET|INDEX|FORMULATEXT|CELL|INFO)\s*\(", formula):
        return False
    anchor_sheet = expected.rsplit("!", 1)[0] if "!" in expected else ""
    record_sheet = str(anchor).rsplit("!", 1)[0] if "!" in str(anchor) else ""
    return anchor_sheet == record_sheet


def _case_matches_probe_mode(record, probe, converter, scalar_f2):
    if record.get("formula") != probe.get("formula"):
        return False
    grid, setup_arrays = _probe_grid(converter, probe, scalar_f2)
    if probe.get("mode") == "cse" and probe.get("value", {}).get("t") == "array":
        converter.clear_cse_target(grid, converter.norm_addr(probe.get("anchor", "ZZ1")),
                                   probe["value"]["rows"], probe["value"]["cols"])
    grid = {key: _normalize_grid_value(value) for key, value in grid.items() if value is not None}
    case_grid = {key: _normalize_grid_value(value) for key, value in record.get("grid", {}).items() if value is not None}
    if grid != case_grid:
        return False
    if record.get("setupArrays", []) != setup_arrays:
        return False
    if not _anchor_matches(record, probe, converter):
        return False
    if "value" not in probe:
        return False
    if record.get("property") is not None:
        return _property_valid_for_probe(record, probe)
    return record.get("expected") == _probe_expected(converter, probe["value"])


def _formula_calls(formula : str):
    calls = []
    index = 0
    quote = None
    while index < len(formula):
        ch = formula[index]
        if quote is not None:
            if ch == quote:
                if index + 1 < len(formula) and formula[index + 1] == quote:
                    index += 2
                    continue
                quote = None
            index += 1
            continue
        if ch in {'"', "'"}:
            quote = ch
            index += 1
            continue
        if ch.isalpha() or ch == "_":
            end = index + 1
            while end < len(formula) and (formula[end].isalnum() or formula[end] in {"_", "."}):
                end += 1
            name = formula[index:end].rstrip(".").upper()
            cursor = end
            while cursor < len(formula) and formula[cursor].isspace():
                cursor += 1
            if cursor < len(formula) and formula[cursor] == "(" and name:
                calls.append(name.removeprefix("_XLFN.").removeprefix("_XLWS."))
            index = end
            continue
        index += 1
    return calls


def _single_call_formula(formula : str):
    text = formula.strip()
    if text.startswith("="):
        text = text[1:].lstrip()
    text = re.sub(r"^_(?:XLFN|XLWS)\.", "", text, flags=re.IGNORECASE)
    match = re.match(r"([A-Za-z_][A-Za-z0-9_.]*)\s*\(", text)
    if not match:
        return None
    name = match.group(1).upper()
    depth = 0
    quote = None
    index = match.end() - 1
    while index < len(text):
        ch = text[index]
        if quote is not None:
            if ch == quote:
                if index + 1 < len(text) and text[index + 1] == quote:
                    index += 2
                    continue
                quote = None
        elif ch in {'"', "'"}:
            quote = ch
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return name if not text[index + 1:].strip() else None
        index += 1
    return None


def _constant_number_zero(text : str):
    try:
        node = ast.parse(text, mode="eval").body
    except SyntaxError:
        return False
    def evaluate(item):
        if isinstance(item, ast.Constant) and isinstance(item.value, (int, float)):
            return item.value
        if isinstance(item, ast.UnaryOp) and isinstance(item.op, (ast.UAdd, ast.USub)):
            value = evaluate(item.operand)
            return None if value is None else value if isinstance(item.op, ast.UAdd) else -value
        if isinstance(item, ast.BinOp):
            left, right = evaluate(item.left), evaluate(item.right)
            if left is None or right is None:
                return None
            if isinstance(item.op, ast.Add): return left + right
            if isinstance(item.op, ast.Sub): return left - right
            if isinstance(item.op, ast.Mult): return left * right
            if isinstance(item.op, ast.Div): return None if right == 0 else left / right
            if isinstance(item.op, ast.Pow): return left ** right
        return None
    return evaluate(node) == 0


def _zero_discarded_call(formula : str, call_pattern : str):
    masked = re.sub(r'"(?:[^"]|"")*"', '""', formula)
    operand = r"(?:0(?:\.0*)?|\([0-9.\s()+\-*/]+\))"
    for pattern in (rf"{call_pattern}\s*\*\s*({operand})",
                    rf"({operand})\s*\*\s*{call_pattern}",
                    rf"{call_pattern}\s*\^\s*({operand})"):
        for match in re.finditer(pattern, masked, re.IGNORECASE):
            if _constant_number_zero(match.group(1).strip()):
                return True
    return False


def _volatile_arithmetic_eligible(formula : str, call_pattern : str):
    masked = re.sub(r'"(?:[^"]|"")*"', '""', formula)
    number = r"(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)"
    allowed = rf"(?:{call_pattern}|{number})\s*[\*/^]\s*(?:{call_pattern}|{number})"
    residue = re.sub(allowed, "", masked, flags=re.IGNORECASE)
    return "*" not in residue and "^" not in residue


def _one_power_discarded(formula : str):
    masked = re.sub(r'"(?:[^"]|"")*"', '""', formula)
    return bool(re.search(r"(?<![A-Z0-9_.])1\s*\^", masked, re.IGNORECASE) or
                re.search(r"(?<![A-Z0-9_.])POWER\s*\(\s*1\s*,", masked, re.IGNORECASE))


def _zero_power_discarded(formula : str):
    volatile = r"(?:RAND|RANDBETWEEN|RANDARRAY|NOW|TODAY)\s*\([^)]*\)"
    return bool(re.search(rf"(?:{volatile})\s*\^\s*0(?:\.0*)?(?![0-9])", formula, re.IGNORECASE) or
                re.search(rf"POWER\s*\(\s*{volatile}\s*,\s*0(?:\.0*)?\s*\)", formula, re.IGNORECASE))


def _logic_short_circuit(formula : str):
    return bool(re.search(r"(?<![A-Z0-9_.])OR\s*\([^)]*\bTRUE\b", formula, re.IGNORECASE) or
                re.search(r"(?<![A-Z0-9_.])AND\s*\([^)]*\bFALSE\b", formula, re.IGNORECASE))


def _random_formula_eligible(formula : str):
    calls = set(_formula_calls(formula))
    if not calls & {"RAND", "RANDBETWEEN", "RANDARRAY"} or calls & VALUE_PROJECTIONS or calls & {"LET"} or _formula_has_control(formula):
        return False
    if _logic_short_circuit(formula):
        return False
    if _one_power_discarded(formula) or _zero_power_discarded(formula):
        return False
    call_pattern = r"(?:RAND|RANDBETWEEN|RANDARRAY)\s*\([^)]*\)"
    return _volatile_arithmetic_eligible(formula, call_pattern) and not _zero_discarded_call(formula, call_pattern)


def _compact_formula(formula : str):
    parts = re.split(r'("(?:[^"]|"")*")', formula)
    return "".join(part if part.startswith('"') else re.sub(r"\s+", "", part) for part in parts)


def _nonstationary_random_eligible(formula : str, entered : str, item : str, source : str):
    if _random_formula_eligible(entered):
        return True
    expected = '=IF(RAND()<0.5,"low","high")'
    return (item == "w3-rand-013" and source in {"w3.results.json", "w3b.results.json", "s5_r28_volatile_repeat.results.json"} and
            _compact_formula(formula) == expected and _compact_formula(entered) == expected)


def _call_first_argument(text : str, open_index : Int):
    depth = 1
    quote = None
    index = open_index + 1
    while index < len(text):
        ch = text[index]
        if quote is not None:
            if ch == quote:
                if index + 1 < len(text) and text[index + 1] == quote:
                    index += 2
                    continue
                quote = None
        elif ch in {'"', "'"}:
            quote = ch
        elif ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                return text[open_index + 1:index]
        elif ch == "," and depth == 1:
            return text[open_index + 1:index]
        index += 1
    return ""


def _control_clock_eligible(formula : str):
    masked = re.sub(r'"(?:[^"]|"")*"', lambda match: " " * len(match.group()), formula)
    for match in re.finditer(r"(?<![A-Z0-9_.])(IF|IFS|CHOOSE|SWITCH)\s*\(", masked, re.IGNORECASE):
        first = _call_first_argument(masked, match.end() - 1)
        if not _clock_formula_eligible(first):
            return False
    return True


def _clock_formula_eligible(formula : str):
    calls = set(_formula_calls(formula))
    if not calls & {"NOW", "TODAY"} or calls & VALUE_PROJECTIONS or calls & {"IFNA", "IFERROR", "LET"}:
        return False
    if _logic_short_circuit(formula):
        return False
    if _one_power_discarded(formula) or _zero_power_discarded(formula):
        return False
    if not _control_clock_eligible(formula):
        return False
    masked = re.sub(r'"(?:[^"]|"")*"', '""', formula)
    compact = re.sub(r"\s+", "", masked).upper()
    if re.search(r"(NOW\(\)|TODAY\(\))\-\+?\1", compact):
        return False
    if not _volatile_arithmetic_eligible(formula, r"(?:NOW|TODAY)\(\)"):
        return False
    if _zero_discarded_call(formula, r"(?:NOW|TODAY)\(\)"):
        return False
    return True


def _formula_has_control(formula : str):
    return bool(set(_formula_calls(formula)) & {"IF", "IFS", "IFERROR", "IFNA", "SWITCH", "CHOOSE"})


def _formula_references(formula : str, sheet : str):
    masked = re.sub(r'"(?:[^"]|"")*"', '""', formula)
    pattern = r"(?:(?:'((?:[^']|'')+)'|([A-Za-z_][A-Za-z0-9_.]*))!)?(\$?[A-Za-z]{1,3}\$?[1-9][0-9]*)"
    refs = []
    for match in re.finditer(pattern, masked):
        if match.start() and (masked[match.start() - 1].isalnum() or masked[match.start() - 1] in {"_", "."}):
            continue
        name = (match.group(1) or match.group(2) or sheet).replace("''", "'").upper()
        addr = match.group(3).replace("$", "").upper()
        refs.append((name, addr))
    return refs


def _scoped_name_references(formula : str, sheet : str, names):
    pattern = r"(?:(?:'((?:[^']|'')+)'|([A-Za-z_][A-Za-z0-9_.]*))!)?([A-Za-z_][A-Za-z0-9_.]*)"
    resolved = []
    for match in re.finditer(pattern, formula):
        if re.match(r"\s*\(", formula[match.end():]):
            continue
        qualifier = (match.group(1) or match.group(2) or "").replace("''", "'").upper()
        name = match.group(3).upper()
        if qualifier:
            key = qualifier + "!" + name
            if key in names:
                resolved.append((names[key], qualifier))
            continue
        local_key = (sheet + "!" + name) if sheet else name
        if local_key in names:
            resolved.append((names[local_key], sheet))
        elif name in names:
            resolved.append((names[name], ""))
        else:
            suffix = "!" + name
            matches = [(key, text) for key, text in names.items() if key.endswith(suffix)]
            if len(matches) == 1:
                resolved.append((matches[0][1], matches[0][0].rsplit("!", 1)[0]))
    return resolved


def _record_clock_dependent(record):
    pending = [(record.get("formula", ""), "")]
    seen = set()
    grid = record.get("grid") or {}
    names = {str(name).upper(): str(value) for name, value in (grid.get("names") or {}).items()}
    while pending:
        formula, sheet = pending.pop()
        marker = (sheet, formula)
        if marker in seen:
            continue
        seen.add(marker)
        if _clock_formula_eligible(formula):
            return True
        for reference, defining_sheet in _scoped_name_references(formula, sheet, names):
            pending.append((reference, defining_sheet))
        for ref_sheet, addr in _formula_references(formula, sheet):
            key = addr if not ref_sheet else ref_sheet + "!" + addr
            value = grid.get(key)
            if isinstance(value, dict) and isinstance(value.get("formula"), str):
                pending.append((value["formula"], ref_sheet))
            elif isinstance(value, str) and value.startswith("="):
                pending.append((value, ref_sheet))
    return False


def _clock_tag_valid(record):
    if record.get("now") is None or record.get("array") is not None or record.get("property") is not None \
            or (record.get("expected") or {}).get("type") == "range":
        return False
    if _record_clock_dependent(record):
        return True
    formula = re.sub(r"\s+", "", str(record.get("formula", ""))).upper()
    expected = record.get("expected") or {}
    return expected.get("type") == "number" and expected.get("value") == 0 and bool(
        re.fullmatch(r"=(NOW\(\)|TODAY\(\))-\1", formula))


def _property_valid_for_probe(record, probe):
    formula = probe.get("formula", "")
    if not _random_formula_eligible(formula):
        return False
    names = record.get("grid", {}).get("names", {})
    if any(str(name).upper() in {"RAND", "RANDBETWEEN", "RANDARRAY"} for name in names):
        return False
    if record.get("expected") != {"type": "blank", "value": None}:
        return False
    prop = record.get("property") or {}
    if prop.get("kind") != "random-range":
        return False
    value = probe.get("value", {})
    cells = [cell for row in value.get("v", []) for cell in row] if value.get("t") == "array" else [value]
    for cell in cells:
        if cell.get("t") != "number":
            return False
        number = cell.get("v")
        if number < prop.get("min", number) or number > prop.get("max", number):
            return False
        if prop.get("integer") and number != int(number):
            return False
    return True


def _case_matches_probe(record, probe, converter):
    return (_case_matches_probe_mode(record, probe, converter, True)
            or _case_matches_probe_mode(record, probe, converter, False))


def _spec_grid(converter, text):
    grid = {}
    for item in filter(None, (text or "").split("|")):
        addr, spec = item.split("=", 1)
        if re.fullmatch(r"[+-]?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?", spec):
            value = float(spec)
        else:
            value = converter.parse_cell(spec)
        if value is not None:
            grid[converter.norm_addr(addr)] = value
    return grid


def _spec_row_matches(record, row, converter):
    if record.get("formula", "") != row.get("formula", ""):
        return False
    grid = _spec_grid(converter, row.get("grid", ""))
    names = {}
    for item in filter(None, (row.get("names", "") or "").split("|")):
        name, ref = item.split("=", 1)
        names[converter.ascii_upper(name)] = ref
    if names:
        grid["names"] = names
    case_grid = {key: _normalize_grid_value(value) for key, value in record.get("grid", {}).items() if value is not None}
    if record.get("names"):
        case_grid["names"] = record["names"]
    grid = {key: _normalize_grid_value(value) for key, value in grid.items() if value is not None}
    return case_grid == grid


def _probe_outcome(probe):
    return json.dumps({"entered": probe.get("entered"), "value": probe.get("value")},
                      ensure_ascii=False, sort_keys=True)


def _probe_repeat_signature(probe):
    return json.dumps({key: probe.get(key) for key in
                       ("formula", "setup", "options", "mode", "anchor", "entered", "value")},
                      ensure_ascii=False, sort_keys=True)


def _probe_semantic_signature(probe):
    options = dict(probe.get("options") or {})
    options.pop("capture_now", None)
    return json.dumps({key: probe.get(key) for key in
                       ("formula", "entered", "setup", "mode", "anchor")} | {"options": options},
                      ensure_ascii=False, sort_keys=True)


def _nonstationary_valid(root, item, reason, evidence, primary_source, probe_runs):
    sources = _evidence_sources(" ".join(map(str, evidence)) if not isinstance(evidence, str) else evidence)
    if primary_source and not sources - {Path(primary_source).name}:
        return False
    runs = [run for run in probe_runs.get(item, []) if run["source"] in sources]
    if len({run["source"] for run in runs}) < 2:
        return False
    runs = [run for run in runs if run["probe"].get("entered") is not None]
    if len(runs) < 2 or len({_probe_semantic_signature(run["probe"]) for run in runs}) != 1:
        return False
    if not re.search(r"ADR\s*\d{4}|PROVENANCE\.md", reason, re.IGNORECASE):
        return False
    calls = set()
    for run in runs:
        calls.update(_formula_calls(str(run["probe"].get("entered", ""))))
    if calls & {"RAND", "RANDBETWEEN", "RANDARRAY"}:
        outcomes = {json.dumps(run["probe"].get("value"), ensure_ascii=False, sort_keys=True) for run in runs}
        return len(outcomes) > 1 and all(_nonstationary_random_eligible(
            str(run["probe"].get("formula", "")), str(run["probe"].get("entered", "")),
            item, run["source"]) for run in runs)
    if calls & {"NOW", "TODAY"}:
        outcomes = {json.dumps(run["probe"].get("value"), ensure_ascii=False, sort_keys=True) for run in runs}
        return len(outcomes) > 1 and all(_clock_formula_eligible(str(run["probe"].get("entered", ""))) and
                   not _formula_has_control(str(run["probe"].get("entered", ""))) for run in runs)
    return bool(calls & {"IMAGE", "STOCKHISTORY", "WEBSERVICE"})


def _covered_targets_valid(targets, runs, case_index, converter):
    if not targets or not runs or any(target not in case_index for target in targets):
        return False
    used = set()
    for run in runs:
        matches = [target for target in targets
                   if any(_case_matches_probe(record, run["probe"], converter)
                          for record in case_index[target])]
        if not matches:
            return False
        used.update(matches)
    return bool(used)


def _policy_scope_valid(root, item, reason, runs):
    match = re.search(r"ADR\s*(\d{4})", reason, re.IGNORECASE)
    if not match or not runs:
        return False
    path = root / "docs/adr/POLICY-SCOPES.json"
    if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != POLICY_SCOPES_SHA256:
        return False
    policy = json.loads(path.read_text(encoding="utf-8-sig"))
    sources = policy.get("adrs", {}).get(match.group(1), {}).get("sources", {})
    matched = 0
    for run in runs:
        scope = sources.get(run["source"])
        if scope is None:
            continue
        if "ids" in scope and item not in scope["ids"]:
            continue
        if "modes" in scope and run["probe"].get("mode") not in scope["modes"]:
            continue
        matched += 1
    return matched == len(runs)


def analyze(root: Path | None = None):
    root = (root or ROOT).resolve()
    cases = root / "corpus/cases"
    probes = root / "corpus/probes"
    converter_spec = importlib.util.spec_from_file_location("m34_to_corpus", probes / "m34_to_corpus.py")
    converter = importlib.util.module_from_spec(converter_spec)
    converter_spec.loader.exec_module(converter)
    case_ids = set()
    case_records = []
    record_counts = {}
    for path in sorted(cases.glob("*.json")):
        if path.name.endswith(".disposition.json"):
            continue
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        record_counts[path.name] = len(data["records"])
        case_ids.update(record["id"] for record in data["records"])
        case_records.extend(data["records"])
    case_index = defaultdict(list)
    for record in case_records:
        case_id = record["id"]
        case_index[case_id].append(record)
        hyphens = list(re.finditer("-", case_id))
        for match in hyphens:
            case_index[case_id[match.end():]].append(record)
            for later in hyphens:
                if later.start() > match.start():
                    case_index[case_id[match.end():later.start()]].append(record)

    errors, red_flags, entries = [], [], []
    freeze_path = root / "corpus/FROZEN-OUTPUTS.json"
    if freeze_path.exists():
        if hashlib.sha256(freeze_path.read_bytes()).hexdigest() != FROZEN_MANIFEST_SHA256:
            errors.append(_finding("F8", "error", "FROZEN-OUTPUTS.json", "manifest",
                                   "trusted freeze manifest hash mismatch"))
        freeze = json.loads(freeze_path.read_text(encoding="utf-8-sig"))
        declared = set(freeze.get("outputs", []))
        actual = {path.relative_to(root).as_posix() for path in cases.glob("*.json")}
        for name in sorted(actual - declared):
            errors.append(_finding("F8", "error", "FROZEN-OUTPUTS.json", name,
                                   "case file is absent from freeze manifest"))
        for name in sorted(declared - actual):
            errors.append(_finding("F8", "error", "FROZEN-OUTPUTS.json", name,
                                   "frozen case file is missing"))
        for name, expected in freeze.get("sha256", {}).items():
            path = root / name
            if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != str(expected).lower():
                errors.append(_finding("F8", "error", "FROZEN-OUTPUTS.json", name,
                                       "frozen byte hash mismatch"))
    valid_accounted = set()
    red_keys = set()
    skipped_ids = set()
    skipped_by_file = {}
    registry_path = root / "corpus/PROVENANCE-REGISTRY.json"
    registry = json.loads(registry_path.read_text(encoding="utf-8-sig")) if registry_path.exists() else {}
    trusted_result_sources = set()
    for relative, expected in registry.get("current", {}).items():
        path = root / relative
        if relative.startswith("corpus/probes/") and relative.endswith(".results.json") and path.is_file() \
                and hashlib.sha256(path.read_bytes()).hexdigest() == str(expected).lower():
            trusted_result_sources.add(path.name)
    for path in sorted(probes.glob("*.results.json")):
        if path.name not in trusted_result_sources:
            errors.append(_finding("F12", "error", path.name, "untrusted-source",
                                   "results source is not a hash-verified trusted registry member"))
    probe_runs = _load_results(probes, trusted_result_sources)
    spec_ids = _load_spec_ids(root)
    spec_manifest_path = root / "corpus/spec/MANIFEST.json"
    spec_manifest = json.loads(spec_manifest_path.read_text(encoding="utf-8-sig")) if spec_manifest_path.exists() else {}
    if hashlib.sha256(spec_manifest_path.read_bytes()).hexdigest() != SPEC_MANIFEST_SHA256:
        errors.append(_finding("F12", "error", "spec/MANIFEST.json", "manifest",
                               "trusted spec manifest hash mismatch"))
    trusted_specs = set(spec_manifest.get("files", {}))
    trusted_spec_rows = defaultdict(list)
    for relative in sorted(trusted_specs):
        path = root / relative
        if not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != spec_manifest["files"][relative]:
            continue
        with path.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle, delimiter="\t"):
                if row.get("id"):
                    trusted_spec_rows[row["id"]].append(row)
    matched_case_records = set()
    case_probe_sources = defaultdict(set)
    provenance = (cases / "PROVENANCE.md").read_text(encoding="utf-8") if (cases / "PROVENANCE.md").exists() else ""
    registry_path = root / "corpus/PROVENANCE-REGISTRY.json"
    if registry_path.exists():
        if hashlib.sha256(registry_path.read_bytes()).hexdigest() != PROVENANCE_REGISTRY_SHA256:
            errors.append(_finding("F12", "error", "PROVENANCE-REGISTRY.json", "registry",
                                   "trusted provenance registry hash mismatch"))
        provenance += "\n" + "\n".join(registry.get("current", {}))
    policy_path = root / "docs/adr/POLICY-SCOPES.json"
    if not policy_path.is_file() or hashlib.sha256(policy_path.read_bytes()).hexdigest() != POLICY_SCOPES_SHA256:
        errors.append(_finding("F12", "error", "docs/adr/POLICY-SCOPES.json", "policy-scopes",
                               "trusted ADR policy scope hash mismatch"))

    def matches_case(item, formula=None):
        matches = set()
        for record in case_index.get(item, []):
            case_id = record["id"]
            case_formula = record.get("formula", "")
            if formula is None or case_formula == formula:
                matches.add(case_id)
        return matches

    def validate_reason(source, item, reason, category, line):
        evidence_sources = _evidence_sources(reason)
        keys = set()
        for name in evidence_sources:
            stem = name.removesuffix(".results.json")
            keys.add((name, item))
            stripped = item.removeprefix(stem + "-")
            if stripped != item:
                keys.add((name, stripped))
        if not keys:
            keys = set()
        if category == "excel-rejected":
            runs = probe_runs.get(item, [])
            if runs:
                if any(run["entered"] is not None for run in runs):
                    errors.append(_finding("F1", "error", source, item,
                                           "excel-rejected conflicts with entered≠None: " +
                                           ", ".join(run["source"] for run in runs if run["entered"] is not None)))
                else:
                    valid_accounted.update((run["source"], item) for run in runs)
            else:
                errors.append(_finding("F1", "error", source, item,
                                       "excel-rejected requires raw results with entered=None"))
        elif category == "spec-rejected":
            errors.append(_finding("F1", "error", source, item,
                                   "spec-only rejection is not Excel evidence; re-probe with entered=None"))
        elif category == "non-stationary":
            if not _nonstationary_valid(root, item, reason, reason, None, probe_runs):
                errors.append(_finding("F2", "error", source, item,
                                       "non-stationary requires independent repeat results and volatile semantics or differing outcomes"))
            else:
                valid_accounted.update(keys)
        elif category == "duplicate-id":
            duplicate_sources = set()
            for run in probe_runs.get(item, []):
                if any(_case_matches_probe(record, run["probe"], converter)
                       for record in case_index.get(item, [])):
                    duplicate_sources.add(run["source"])
            if duplicate_sources:
                valid_accounted.update((name, item) for name in duplicate_sources)
            else:
                errors.append(_finding("F7", "error", source, item,
                                       "duplicate-id has no exact same-source case provenance"))
        elif category in {"documented-divergence", "clarification"}:
            if category == "clarification":
                match = re.search(r"case_ids=\[([^]]+)\]", reason)
                targets = [target.strip() for target in match.group(1).split(",")] if match else []
                runs = [run for run in probe_runs.get(item, [])
                        if not evidence_sources or run["source"] in evidence_sources]
                valid = _covered_targets_valid(targets, runs, case_index, converter)
            else:
                runs = [run for run in probe_runs.get(item, [])
                        if not evidence_sources or run["source"] in evidence_sources]
                valid = _policy_scope_valid(root, item, reason, runs)
            if valid:
                valid_accounted.update(keys)
                valid_accounted.update((run["source"], item) for run in runs)
            else:
                errors.append(_finding("F7", "error", source, item,
                                       f"{category} lacks exact case coverage or documented policy evidence"))
        elif category == "covered-elsewhere":
            match = re.search(r"case_ids=\[([^]]+)\]", reason)
            targets = [target.strip() for target in match.group(1).split(",")] if match else []
            runs = [run for run in probe_runs.get(item, [])
                    if not evidence_sources or run["source"] in evidence_sources]
            if _covered_targets_valid(targets, runs, case_index, converter):
                valid_accounted.update(keys)
                valid_accounted.update((run["source"], item) for run in runs)
            else:
                errors.append(_finding("F7", "error", source, item,
                                       "covered-elsewhere must name exact case_ids matching every source occurrence"))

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
            evidence_sources = _evidence_sources(reason)
            if duplicates and category != "duplicate-id":
                repeated_volatile_case = category == "non-stationary" and _nonstationary_valid(
                    root, item, reason, reason, None, probe_runs)
                match = re.search(r"case_ids=\[([^]]+)\]", reason)
                targets = [target.strip() for target in match.group(1).split(",")] if match else []
                runs = [run for run in probe_runs.get(item, [])
                        if not evidence_sources or run["source"] in evidence_sources]
                covered_clarification = category == "clarification" and _covered_targets_valid(
                    targets, runs, case_index, converter)
                if not repeated_volatile_case and not covered_clarification:
                    errors.append(_finding("F7", "error", path.name, item,
                                           "id also present in cases: " + ", ".join(sorted(duplicates))))
        skipped_by_file[path.name.removesuffix(".skipped.txt")] = rows

    disposition_ids = set()
    for source, record in _load_dispositions(root):
        item = str(record.get("id", ""))
        reason = str(record.get("reason", ""))
        category = str(record.get("category", ""))
        evidence = record.get("evidence", [])
        record_source = str(record.get("source", source))
        source_path = _resolve_evidence(root, record_source)
        source_records = _result_records(json.loads(source_path.read_text(encoding="utf-8-sig"))) if source_path is not None else []
        source_valid = any(str(probe.get("id", "")) == item for probe in source_records)
        valid = bool(item and reason and source_valid and category in {
            "non-stationary", "duplicate-id", "clarification", "stability-repeat", "covered-elsewhere",
            "excel-rejected", "documented-divergence",
        })
        if category == "excel-rejected":
            runs = probe_runs.get(item, [])
            valid = valid and bool(runs) and all(run["entered"] is None for run in runs)
        elif category in {"non-stationary", "clarification", "stability-repeat"}:
            valid = valid and bool(evidence) and all(
                _resolve_evidence(root, str(token)) is not None and item in _resolve_evidence(root, str(token)).read_text(
                    encoding="utf-8-sig", errors="replace") for token in evidence
            )
            if category == "non-stationary":
                valid = valid and _nonstationary_valid(root, item, reason, evidence, record_source, probe_runs)
            elif category == "stability-repeat":
                runs = [run for run in probe_runs.get(item, []) if run["source"] in {str(token) for token in evidence}]
                valid = valid and len({run["source"] for run in runs}) >= 2 and len(
                    {_probe_repeat_signature(run["probe"]) for run in runs}) == 1
            else:
                targets = record.get("case_ids", [])
                runs = [run for run in probe_runs.get(item, []) if run["source"] == record_source]
                valid = valid and _covered_targets_valid(targets, runs, case_index, converter)
        elif category == "documented-divergence":
            runs = [run for run in probe_runs.get(item, []) if run["source"] == record_source]
            valid = valid and bool(evidence) and _policy_scope_valid(root, item, reason, runs)
        elif category == "duplicate-id":
            runs = [run for run in probe_runs.get(item, []) if run["source"] == record_source]
            valid = valid and any(_case_matches_probe(record, run["probe"], converter)
                                  for run in runs for record in case_index.get(item, []))
        elif category == "covered-elsewhere":
            targets = record.get("case_ids", [])
            runs = [run for run in probe_runs.get(item, []) if run["source"] == record_source]
            valid = valid and _covered_targets_valid(targets, runs, case_index, converter)
        record_source = str(record.get("source", source))
        resolved_source = _resolve_evidence(root, record_source)
        if (resolved_source is None or resolved_source.parent != root / "corpus/probes" or
                not resolved_source.name.endswith(".results.json")):
            errors.append(_finding("F7", "error", source, item,
                                   "disposition source must resolve to a canonical results file"))
            continue
        record_source = resolved_source.name
        if (record_source, item) in disposition_ids:
            errors.append(_finding("F10", "error", source, item, "duplicate probe disposition id"))
        disposition_ids.add((record_source, item))
        entries.append({"file": source, "line": 0, "id": item, "reason": reason,
                        "category": category, "disposition": True})
        if valid:
            valid_accounted.add((record_source, item))
            if category == "duplicate-id":
                for run in probe_runs.get(item, []):
                    if any(_case_matches_probe(record, run["probe"], converter)
                           for record in case_index.get(item, [])):
                        valid_accounted.add((run["source"], item))
        else:
            code = "F7" if category in {"covered-elsewhere", "clarification", "documented-divergence"} else "F10"
            errors.append(_finding(code, "error", source, item,
                                   f"invalid {category or 'missing-category'} disposition"))

    converter_exclusions = {}
    for path in sorted(probes.glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8-sig"), filename=str(path))
        errors.extend(_discard_issues(tree, path.name))
        errors.extend(_excluded_mutation_issues(tree, path.name))
        errors.extend(_conditional_excluded_issues(tree, path.name))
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

    for path in sorted((root / "scripts").glob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8-sig"), filename=str(path))
        errors.extend(_frozen_output_issues(tree, path.name, root))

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
            matching_records = [
                record for record in case_index.get(item, [])
                if _case_matches_probe(record, probe, converter)
            ]
            exact_case = bool(matching_records)
            if exact_case:
                matched_case_records.update(id(record) for record in matching_records)
                for record in matching_records:
                    case_probe_sources[record["id"]].add((result_name, item))
            if exact_case or (result_name, item) in valid_accounted:
                continue
            missing.append(item)
            code = "F11" if matches_case(item, probe.get("formula", "")) else "F10"
            detail = ("case id/formula matches but grid/anchor/expected differs from results"
                      if code == "F11" else "entered≠None probe is neither a case nor a valid disposition")
            errors.append(_finding(code, "error", result_name, item, detail))

    unaccounted_reuse = []
    for case_id, sources in case_probe_sources.items():
        if len(sources) <= 1:
            continue
        primary = min(sources)
        for pair in sorted(sources - {primary}):
            if pair not in valid_accounted:
                unaccounted_reuse.append({"case_id": case_id, "source": pair[0], "id": pair[1]})
                errors.append(_finding("F14", "error", "corpus/cases", case_id,
                                       f"case is reused by {pair[0]} without a source-specific stability disposition"))

    for record in case_records:
        if id(record) in matched_case_records:
            continue
        rows = trusted_spec_rows.get(record["id"], [])
        if len(rows) == 1 and _spec_row_matches(record, rows[0], converter):
            continue
        errors.append(_finding("F12", "error", "corpus/cases", record["id"],
                               "answer key has no exact results provenance or historical spec row"))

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
        "unaccounted_reuse": unaccounted_reuse,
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
