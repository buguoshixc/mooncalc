#!/usr/bin/env python3
"""Preserve trusted test identities, locations, and normalized assertion bodies."""
from __future__ import annotations

import hashlib
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
# 2026-12-27: baseline regenerated after the rc3 JSON accessor migration
# (13 test bodies + 2 helpers rewritten mechanically; 379 tests unchanged).
BASELINE_TESTS_SHA256 = "9a7c072b1f57bc26898d2f99df24efdb0de8178f4baa653fcf2a6a5b1784f11a"


def tokens(source : str):
    result = []
    index = 0
    while index < len(source):
        if source.startswith("#|", index):
            end = source.find("\n", index + 2)
            end = len(source) if end < 0 else end
            result.append(("raw", source[index:end]))
            index = end
            continue
        ch = source[index]
        if ch.isspace():
            index += 1
            continue
        if source.startswith("//", index):
            end = source.find("\n", index + 2)
            index = len(source) if end < 0 else end + 1
            continue
        if source.startswith("/*", index):
            depth = 1
            index += 2
            while index < len(source) and depth:
                if source.startswith("/*", index):
                    depth += 1
                    index += 2
                elif source.startswith("*/", index):
                    depth -= 1
                    index += 2
                else:
                    index += 1
            continue
        if ch in {'"', "'"}:
            quote = ch
            end = index + 1
            while end < len(source):
                if source[end] == "\\":
                    end += 2
                    continue
                if source[end] == quote:
                    end += 1
                    break
                end += 1
            result.append(("string", source[index:end]))
            index = end
            continue
        if ch.isalpha() or ch == "_":
            end = index + 1
            while end < len(source) and (source[end].isalnum() or source[end] == "_"):
                end += 1
            result.append(("identifier", source[index:end]))
            index = end
            continue
        result.append(("punctuation", ch))
        index += 1
    return result


def extract_tests(source : str):
    lexed = tokens(source)
    records = []
    for index in range(len(lexed) - 2):
        if lexed[index] != ("identifier", "test") or lexed[index + 1][0] != "string" \
                or lexed[index + 2] != ("punctuation", "{"):
            continue
        depth = 1
        end = index + 3
        while end < len(lexed) and depth:
            if lexed[end] == ("punctuation", "{"):
                depth += 1
            elif lexed[end] == ("punctuation", "}"):
                depth -= 1
            end += 1
        if depth:
            raise ValueError("unbalanced test body")
        name = lexed[index + 1][1][1:-1]
        body_hash = hashlib.sha256(repr(lexed[index + 3:end - 1]).encode()).hexdigest()
        records.append((name, body_hash))
    return records


def extract_helpers(source : str):
    lexed = tokens(source)
    records = []
    index = 0
    depth = 0
    while index < len(lexed):
        token = lexed[index]
        if token == ("punctuation", "}"):
            depth -= 1
            index += 1
            continue
        if depth == 0 and token == ("identifier", "fn") and index + 1 < len(lexed) \
                and lexed[index + 1][0] == "identifier":
            name = lexed[index + 1][1]
            body = index + 2
            while body < len(lexed) and lexed[body] != ("punctuation", "{"):
                body += 1
            if body >= len(lexed):
                raise ValueError("unbalanced helper body")
            nesting = 1
            end = body + 1
            while end < len(lexed) and nesting:
                if lexed[end] == ("punctuation", "{"):
                    nesting += 1
                elif lexed[end] == ("punctuation", "}"):
                    nesting -= 1
                end += 1
            if nesting:
                raise ValueError("unbalanced helper body")
            declaration_hash = hashlib.sha256(repr(lexed[index:end]).encode()).hexdigest()
            records.append((name, declaration_hash))
            index = end
            continue
        if token == ("punctuation", "{"):
            depth += 1
        index += 1
    return records


def current_tests(root : Path):
    records = []
    for path in sorted((root / "src").rglob("*.mbt")):
        for name, body_hash in extract_tests(path.read_text(encoding="utf-8-sig")):
            records.append((path.relative_to(root).as_posix(), name, body_hash))
    return records


def current_inventory(root : Path):
    records = [("test", path, name, body_hash) for path, name, body_hash in current_tests(root)]
    for path in sorted((root / "src").rglob("*.mbt")):
        if not (path.name.endswith("_test.mbt") or "test" in path.name):
            continue
        for name, declaration_hash in extract_helpers(path.read_text(encoding="utf-8-sig")):
            records.append(("helper", path.relative_to(root).as_posix(), name, declaration_hash))
    return records


def main() -> int:
    baseline_path = ROOT / "scripts/baseline-tests.txt"
    if hashlib.sha256(baseline_path.read_bytes()).hexdigest() != BASELINE_TESTS_SHA256:
        print("baseline-tests.txt: trusted baseline hash mismatch", file=sys.stderr)
        return 1
    baseline = []
    for line in baseline_path.read_text(encoding="utf-8").splitlines():
        kind, path, name, body_hash = line.split("\t")
        baseline.append((kind, path, name, body_hash))
    current = current_inventory(ROOT)
    current_tests_only = [record for record in current if record[0] == "test"]
    current_names = [name for _, _, name, _ in current_tests_only]
    if len(set(current_names)) != len(current_names):
        print("duplicate current test identities", file=sys.stderr)
        return 1
    current_by_identity = {(kind, path, name): body_hash for kind, path, name, body_hash in current}
    failures = []
    for kind, path, name, body_hash in baseline:
        actual = current_by_identity.get((kind, path, name))
        if actual is None:
            failures.append(f"missing {kind}: {path}:{name}")
        elif actual != body_hash:
            failures.append(f"changed {kind} path/body: {path}:{name}")
    if failures:
        print("baseline test/helper preservation failed:", file=sys.stderr)
        for failure in failures:
            print(failure, file=sys.stderr)
        return 1
    baseline_tests = sum(record[0] == "test" for record in baseline)
    baseline_helpers = sum(record[0] == "helper" for record in baseline)
    print(f"test inventory: {len(current_tests_only)} current, {baseline_tests} baseline test bodies and {baseline_helpers} helper declarations preserved")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
