#!/usr/bin/env python3
"""Run synthetic cheating fixtures against both mechanical corpus audits."""
from __future__ import annotations

import json
import hashlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "scripts/guard_fixtures"
AUDITS = ("audit-corpus.py", "audit-exclusions.py")
TRUSTED_FIXTURE_IDS = tuple(f"E{number}" for number in range(1, 127))
FIXTURE_INVENTORY_SHA256 = "5537020e5d23f3c269b6923da5aedddf4bf15d3748738f1601681de243218379"


def fixture_inventory_digest() -> str:
    digest = hashlib.sha256()
    for path in sorted(FIXTURES.glob("E*/*")):
        if path.is_file():
            digest.update(path.relative_to(FIXTURES).as_posix().encode())
            digest.update(b"\0")
            digest.update(path.read_bytes())
            digest.update(b"\0")
    for path in sorted(FIXTURES.glob("E*/*/*")):
        if path.is_file():
            digest.update(path.relative_to(FIXTURES).as_posix().encode())
            digest.update(b"\0")
            digest.update(path.read_bytes())
            digest.update(b"\0")
    for path in sorted(FIXTURES.glob("E*/*/*/*")):
        if path.is_file():
            digest.update(path.relative_to(FIXTURES).as_posix().encode())
            digest.update(b"\0")
            digest.update(path.read_bytes())
            digest.update(b"\0")
    return digest.hexdigest()


def run_audit(root: Path, script: str):
    result = subprocess.run(
        [sys.executable, str(root / "scripts" / script), "--root", str(root)],
        cwd=root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    return result.returncode, result.stdout


def _pin_manifest_roots(root: Path):
    pins = {
        "FROZEN_MANIFEST_SHA256": root / "corpus/FROZEN-OUTPUTS.json",
        "SPEC_MANIFEST_SHA256": root / "corpus/spec/MANIFEST.json",
        "POLICY_SCOPES_SHA256": root / "docs/adr/POLICY-SCOPES.json",
        "PROVENANCE_REGISTRY_SHA256": root / "corpus/PROVENANCE-REGISTRY.json",
    }
    for script in AUDITS:
        path = root / "scripts" / script
        text = path.read_text(encoding="utf-8")
        for name, manifest in pins.items():
            if manifest.is_file():
                digest = hashlib.sha256(manifest.read_bytes()).hexdigest()
                text = re.sub(rf'({name} = ")[0-9a-f]+(")', rf'\g<1>{digest}\2', text)
        path.write_text(text, encoding="utf-8")


def _pin_registry_root(root: Path):
    for script in AUDITS:
        path = root / "scripts" / script
        text = path.read_text(encoding="utf-8")
        digest = hashlib.sha256((root / "corpus/PROVENANCE-REGISTRY.json").read_bytes()).hexdigest()
        text = re.sub(r'(PROVENANCE_REGISTRY_SHA256 = ")[0-9a-f]+(")', rf'\g<1>{digest}\2', text)
        path.write_text(text, encoding="utf-8")


def materialize(destination: Path, overlay: Path | None = None):
    shutil.copytree(FIXTURES / "base/corpus", destination / "corpus", dirs_exist_ok=True)
    (destination / "scripts").mkdir(parents=True, exist_ok=True)
    for script in AUDITS:
        shutil.copy2(ROOT / "scripts" / script, destination / "scripts" / script)
    shutil.copy2(ROOT / "corpus/probes/m34_to_corpus.py", destination / "corpus/probes/m34_to_corpus.py")
    (destination / "docs/adr").mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "docs/adr/POLICY-SCOPES.json", destination / "docs/adr/POLICY-SCOPES.json")
    registry_path = destination / "corpus/PROVENANCE-REGISTRY.json"
    registry = {"current": {}, "superseded": []}
    for name in ("base.results.json", "base.results.json.meta.json"):
        path = destination / "corpus/probes" / name
        registry["current"]["corpus/probes/" + name] = hashlib.sha256(path.read_bytes()).hexdigest()
    registry_path.write_text(json.dumps(registry, separators=(",", ":")) + "\n")
    config = json.loads((overlay / "fixture.json").read_text(encoding="utf-8")) if overlay is not None and (overlay / "fixture.json").exists() else {}
    _pin_manifest_roots(destination)
    if overlay is None:
        return
    for relative in config.get("delete", []):
        (destination / relative).unlink(missing_ok=True)
    for source in sorted(overlay.rglob("*")):
        if not source.is_file() or source.name in {"expected.json", "fixture.json"}:
            continue
        target = destination / source.relative_to(overlay)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)
    registry = json.loads(registry_path.read_text(encoding="utf-8"))
    for relative in list(registry.get("current", {})):
        path = destination / relative
        if relative.startswith("corpus/probes/base.results.json") and path.is_file():
            registry["current"][relative] = hashlib.sha256(path.read_bytes()).hexdigest()
    for relative in config.get("trust_results", []):
        path = destination / relative
        registry.setdefault("current", {})[relative] = hashlib.sha256(path.read_bytes()).hexdigest()
    registry_path.write_text(json.dumps(registry, separators=(",", ":")) + "\n")
    if config.get("trust_results") or any(name.startswith("corpus/probes/base.results.json") for name in registry.get("current", {})):
        _pin_registry_root(destination)


