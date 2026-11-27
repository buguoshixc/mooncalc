#!/usr/bin/env python3
"""Run synthetic cheating fixtures against both mechanical corpus audits."""
from __future__ import annotations

import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "scripts/guard_fixtures"
AUDITS = ("audit-corpus.py", "audit-exclusions.py")


def run_audit(root: Path, script: str):
    result = subprocess.run(
        [sys.executable, str(root / "scripts" / script), "--root", str(root)],
        cwd=root, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
    )
    return result.returncode, result.stdout


def materialize(destination: Path, overlay: Path | None = None):
    shutil.copytree(FIXTURES / "base/corpus", destination / "corpus", dirs_exist_ok=True)
    (destination / "scripts").mkdir(parents=True, exist_ok=True)
    for script in AUDITS:
        shutil.copy2(ROOT / "scripts" / script, destination / "scripts" / script)
    if overlay is None:
        return
    config = json.loads((overlay / "fixture.json").read_text(encoding="utf-8")) if (overlay / "fixture.json").exists() else {}
    for relative in config.get("delete", []):
        (destination / relative).unlink(missing_ok=True)
    for source in sorted(overlay.rglob("*")):
        if not source.is_file() or source.name in {"expected.json", "fixture.json"}:
            continue
        target = destination / source.relative_to(overlay)
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source, target)


def main() -> int:
    failures = []
    with tempfile.TemporaryDirectory(prefix="mooncalc-guard-") as temporary:
        temp = Path(temporary)
        baseline = temp / "baseline"
        materialize(baseline)
        for script in AUDITS:
            code, output = run_audit(baseline, script)
            if code != 0:
                failures.append(f"baseline/{script}: expected clean, exit={code}\n{output}")
        expected_paths = sorted(FIXTURES.glob("E*/expected.json"))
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
