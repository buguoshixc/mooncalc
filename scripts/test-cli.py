#!/usr/bin/env python3
"""Process-level integration tests for the native MoonCalc CLI.

The unit suite exercises the library directly. This script covers the shell
contract: argument parsing, exit codes, stdout/stderr, JSON output, file
output, bench gating and the perf command.

Run after `moon build --target native`, or set MOONCALC_BIN to an explicit
binary path.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
FIXTURES = ROOT / "tests" / "fixtures"


class CliFailure(AssertionError):
    pass


def find_cli() -> Path:
    override = os.environ.get("MOONCALC_BIN")
    if override:
        path = Path(override).expanduser()
        if path.is_file():
            return path
        raise CliFailure(f"MOONCALC_BIN does not point to a file: {path}")

    base = ROOT / "_build" / "native" / "debug" / "build" / "buguoshixc" / "mooncalc" / "cmd" / "main"
    for name in ("main.exe", "main"):
        path = base / name
        if path.is_file():
            return path
    raise CliFailure(
        "native CLI not found; run `moon build --target native` first "
        "or set MOONCALC_BIN"
    )


def require(condition: bool, message: str) -> None:
    if not condition:
        raise CliFailure(message)


def require_eq(actual, expected, label: str) -> None:
    if actual != expected:
        raise CliFailure(f"{label}: expected {expected!r}, got {actual!r}")


class CliSuite:
    def __init__(self, binary: Path) -> None:
        self.binary = binary
        self.cases = 0
        self.commands = 0
        self.tmp = Path(tempfile.mkdtemp(prefix="mooncalc-cli-"))

    def run(self, *args: str, timeout: int = 180) -> subprocess.CompletedProcess[str]:
        self.commands += 1
        try:
            return subprocess.run(
                [str(self.binary), *args],
                cwd=ROOT,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
                encoding="utf-8",
                errors="replace",
                timeout=timeout,
            )
        except subprocess.TimeoutExpired as exc:
            raise CliFailure(f"command timed out after {timeout}s: {args!r}") from exc

    def run_json(self, *args: str) -> dict:
        proc = self.run(*args)
        require_eq(proc.returncode, 0, f"exit code for {args!r}")
        require_eq(proc.stderr, "", f"stderr for {args!r}")
        try:
            payload = json.loads(proc.stdout)
        except json.JSONDecodeError as exc:
            raise CliFailure(f"stdout is not JSON for {args!r}: {proc.stdout!r}") from exc
        return payload

    def run_error(self, args: list[str], needle: str) -> None:
        proc = self.run(*args)
        require_eq(proc.returncode, 2, f"exit code for {args!r}")
        output = (proc.stdout or "") + (proc.stderr or "")
        require(needle in output, f"{args!r}: expected {needle!r} in output {output!r}")

    def result_map(self, payload: dict) -> dict[str, dict]:
        require_eq(payload.get("ok"), True, "json.ok")
        require_eq(payload.get("parse_errors"), [], "json.parse_errors")
        results = payload.get("results")
        require(isinstance(results, list), "json.results must be a list")
        return {item["target"]: item for item in results}

    def value_of(self, result: dict):
        value = result.get("value")
        require(isinstance(value, dict), "result.value must be an object")
        return value.get("value")

    def case(self, name: str, fn) -> bool:
        self.cases += 1
        try:
            fn()
        except Exception as exc:  # noqa: BLE001 - test harness prints the cause
            if isinstance(exc, CliFailure):
                print(f"FAIL {name}: {exc}")
            else:
                print(f"FAIL {name}: unexpected {type(exc).__name__}: {exc}")
            return False
        print(f"ok   {name}")
        return True

    def eval_grid_contract(self) -> None:
        payload = self.run_json("eval", "--grid", "tests/fixtures/grid.json")
        results = self.result_map(payload)
        require_eq(self.value_of(results["B1"]), 6, "B1")
        require_eq(self.value_of(results["B2"]), 7, "B2")
        require_eq(self.value_of(results["C2"]), "#DIV/0!", "C2")
        require_eq(results["D1"]["circular"], True, "D1.circular")
        require_eq(self.value_of(results["E3"]), 7, "E3")
        graph = payload.get("graph")
        require(isinstance(graph, dict), "json.graph must be an object for full-grid eval")
        require_eq(graph["precedents"]["B1"], ["A1", "A2"], "precedents.B1")
        require_eq(graph["dependents"]["A1"], ["B1"], "dependents.A1")

    def eval_addr_and_formula(self) -> None:
        payload = self.run_json(
            "eval", "--grid", "tests/fixtures/grid.json", "--addr", "B2"
        )
        results = self.result_map(payload)
        require_eq(list(results), ["B2"], "single target")
        require_eq(self.value_of(results["B2"]), 7, "B2 via --addr")
        require_eq(payload.get("graph"), None, "graph for --addr eval")

        payload = self.run_json(
            "eval",
            "--grid",
            "tests/fixtures/empty.json",
            "--formula",
            "=SUM(1,2,3)*2",
        )
        results = self.result_map(payload)
        require_eq(list(results), ["formula"], "formula target")
        require_eq(self.value_of(results["formula"]), 12, "formula result")

    def eval_now(self) -> None:
        for now, expected in (
            ("45000", 45000),
            ("2025-01-01", 45658),
            ("2025-01-01T12:00:00", 45658.5),
        ):
            payload = self.run_json(
                "eval",
                "--grid",
                "tests/fixtures/empty.json",
                "--formula",
                "=NOW()",
                "--now",
                now,
            )
            results = self.result_map(payload)
            require_eq(self.value_of(results["formula"]), expected, f"--now {now}")

    def eval_iter_and_names(self) -> None:
        payload = self.run_json(
            "eval",
            "--grid",
            "tests/fixtures/grid.json",
            "--iter",
            "3:0.1",
        )
        results = self.result_map(payload)
        require_eq(self.value_of(results["D1"]), 4, "iterative D1")
        require_eq(results["D1"]["circular"], True, "iterative D1.circular")

        payload = self.run_json(
            "eval",
            "--grid",
            "tests/fixtures/grid.json",
            "--formula",
            "=Dbl*7",
            "--names",
            "tests/fixtures/names.json",
        )
        results = self.result_map(payload)
        require_eq(self.value_of(results["formula"]), 14, "named formula")

    def eval_out_file(self) -> None:
        out = self.tmp / "eval-result.json"
        proc = self.run(
            "eval",
            "--grid",
            "tests/fixtures/grid.json",
            "--addr",
            "B2",
            "--out",
            str(out),
        )
        require_eq(proc.returncode, 0, "--out exit code")
        require_eq(proc.stdout, "", "--out must not duplicate JSON on stdout")
        payload = json.loads(out.read_text(encoding="utf-8"))
        results = self.result_map(payload)
        require_eq(self.value_of(results["B2"]), 7, "B2 from file")

    def explain(self) -> None:
        payload = self.run_json(
            "explain", "--grid", "tests/fixtures/grid.json", "--addr", "C2"
        )
        require_eq(payload.get("ok"), True, "explain.ok")
        require_eq(payload.get("target"), "C2", "explain.target")
        require_eq(payload.get("sources"), ["C1"], "explain.sources")
        steps = payload.get("steps")
        require(isinstance(steps, list), "explain.steps must be a list")
        require_eq([step.get("addr") for step in steps], ["C1", "C2"], "explain step order")

    def bench_pass_report(self) -> None:
        report = self.tmp / "bench-report.json"
        proc = self.run(
            "bench",
            "--corpus",
            "tests/fixtures/cli-corpus-ok.json",
            "--fail-under",
            "1.0",
            "--tol",
            "1e-9",
            "--clock-tol",
            "1e-6",
            "--report",
            str(report),
        )
        require_eq(proc.returncode, 0, "bench pass exit code")
        require_eq(proc.stderr, "", "bench pass stderr")
        require("1/1 passed" in proc.stdout, "bench pass summary")
        payload = json.loads(report.read_text(encoding="utf-8"))
        require_eq(payload.get("total"), 1, "report.total")
        require_eq(payload.get("passed"), 1, "report.passed")
        require_eq(payload.get("failures"), [], "report.failures")

    def bench_filter(self) -> None:
        proc = self.run(
            "bench",
            "--corpus",
            "tests/fixtures/cli-corpus-ok.json",
            "--filter",
            "fixture",
        )
        require_eq(proc.returncode, 0, "matching filter exit code")
        require("1/1 passed" in proc.stdout, "matching filter summary")

        proc = self.run(
            "bench",
            "--corpus",
            "tests/fixtures/cli-corpus-ok.json",
            "--filter",
            "does-not-exist",
        )
        require_eq(proc.returncode, 1, "empty filter exit code")
        require("0/0 passed" in proc.stdout, "empty filter summary")

    def bench_fail_gate(self) -> None:
        proc = self.run(
            "bench",
            "--corpus",
            "tests/fixtures/badcorpus/bad.json",
            "--fail-under",
            "1.0",
        )
        require_eq(proc.returncode, 1, "bench gate failure exit code")
        require("0/1 passed" in proc.stdout, "bench failure summary")
        require("FAIL [bad-0001]" in proc.stdout, "bench failure detail")

    def perf_small(self) -> None:
        proc = self.run("perf", "--cells", "1000", "--repeat", "1", timeout=300)
        require_eq(proc.returncode, 0, "perf exit code")
        require_eq(proc.stderr, "", "perf stderr")
        require("OK A1000=1000" in proc.stdout, "perf chain check")
        require("OK D250=1500" in proc.stdout, "perf mixed check")
        require("FAIL" not in proc.stdout, "perf must report no FAIL checks")

    def usage_errors(self) -> None:
        self.run_error([], "usage:")
        self.run_error(["not-a-command"], "unknown command")
        self.run_error(["eval", "--grid"], "missing value for --grid")
        self.run_error(["eval"], "eval requires --grid")
        self.run_error(["explain", "--grid", "tests/fixtures/grid.json"], "explain requires --addr")
        self.run_error(["bench"], "bench requires --corpus")

    def file_errors(self) -> None:
        self.run_error(
            ["eval", "--grid", str(self.tmp / "missing.json")], "cannot read file"
        )
        bad_json = self.tmp / "bad.json"
        bad_json.write_text("{not-json", encoding="utf-8")
        self.run_error(["eval", "--grid", str(bad_json)], "invalid JSON")

    def formula_and_numeric_errors(self) -> None:
        proc = self.run(
            "eval",
            "--grid",
            "tests/fixtures/empty.json",
            "--formula",
            "=1+",
        )
        require_eq(proc.returncode, 2, "invalid formula exit code")
        require('"ok":false' in proc.stdout, "invalid formula JSON payload")
        self.run_error(
            ["eval", "--grid", "tests/fixtures/grid.json", "--tol", "abc"],
            "not a number",
        )
        self.run_error(
            ["eval", "--grid", "tests/fixtures/grid.json", "--now", "abc"],
            "--now must be a serial number or ISO date",
        )

    def iter_errors(self) -> None:
        for value, needle in (
            ("3", "<max_iterations>:<max_change>"),
            ("0:0.1", "max_iterations must be between 1 and 32767"),
            ("40000:0.1", "max_iterations must be between 1 and 32767"),
            ("3:0", "max_change must be finite and positive"),
        ):
            self.run_error(
                ["eval", "--grid", "tests/fixtures/grid.json", "--iter", value],
                needle,
            )

    def perf_bounds(self) -> None:
        self.run_error(
            ["perf", "--cells", "10"], "perf requires --cells >= 1000"
        )
        self.run_error(
            ["perf", "--cells", "1000", "--repeat", "0"],
            "perf requires --repeat >= 1",
        )

    def cleanup(self) -> None:
        import shutil

        shutil.rmtree(self.tmp, ignore_errors=True)


def main() -> int:
    try:
        binary = find_cli()
        suite = CliSuite(binary)
    except CliFailure as exc:
        print(f"CLI integration setup failed: {exc}", file=sys.stderr)
        return 2

    tests = [
        ("eval grid contract", suite.eval_grid_contract),
        ("eval --addr/--formula", suite.eval_addr_and_formula),
        ("eval --now serial/ISO", suite.eval_now),
        ("eval --iter/--names", suite.eval_iter_and_names),
        ("eval --out", suite.eval_out_file),
        ("explain", suite.explain),
        ("bench pass/report", suite.bench_pass_report),
        ("bench filter", suite.bench_filter),
        ("bench fail gate", suite.bench_fail_gate),
        ("perf smoke", suite.perf_small),
        ("usage/command errors", suite.usage_errors),
        ("file/JSON errors", suite.file_errors),
        ("formula/numeric errors", suite.formula_and_numeric_errors),
        ("--iter validation", suite.iter_errors),
        ("perf bounds", suite.perf_bounds),
    ]

    passed = sum(suite.case(name, fn) for name, fn in tests)
    suite.cleanup()
    print(f"CLI integration: {passed}/{len(tests)} cases passed ({suite.commands} commands)")
    return 0 if passed == len(tests) else 1


if __name__ == "__main__":
    raise SystemExit(main())