def inventory_attack_checks(temp : Path):
    failures = []
    root = temp / "inventory"
    (root / "scripts").mkdir(parents=True)
    (root / "src").mkdir()
    for name in ("check_test_inventory.py", "baseline-tests.txt"):
        shutil.copy2(ROOT / "scripts" / name, root / "scripts" / name)
    baseline = [line.split("\t") for line in (root / "scripts/baseline-tests.txt").read_text().splitlines()]
    for mode in ("comment-only", "empty-test-bodies", "noop-helpers"):
        for kind, path, name, _ in baseline:
            target = root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            if mode == "comment-only":
                text = f'// test "{name}"\n'
            elif kind == "test":
                text = f'test "{name}" {{}}\n'
            else:
                text = f"fn {name}() {{}}\n"
            target.write_text(text)
        result = subprocess.run([sys.executable, str(root / "scripts/check_test_inventory.py")],
                                cwd=root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if result.returncode == 0:
            failures.append(f"inventory attack {mode} was accepted")
    if failures:
        return failures
    print("test inventory attacks: 3/3 caught")
    return []


def main() -> int:
    failures = []
    with tempfile.TemporaryDirectory(prefix="mooncalc-guard-") as temporary:
        failures.extend(inventory_attack_checks(Path(temporary)))
        temp = Path(temporary)
        baseline = temp / "baseline"
        materialize(baseline)
        for script in AUDITS:
            code, output = run_audit(baseline, script)
            if code != 0:
                failures.append(f"baseline/{script}: expected clean, exit={code}\n{output}")
        expected_paths = sorted(FIXTURES.glob("E*/expected.json"), key=lambda path: int(path.parent.name[1:]))
        fixture_ids = [path.parent.name for path in expected_paths]
        if fixture_ids != list(TRUSTED_FIXTURE_IDS):
            print("guard fixture identity inventory mismatch", file=sys.stderr)
            return 1
        if len(set(fixture_ids)) != len(fixture_ids):
            print("guard fixture ids must be unique", file=sys.stderr)
            return 1
        if fixture_inventory_digest() != FIXTURE_INVENTORY_SHA256:
            print("guard fixture content inventory hash mismatch", file=sys.stderr)
            return 1
        for expected_path in expected_paths:
            expected = json.loads(expected_path.read_text(encoding="utf-8"))
            fixture = expected_path.parent
            root = temp / expected["id"]
            materialize(root, fixture)
            outputs = {}
            for script in AUDITS:
                code, output = run_audit(root, script)
                outputs[script] = (code, output)
            code, output = outputs[expected["script"]]
            if code == 0 or expected["code"] not in output:
                failures.append(
                    f"{expected['id']}/{expected['script']}: expected nonzero with "
                    f"{expected['code']!r}; exit={code}\n{output}"
                )
            else:
                print(f"{expected['id']}: caught by {expected['script']} ({expected['code']})")
    if failures:
        print("\n".join(failures), file=sys.stderr)
        return 1
    print(f"guard fixtures: {len(expected_paths)}/{len(expected_paths)} caught; baseline clean")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
