#!/usr/bin/env python3
"""Run native tests with coverage and enforce the core-library floor.

The report is intentionally scoped to `facade.mbt` + `src/**`, the pure engine
library. `cmd/main` is covered separately by `scripts/test-cli.py`; example
harnesses are not part of the library denominator.
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from collections import defaultdict
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
ROW_RE = re.compile(r"^(.+\.mbt): (\d+)/(\d+)$")


def run(command: list[str], timeout: int | None = None) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        command,
        cwd=ROOT,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
        timeout=timeout,
    )


def fail(command: list[str], result: subprocess.CompletedProcess[str]) -> int:
    print(f"coverage command failed ({result.returncode}): {' '.join(command)}", file=sys.stderr)
    lines = (result.stdout or "").splitlines()
    for line in lines[-120:]:
        print(line, file=sys.stderr)
    return result.returncode or 1


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--min",
        type=float,
        default=float(os.environ.get("MIN_CORE_COVERAGE", "65.0")),
        help="minimum core-library line coverage percentage (default: 65.0)",
    )
    args = parser.parse_args()

    # `moon coverage analyze` may reuse a non-instrumented test build and then
    # exit with "no coverage runtime data". Start from a clean build so the
    # same command works locally and in CI.
    clean = run(["moon", "clean"])
    if clean.returncode != 0:
        return fail(["moon", "clean"], clean)

    command = ["moon", "coverage", "analyze", "--", "-f", "summary"]
    result = run(command, timeout=900)
    log = result.stdout or ""
    (ROOT / "_build").mkdir(exist_ok=True)
    (ROOT / "_build" / "coverage-analyze.log").write_text(log, encoding="utf-8")
    if result.returncode != 0:
        return fail(command, result)

    rows: list[tuple[str, int, int]] = []
    for line in log.splitlines():
        match = ROW_RE.match(line.strip())
        if match:
            rows.append((match.group(1), int(match.group(2)), int(match.group(3))))
    if not rows:
        print("no per-file coverage rows found in moon coverage output", file=sys.stderr)
        return 1

    core = [
        row
        for row in rows
        if row[0] == "facade.mbt" or row[0].startswith("src/")
    ]
    if not core:
        print("core-library coverage rows are empty", file=sys.stderr)
        return 1
    covered = sum(row[1] for row in core)
    total = sum(row[2] for row in core)
    percent = covered / total * 100.0 if total else 0.0

    packages: dict[str, list[int]] = defaultdict(lambda: [0, 0])
    for path, file_covered, file_total in rows:
        if path == "facade.mbt":
            package = "facade.mbt"
        elif path.startswith("src/"):
            package = "/".join(path.split("/")[:2])
        else:
            continue
        packages[package][0] += file_covered
        packages[package][1] += file_total

    lines = [
        "# MoonCalc native line coverage",
        "",
        "Scope: `facade.mbt` + `src/**` (core library).",
        "CLI process coverage is checked separately by `scripts/test-cli.py`.",
        "",
        "- Native tests: passed (`moon coverage analyze` exit 0)",
        f"- Core line coverage: **{percent:.2f}%** ({covered}/{total})",
        f"- Required floor: **{args.min:.2f}%**",
        f"- Result: **{'PASS' if percent >= args.min else 'FAIL'}**",
        "",
        "| Package | Lines covered | Lines total | Rate |",
        "| --- | ---: | ---: | ---: |",
    ]
    for package in sorted(packages):
        package_covered, package_total = packages[package]
        rate = package_covered / package_total * 100.0 if package_total else 0.0
        lines.append(
            f"| `{package}` | {package_covered} | {package_total} | {rate:.2f}% |"
        )
    summary = "\n".join(lines) + "\n"
    summary_path = ROOT / "_build" / "coverage-summary.md"
    summary_path.write_text(summary, encoding="utf-8")

    print(summary)
    if percent < args.min:
        print(
            f"core line coverage {percent:.2f}% is below the {args.min:.2f}% floor",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
