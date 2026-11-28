#!/usr/bin/env python3
"""Generate concrete W1 Excel probes without invoking Excel.

The generated TSV is intentionally data-only: every formula is fully expanded and
uses only setup cells A1:H20.  Run from any directory with Python 3.
"""
from __future__ import annotations

import csv
import json
import re
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "corpus/spec/catalog.tsv"
OUTPUT = ROOT / "corpus/probes/w1.tsv"


@dataclass(frozen=True)
class Case:
    formula: str
    setup: str = ""
    mode: str = "normal"
    rows: int = 1
    cols: int = 1
    anchor: str = "F1"


def scalar(formula: str, setup: str = "") -> Case:
    return Case(formula, setup)


def dynamic(formula: str, setup: str = "") -> Case:
    return Case(formula, setup, "dynamic", 1, 1, "F1")


def cse(formula: str, setup: str, rows: int, cols: int = 1) -> Case:
    return Case(formula, setup, "cse", rows, cols, "F1")


def specs(**cells: str) -> str:
    """Build setup from keyword cell names mapped to n:/t:/b:/e:/f:/f2:/blank."""
    return ";".join(f"{addr}={spec}" for addr, spec in cells.items())


def setup_values(column: str, values: list[str], start: int = 1) -> str:
    return ";".join(f"{column}{start+i}={v}" for i, v in enumerate(values))


# ---- Catalog selection -----------------------------------------------------
with CATALOG.open(encoding="utf-8", newline="") as f:
    catalog = list(csv.DictReader(f, delimiter="\t"))
selected = [
    r["name"] for r in catalog
    if r["official_status"] == "registered"
    and r["implemented"] == "no"
    and r["wave"] == "W1"
]
assert len(selected) == 113, len(selected)
assert len(set(selected)) == len(selected)

CASES: dict[str, list[Case]] = {}


# ---- Shared statistical datasets ------------------------------------------
BASIC = specs(A1="n:1", A2="n:2", A3="n:3", A4="n:4", A5="n:5")
GRID = specs(A1="n:1", B1="n:2", C1="n:3",
             A2="n:4", B2="n:5", C2="n:6",
             A3="n:7", B3="n:8", C3="n:9")
LINE_X = setup_values("A", ["n:1", "n:2", "n:3", "n:4"])
LINE_Y = setup_values("B", ["n:3", "n:5", "n:7", "n:9"])
LINE = LINE_X + ";" + LINE_Y


def aggregate_cases(name: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}(1,2,3,4,5)"),
        scalar(f"={f}(A1:A5)", BASIC),
        scalar(f"={f}(A1:C3)", GRID),
        scalar(f"={f}(A1:A3,B1)", specs(A1="n:1", A2="n:2", A3="n:3", B1="n:4")),
        scalar(f"={f}(-5,-1,0,2,8)", specs(A1="blank")),
        scalar(f"={f}(0,0,0,4)"),
        scalar(f"={f}(A1)", specs(A1="n:7")),
        scalar(f"={f}(A1)", specs(A1="t:3")),
        scalar(f"={f}(A1:A2)", specs(A1="t:x", A2="t:y")),
        scalar(f"={f}(A1:A3)", specs(A1="b:1", A2="b:0", A3="n:2")),
        scalar(f"={f}(A1:A4,B1)", specs(A1="n:2", A2="blank", A3="n:4", A4="blank", B1="n:6")),
        scalar(f"={f}(1,A1)", specs(A1="e:#N/A")),
        scalar(f"={f}(A1:C2)", specs(A1="blank", B1="blank", C1="blank", A2="blank", B2="blank", C2="blank")),
        scalar(f"={f}(A1:A2)", specs(A1='f2:=""', A2="n:3")),
        scalar(f"={f}(TRUE,FALSE,2)"),
    ]


for _name in [
    "AVEDEV", "AVERAGEA", "DEVSQ", "GEOMEAN", "HARMEAN", "KURT", "MAXA",
    "MINA", "SKEW", "SKEW.P", "STDEVA", "STDEVPA", "VARA", "VARPA",
]:
    CASES[_name] = aggregate_cases(_name)


# ---- Two-sample and paired statistical functions --------------------------
def paired_cases(name: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}({{1,2,3}},{{2,4,6}})"),
        scalar(f"={f}(A1:A4,B1:B4)", LINE),
        scalar(f"={f}(A1:A4,B1:B4)", setup_values("A", ["n:1", "n:2", "n:3", "n:4"]) + ";" + setup_values("B", ["n:8", "n:6", "n:4", "n:2"])),
        scalar(f"={f}(A1:A4,B1:B4)", setup_values("A", ["n:1", "n:1", "n:2", "n:2"]) + ";" + setup_values("B", ["n:3", "n:5", "n:7", "n:9"])),
        scalar(f"={f}(A1:A4,B1:B3)", LINE + ";B4=n:11"),
        scalar(f"={f}(A1:A4,B1:B4)", setup_values("A", ["t:1", "t:2", "t:3", "t:4"]) + ";" + setup_values("B", ["n:3", "n:5", "n:7", "n:9"])),
        scalar(f'={f}({{"1","2","3"}},{{2,4,6}})'),
        scalar(f"={f}(A1:A3,B1:B3)", setup_values("A", ["b:1", "b:0", "b:1"]) + ";" + setup_values("B", ["b:1", "b:1", "b:0"])),
        scalar(f"={f}(A1:A4,B1:B4)", setup_values("A", ["n:1", "blank", "n:3", "n:4"]) + ";" + setup_values("B", ["n:3", "n:5", "blank", "n:9"])),
        scalar(f"={f}(A1:A4,B1:B4)", setup_values("A", ["e:#N/A", "n:2", "n:3", "n:4"]) + ";" + setup_values("B", ["n:3", "n:5", "n:7", "n:9"])),
        scalar(f"={f}(A1:A4,B1:B4)", LINE + ";B2=e:#DIV/0!"),
        scalar(f"={f}(A1:A4,B1:B4)", setup_values("A", ["n:2", "n:2", "n:2", "n:2"]) + ";" + setup_values("B", ["n:3", "n:5", "n:7", "n:9"])),
        scalar(f"={f}(A1:A4,B1:B4)", LINE + ";B1=n:4;B2=n:4;B3=n:4;B4=n:4"),
        scalar(f"={f}(A1,B1)", specs(A1="n:1", B1="n:3")),
        scalar(f"={f}(A1:B2,C1:D2)", specs(A1="n:1", B1="n:2", A2="n:3", B2="n:4", C1="n:2", D1="n:4", C2="n:6", D2="n:8")),
    ]


for _name in ["CORREL", "COVARIANCE.P", "COVARIANCE.S", "F.TEST", "INTERCEPT", "PEARSON", "RSQ", "SLOPE", "STEYX"]:
    CASES[_name] = paired_cases(_name)


# ---- Distribution functions -----------------------------------------------
# name: (baseline arguments, alternate arguments, first-argument kind,
#        domain-invalid replacement for argument 2, optional trailing arg index)
DIST = {
    "BETA.DIST": (["0.5", "2", "3", "TRUE"], ["0.8", "4", "2", "FALSE"], "x", ["0.5", "0", "3", "TRUE"], None),
    "BETA.INV": (["0.5", "2", "3"], ["0.8", "4", "2"], "p", ["0.5", "0", "3"], None),
    "BINOM.DIST": (["2", "10", "0.3", "TRUE"], ["5", "20", "0.6", "FALSE"], "integer", ["2", "10", "1.2", "TRUE"], None),
    "BINOM.DIST.RANGE": (["10", "0.3", "2", "5"], ["20", "0.6", "3", "8"], "integer", ["10", "0.3", "-1", "5"], 3),
    "BINOM.INV": (["0.5", "10", "0.3"], ["0.8", "20", "0.6"], "p", ["0.5", "10", "1.2"], None),
    "CHISQ.DIST": (["2", "3", "TRUE"], ["5", "8", "FALSE"], "x", ["2", "0", "TRUE"], None),
    "CHISQ.DIST.RT": (["2", "3"], ["5", "8"], "x", ["2", "0"], None),
    "CHISQ.INV": (["0.5", "3"], ["0.8", "8"], "p", ["0.5", "0"], None),
    "CHISQ.INV.RT": (["0.5", "3"], ["0.2", "8"], "p", ["0.5", "0"], None),
    "CONFIDENCE.NORM": (["0.05", "2", "30"], ["0.1", "5", "50"], "p", ["0.05", "2", "0"], None),
    "CONFIDENCE.T": (["0.05", "2", "30"], ["0.1", "5", "50"], "p", ["0.05", "2", "1"], None),
    "EXPON.DIST": (["2", "0.5", "TRUE"], ["5", "2", "FALSE"], "x", ["2", "0", "TRUE"], None),
    "F.DIST": (["2", "3", "5", "TRUE"], ["1", "8", "10", "FALSE"], "x", ["2", "0", "5", "TRUE"], None),
    "F.DIST.RT": (["2", "3", "5"], ["1", "8", "10"], "x", ["2", "0", "5"], None),
    "F.INV": (["0.5", "3", "5"], ["0.8", "8", "10"], "p", ["0.5", "0", "5"], None),
    "F.INV.RT": (["0.5", "3", "5"], ["0.2", "8", "10"], "p", ["0.5", "0", "5"], None),
    "GAMMA.DIST": (["2", "3", "2", "TRUE"], ["5", "5", "1", "FALSE"], "x", ["2", "0", "2", "TRUE"], None),
    "GAMMA.INV": (["0.5", "3", "2"], ["0.8", "5", "1"], "p", ["0.5", "0", "2"], None),
    "HYPGEOM.DIST": (["2", "5", "10", "20", "TRUE"], ["3", "8", "12", "30", "FALSE"], "integer", ["2", "5", "0", "20", "TRUE"], None),
    "LOGNORM.DIST": (["2", "0", "1", "TRUE"], ["5", "1", "2", "FALSE"], "x", ["2", "0", "0", "TRUE"], None),
    "LOGNORM.INV": (["0.5", "0", "1"], ["0.8", "1", "2"], "p", ["0.5", "0", "0"], None),
    "NEGBINOM.DIST": (["2", "5", "0.3", "TRUE"], ["4", "8", "0.6", "FALSE"], "integer", ["2", "0", "0.3", "TRUE"], None),
    "NORM.DIST": (["2", "0", "1", "TRUE"], ["-1", "5", "2", "FALSE"], "x", ["2", "0", "0", "TRUE"], None),
    "NORM.S.DIST": (["1", "TRUE"], ["-2", "FALSE"], "x", ["1", "2"], None),
    "NORM.S.INV": (["0.5"], ["0.9"], "p", ["-1"], None),
    "NORMINV": (["0.5", "0", "1"], ["0.9", "5", "2"], "p", ["0.5", "0", "0"], None),
    "POISSON.DIST": (["2", "3", "TRUE"], ["5", "8", "FALSE"], "integer", ["2", "-1", "TRUE"], None),
    "T.DIST": (["1", "5", "TRUE"], ["2", "10", "FALSE"], "x", ["1", "0", "TRUE"], None),
    "T.DIST.2T": (["1", "5"], ["2", "10"], "x", ["1", "0"], None),
    "T.DIST.RT": (["1", "5"], ["2", "10"], "x", ["1", "0"], None),
    "T.INV": (["0.5", "5"], ["0.9", "10"], "p", ["0.5", "0"], None),
    "T.INV.2T": (["0.05", "5"], ["0.1", "10"], "p", ["0.05", "0"], None),
    "WEIBULL.DIST": (["2", "3", "2", "TRUE"], ["5", "5", "1", "FALSE"], "x", ["2", "0", "2", "TRUE"], None),
}


def call(name: str, args: list[str]) -> str:
    return f"={name}({','.join(args)})"


def distribution_cases(name: str) -> list[Case]:
    base, alt, kind, bad, optional = DIST[name]
    boundary = "0" if kind == "p" else "0"
    upper = "1" if kind == "p" else "20"
    quoted = [f'"{a}"' if re.fullmatch(r"-?\d+(?:\.\d+)?", a) else a for a in base]
    ref_setup = setup_values("A", [f"n:{a}" if re.fullmatch(r"-?\d+(?:\.\d+)?", a) else ("b:1" if a == "TRUE" else "b:0") for a in base])
    ref_args = [f"A{i+1}" for i in range(len(base))]
    if optional is not None:
        extra = base[:optional]
    else:
        # A distinct domain probe from case 11; negative x is useful even for
        # normal distributions whose support includes it.
        first_extra = "2" if kind == "p" else "-1"
        extra = [first_extra, *base[1:]]
    array_vals = {"p": ["n:0.1", "n:0.5", "n:0.9"], "x": ["n:0", "n:1", "n:2"], "integer": ["n:0", "n:1", "n:2"]}[kind]
    return [
        scalar(call(name, base)),
        scalar(call(name, alt)),
        scalar(call(name, [boundary, *base[1:]])),
        scalar(call(name, [upper, *base[1:]])),
        scalar(call(name, quoted)),
        scalar(call(name, ref_args), ref_setup),
        scalar(call(name, ["A1", *base[1:]]), specs(A1="blank")),
        scalar(call(name, ["A1", *base[1:]]), specs(A1=f"t:{base[0]}")),
        scalar(call(name, ["A1", *base[1:]]), specs(A1="e:#N/A")),
        scalar(call(name, [base[0], "A1", *base[2:]]), specs(A1="e:#VALUE!")) if len(base) > 1 else scalar(call(name, ["A1"]), specs(A1="e:#VALUE!")),
        scalar(call(name, bad)),
        scalar(call(name, [base[0], "A1", *base[2:]]), specs(A1="t:bad")) if len(base) > 1 else scalar(call(name, ["A1"]), specs(A1="f:=1/0")),
        scalar(call(name, extra)),
        dynamic(call(name, ["A1:A3", *base[1:]]), setup_values("A", array_vals)),
        scalar(call(name, ["A1:A1" if len(base) == 1 else "A1", *base[1:]]), specs(A1=f"n:{base[0]}")),
    ]


for _name in DIST:
    CASES[_name] = distribution_cases(_name)


# ---- Order statistics, percentiles, and modes -----------------------------
def percentile_cases(name: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}({{1,2,3,4,5}},0.5)"),
        scalar(f"={f}(A1:A5,0.25)", BASIC),
        scalar(f"={f}(A1:A5,0.5)", BASIC),
        scalar(f"={f}(A1:A5,0.75)", BASIC),
        scalar(f"={f}(A1:A5,0)", BASIC),
        scalar(f"={f}(A1:A5,1)", BASIC),
        scalar(f'={f}(A1:A5,"0.5")', BASIC),
        scalar(f"={f}(A1:A5,A6)", BASIC + ";A6=n:0.4"),
        scalar(f"={f}(A1:A5,A6)", BASIC + ";A6=blank"),
        scalar(f"={f}(A1:A5,A6)", BASIC + ";A6=e:#N/A"),
        scalar(f"={f}(A1:A5,0.5)", setup_values("A", ["n:1", "n:2", "n:2", "n:4", "n:8"])),
        scalar(f"={f}(A1:B3,0.5)", GRID),
        scalar(f"={f}(A1:A5,0.5)", specs(A1="n:1", A2="t:2", A3="b:1", A4="blank", A5="n:5")),
        scalar(f"={f}(A1:A5,0.5)", specs(A1="n:1", A2="e:#N/A", A3="n:3", A4="n:4", A5="n:5")),
        scalar(f"={f}(A1:A5,0.5)", specs(A1="blank", A2="blank", A3="blank", A4="blank", A5="blank")),
    ]


for _name in ["PERCENTILE.EXC", "PERCENTILE.INC", "QUARTILE.EXC", "QUARTILE.INC"]:
    CASES[_name] = percentile_cases(_name)


def percentrank_cases(name: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}(2,A1:A5)", BASIC),
        scalar(f"={f}(2.5,A1:A5)", BASIC),
        scalar(f"={f}(2.5,A1:A5,3)", BASIC),
        scalar(f"={f}(0,A1:A5)", BASIC),
        scalar(f"={f}(6,A1:A5)", BASIC),
        scalar(f'={f}("2.5",A1:A5)', BASIC),
        scalar(f"={f}(A6,A1:A5)", BASIC + ";A6=blank"),
        scalar(f"={f}(A6,A1:A5)", BASIC + ";A6=e:#N/A"),
        scalar(f"={f}(2,A1:A5)", specs(A1="n:1", A2="blank", A3="n:3", A4="n:4", A5="n:5")),
        scalar(f"={f}(2,A1:A5)", specs(A1="n:1", A2="t:2", A3="n:3", A4="n:4", A5="n:5")),
        scalar(f"={f}(2,A1:A5)", specs(A1="n:1", A2="e:#N/A", A3="n:3", A4="n:4", A5="n:5")),
        scalar(f"={f}(2,A1:A5)", setup_values("A", ["n:1", "n:2", "n:2", "n:4", "n:5"])),
        scalar(f"={f}(3,A1:B3)", GRID),
        scalar(f"={f}(3,A1:A5)", setup_values("A", ["n:5", "n:1", "n:4", "n:2", "n:3"])),
        scalar(f"={f}(2,A1:A5,0)", BASIC),
    ]


for _name in ["PERCENTRANK.EXC", "PERCENTRANK.INC"]:
    CASES[_name] = percentrank_cases(_name)


def rank_cases(name: str) -> list[Case]:
    f = name
    base = setup_values("A", ["n:10", "n:20", "n:20", "n:30"])
    return [
        scalar(f"={f}(20,A1:A4)", base),
        scalar(f"={f}(20,A1:A4,0)", base),
        scalar(f"={f}(10,A1:A4)", base),
        scalar(f"={f}(30,A1:A4,1)", base),
        scalar(f"={f}(15,A1:A4)", base),
        scalar(f'={f}("20",A1:A4)', base),
        scalar(f"={f}(A5,A1:A4)", base + ";A5=blank"),
        scalar(f"={f}(TRUE,A1:A4)", base),
        scalar(f"={f}(A5,A1:A4)", base + ";A5=e:#N/A"),
        scalar(f"={f}(20,A1:A4)", base + ";A4=e:#N/A"),
        scalar(f"={f}(20,A1:A4)", specs(A1="n:10", A2="n:20", A3="blank", A4="n:30")),
        scalar(f"={f}(20,A1:A4)", specs(A1="n:10", A2="t:20", A3="n:20", A4="n:30")),
        scalar(f"={f}(7,A1:A4)", setup_values("A", ["n:7", "n:7", "n:7", "n:7"])),
        scalar(f"={f}(20,{{10,20,20,30}})"),
        scalar(f"={f}(20,A1:A4,2)", base),
    ]


for _name in ["RANK.AVG", "RANK.EQ"]:
    CASES[_name] = rank_cases(_name)


def extreme_cases(name: str) -> list[Case]:
    f = name
    base = setup_values("A", ["n:3", "n:1", "n:4", "n:1", "n:5"])
    return [
        scalar(f"={f}(A1:A5,1)", base),
        scalar(f"={f}(A1:A5,3)", base),
        scalar(f"={f}(A1:A5,5)", base),
        scalar(f"={f}(A1:A5,0)", base),
        scalar(f"={f}(A1:A5,6)", base),
        scalar(f'={f}(A1:A5,"2")', base),
        scalar(f"={f}(A1:A5,A6)", base + ";A6=blank"),
        scalar(f"={f}(A1:A5,-1)", base),
        scalar(f"={f}(A1:A5,A6)", base + ";A6=e:#N/A"),
        scalar(f"={f}(A1:A5,2)", specs(A1="n:3", A2="e:#N/A", A3="n:4", A4="n:1", A5="n:5")),
        scalar(f"={f}(A1:A5,2)", specs(A1="n:3", A2="t:1", A3="n:4", A4="n:1", A5="n:5")),
        scalar(f"={f}(A1:B3,4)", GRID),
        scalar(f"={f}({{3,1,4,1,5}},2)"),
        scalar(f"={f}(A1:A5,2.9)", base),
        scalar(f"={f}(A1:A5,TRUE)", base),
    ]


for _name in ["LARGE", "SMALL"]:
    CASES[_name] = extreme_cases(_name)


def mode_cases(name: str) -> list[Case]:
    f = name
    multi = name == "MODE.MULT"
    wrap = cse if multi else scalar
    def w(formula: str, setup_data: str = "") -> Case:
        return cse(formula, setup_data, 2, 1) if multi else scalar(formula, setup_data)
    return [
        w(f"={f}({{1,2,2,3}})"),
        w(f"={f}(A1:A6)", setup_values("A", ["n:1", "n:2", "n:2", "n:3", "n:3", "n:3"])),
        w(f"={f}(A1:A5)", BASIC),
        w(f"={f}(A1:A4)", specs(A1="t:x", A2="t:y", A3="t:x", A4="t:z")),
        w(f"={f}(A1:A4)", specs(A1="t:2", A2="t:2", A3="t:3", A4="t:4")),
        w(f"={f}(A1:A4)", specs(A1="b:1", A2="b:0", A3="b:1", A4="b:0")),
        w(f"={f}(A1:A4)", specs(A1="n:1", A2="blank", A3="n:1", A4="blank")),
        w(f"={f}(A1:A4)", specs(A1="e:#N/A", A2="n:1", A3="n:1", A4="n:2")),
        w(f"={f}(A1:B3)", GRID),
        w(f"={f}(A1)", specs(A1="n:7")),
        w(f"={f}(A1:C2)", specs(A1="blank", B1="blank", C1="blank", A2="blank", B2="blank", C2="blank")),
        w(f"={f}({{-1.5,-1.5,0,2.5}})"),
        w(f"={f}(A1:A5)", specs(A1="n:1", A2="t:2", A3="b:1", A4="n:1", A5="blank")),
        w(f"={f}({{2,1,2,3,1}})"),
        w(f"={f}(A1:A3)", specs(A1="n:1", A2="n:2", A3="n:3")),
    ]


for _name in ["MODE.MULT", "MODE.SNGL"]:
    CASES[_name] = mode_cases(_name)


# ---- Conditional aggregates -------------------------------------------------
COND = (
    "A1=t:alpha;B1=n:10;C1=t:x;"
    "A2=t:beta;B2=n:20;C2=t:x;"
    "A3=t:alpha;B3=n:30;C3=t:y;"
    "A4=t:gamma;B4=n:40;C4=t:y;"
    "A5=t:alpha;B5=n:50;C5=t:x;"
    "A6=t:beta;B6=n:60;C6=t:z;"
    "A7=blank;B7=e:#N/A;C7=blank;"
    "A8=t:2;B8=n:2;C8=t:2;A9=b:1;B9=n:5;C9=b:0;"
    "D1=t:alpha;D2=n:30;D3=e:#N/A"
)

CASES["COUNTIFS"] = [
    scalar('=COUNTIFS(A1:A6,"alpha",B1:B6,">=20")', COND),
    scalar('=COUNTIFS(A1:A6,"beta",C1:C6,"x")', COND),
    scalar('=COUNTIFS(A1:A6,"a*",B1:B6,">25",C1:C6,"x")', COND),
    scalar('=COUNTIFS(A1:A6,"alpha",B1:B6,20)', COND),
    scalar('=COUNTIFS(A1:A6,"alpha",B1:B6,"20")', COND),
    scalar('=COUNTIFS(A1:A6,D1,B1:B6,D2)', COND),
    scalar('=COUNTIFS(A1:A6,"",B1:B6,">0")', COND),
    scalar('=COUNTIFS(A1:A6,"<>alpha")', COND),
    scalar('=COUNTIFS(A1:A6,"missing")', COND),
    scalar('=COUNTIFS(A1:A6,D3)', COND),
    scalar('=COUNTIFS(A1:A7,"<>",B1:B7,">0")', COND),
    scalar('=COUNTIFS(A8:A9,"2",B8:B9,">0")', COND),
    scalar('=COUNTIFS(A9:A9,TRUE,B9:B9,5)', COND),
    scalar('=COUNTIFS(A1:A6,"?????",B1:B6,">=20")', COND),
    scalar('=COUNTIFS(A1:A6,"alpha",B1:B5,">0")', COND),
]

CASES["AVERAGEIFS"] = [
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"alpha",C1:C6,"x")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"beta")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"a*",B1:B6,">25")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"alpha",B1:B6,30)', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"alpha",B1:B6,"30")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,D1,B1:B6,">="&D2)', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"<>alpha")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"missing")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,D3)', COND),
    scalar('=AVERAGEIFS(B1:B7,A1:A7,"<>")', COND),
    scalar('=AVERAGEIFS(B8:B9,A8:A9,"2")', COND),
    scalar('=AVERAGEIFS(B9:B9,A9:A9,TRUE)', COND),
    scalar('=AVERAGEIFS(B1:B6,C1:C6,"x",B1:B6,">15")', COND),
    scalar('=AVERAGEIFS(B1:B6,A1:A6,"alpha",B1:B5,">0")', COND),
]

CASES["AVERAGEIF"] = [
    scalar('=AVERAGEIF(A1:A6,"alpha",B1:B6)', COND),
    scalar('=AVERAGEIF(B1:B6,">20")', COND),
    scalar('=AVERAGEIF(A1:A6,"a*",B1:B6)', COND),
    scalar('=AVERAGEIF(B1:B6,">=30",A1:A6)', COND),
    scalar('=AVERAGEIF(A1:A6,D1,B1:B6)', COND),
    scalar('=AVERAGEIF(A1:A6,"",B1:B6)', COND),
    scalar('=AVERAGEIF(A1:A6,"<>alpha",B1:B6)', COND),
    scalar('=AVERAGEIF(A1:A6,"missing",B1:B6)', COND),
    scalar('=AVERAGEIF(A1:A6,D3,B1:B6)', COND),
    scalar('=AVERAGEIF(A8:A9,"2",B8:B9)', COND),
    scalar('=AVERAGEIF(B9:B9,TRUE,B9:B9)', COND),
    scalar('=AVERAGEIF(A1:A7,"<>",B1:B7)', COND),
    scalar('=AVERAGEIF(A1:A7,"alpha",B1:B6)', COND),
    scalar('=AVERAGEIF(A1:A7,"alpha",C1:C7)', COND),
    scalar('=AVERAGEIF(A1:A7,"alpha",B1:B7)', COND.replace("A7=blank", "A7=e:#N/A")),
]

for _name, _op in [("MAXIFS", "MAX"), ("MINIFS", "MIN")]:
    CASES[_name] = [
        scalar(f'={_name}(B1:B6,A1:A6,"alpha",C1:C6,"x")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"beta")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"a*",B1:B6,">25")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"alpha",B1:B6,30)', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"alpha",B1:B6,"30")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,D1,B1:B6,">="&D2)', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"<>alpha")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"missing")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,D3)', COND),
        scalar(f'={_name}(B1:B7,A1:A7,"<>")', COND),
        scalar(f'={_name}(B8:B9,A8:A9,"2")', COND),
        scalar(f'={_name}(B9:B9,A9:A9,TRUE)', COND),
        scalar(f'={_name}(B1:B6,C1:C6,"x",B1:B6,">15")', COND),
        scalar(f'={_name}(B1:B6,A1:A6,"alpha",B1:B5,">0")', COND),
    ]


# ---- Counting blanks -------------------------------------------------------
CASES["COUNTBLANK"] = [
    scalar("=COUNTBLANK(A1:B3)", specs(A1="n:1", A2="blank", A3="n:3", B1="blank", B2="n:5", B3="blank")),
    scalar("=COUNTBLANK(A1:A5)", specs(A1="blank", A2="blank", A3="blank", A4="blank", A5="blank")),
    scalar("=COUNTBLANK(A1)", specs(A1="blank")),
    scalar("=COUNTBLANK(A1)", specs(A1="n:0")),
    scalar("=COUNTBLANK(A1)", specs(A1="t:")),
    scalar("=COUNTBLANK(A1)", specs(A1="t:3")),
    scalar("=COUNTBLANK(A1)", specs(A1="b:0")),
    scalar("=COUNTBLANK(A1)", specs(A1="e:#N/A")),
    scalar("=COUNTBLANK(A1)", specs(A1='f2:=""')),
    scalar("=COUNTBLANK(A1)", specs(A1='f2:="x"')),
    scalar("=COUNTBLANK(A1)", specs(A1="f:=1/0")),
    scalar("=COUNTBLANK(A:A)", specs(A1="n:1", A2="blank", A20="t:x")),
    scalar("=COUNTBLANK((A1:A2,B1:B2))", specs(A1="n:1", A2="blank", B1="blank", B2="n:2")),
    scalar("=COUNTBLANK(H20)", specs(H20="blank")),
    Case("=COUNTBLANK(1:1)", specs(A1="n:1", B1="blank", H1="t:x"), anchor="H20"),
]


# ---- Simple transforms and combinatorial functions ------------------------
def unary_cases(name: str, base: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}(A1)", specs(A1=f"n:{base}")),
        scalar(f"={f}({base})"),
        scalar(f"={f}(0)"),
        scalar(f"={f}(-1)"),
        scalar(f'={f}("0.5")'),
        scalar(f"={f}(A1)", specs(A1="t:0.5")),
        scalar(f"={f}(A1)", specs(A1="blank")),
        scalar(f"={f}(A1)", specs(A1="t:abc")),
        scalar(f"={f}(A1)", specs(A1="e:#N/A")),
        scalar(f"={f}(TRUE)"),
        scalar(f"={f}(FALSE)"),
        dynamic(f"={f}(A1:A3)", setup_values("A", ["n:0.25", "n:0.5", "n:0.75"])),
        scalar(f"={f}(1.5)"),
        scalar(f"={f}(1E+100)"),
        scalar(f"={f}(1E-100)"),
    ]


for _name, _base in {
    "FISHER": "0.5", "FISHERINV": "0.5", "GAMMA": "5", "GAMMALN": "5",
    "GAMMALN.PRECISE": "5", "GAUSS": "1", "PHI": "1",
}.items():
    CASES[_name] = unary_cases(_name, _base)

CASES["STANDARDIZE"] = [
    scalar("=STANDARDIZE(10,5,2)"),
    scalar("=STANDARDIZE(10,5,2)", specs(A1="n:10", B1="n:5", C1="n:2")),
    scalar("=STANDARDIZE(A1,B1,C1)", specs(A1="n:-3", B1="n:5", C1="n:2")),
    scalar("=STANDARDIZE(A1,B1,C1)", specs(A1="t:10", B1="t:5", C1="t:2")),
    scalar("=STANDARDIZE(A1,B1,C1)", specs(A1="blank", B1="n:5", C1="n:2")),
    scalar("=STANDARDIZE(A1,B1,C1)", specs(A1="t:abc", B1="n:5", C1="n:2")),
    scalar("=STANDARDIZE(A1,B1,C1)", specs(A1="e:#N/A", B1="n:5", C1="n:2")),
    scalar("=STANDARDIZE(10,B1,C1)", specs(B1="e:#VALUE!", C1="n:2")),
    scalar("=STANDARDIZE(10,5,C1)", specs(C1="e:#DIV/0!")),
    scalar("=STANDARDIZE(10,5,0)"),
    scalar("=STANDARDIZE(10,5,-2)"),
    scalar("=STANDARDIZE(TRUE,0,1)"),
    scalar("=STANDARDIZE(A1:A3,5,2)", setup_values("A", ["n:1", "n:5", "n:9"]),),
    scalar("=STANDARDIZE(5,5,2)"),
    scalar("=STANDARDIZE(1E+100,0,1E+99)"),
]
CASES["STANDARDIZE"][12] = dynamic(CASES["STANDARDIZE"][12].formula, CASES["STANDARDIZE"][12].setup)


def permutation_cases(name: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}(5,3)"),
        scalar(f"={f}(5,0)"),
        scalar(f"={f}(0,0)"),
        scalar(f"={f}(3,5)"),
        scalar(f"={f}(-1,2)"),
        scalar(f"={f}(5,-1)"),
        scalar(f"={f}(5,6)"),
        scalar(f'={f}("5","3")'),
        scalar(f"={f}(A1,B1)", specs(A1="n:5", B1="n:3")),
        scalar(f"={f}(A1,B1)", specs(A1="t:5", B1="t:3")),
        scalar(f"={f}(A1,B1)", specs(A1="blank", B1="n:3")),
        scalar(f"={f}(A1,B1)", specs(A1="t:abc", B1="n:3")),
        scalar(f"={f}(A1,B1)", specs(A1="e:#N/A", B1="n:3")),
        scalar(f"={f}(5.9,3.9)"),
        scalar(f"={f}(TRUE,FALSE)"),
    ]


for _name in ["PERMUT", "PERMUTATIONA"]:
    CASES[_name] = permutation_cases(_name)


# ---- PROB, TRIMMEAN, Z.TEST, CHISQ.TEST ------------------------------------
PROB_SETUP = "A1=n:0;A2=n:1;A3=n:2;A4=n:3;B1=n:0.1;B2=n:0.2;B3=n:0.3;B4=n:0.4"
CASES["PROB"] = [
    scalar("=PROB(A1:A4,B1:B4,1)", PROB_SETUP),
    scalar("=PROB(A1:A4,B1:B4,1,2)", PROB_SETUP),
    scalar("=PROB(A1:A4,B1:B4,,2)", PROB_SETUP),
    scalar("=PROB(A1:A4,B1:B4,-1,5)", PROB_SETUP),
    scalar("=PROB(A1:A4,B1:B4,4,5)", PROB_SETUP),
    scalar("=PROB(A1:A4,B1:B4,2,1)", PROB_SETUP),
    scalar('=PROB(A1:A4,B1:B4,"1","2")', PROB_SETUP),
    scalar("=PROB(A1:A4,B1:B4,A5,A6)", PROB_SETUP + ";A5=n:1;A6=n:2"),
    scalar("=PROB(A1:A4,B1:B4,A5,A6)", PROB_SETUP + ";A5=blank;A6=blank"),
    scalar("=PROB(A1:A4,B1:B4,A5)", PROB_SETUP + ";A5=e:#N/A"),
    scalar("=PROB(A1:A4,B1:B4,1)", PROB_SETUP + ";B3=e:#N/A"),
    scalar("=PROB(A1:A4,B1:B4,1)", PROB_SETUP.replace("B4=n:0.4", "B4=n:-0.1")),
    scalar("=PROB(A1:A4,B1:B4,1)", PROB_SETUP.replace("B4=n:0.4", "B4=n:1.4")),
    scalar("=PROB(A1:A4,B1:B4,1)", specs(A1="n:0", A2="n:1", A3="n:2", A4="n:3", B1="t:0.1", B2="t:0.2", B3="t:0.3", B4="t:0.4")),
    scalar("=PROB({0,1,2,3},{0.1,0.2,0.3,0.4},1,2)"),
]

TRIM_SETUP = setup_values("A", [f"n:{i}" for i in range(1, 11)])
CASES["TRIMMEAN"] = [
    scalar("=TRIMMEAN(A1:A10,0.2)", TRIM_SETUP),
    scalar("=TRIMMEAN(A1:A10,0.1)", TRIM_SETUP),
    scalar("=TRIMMEAN(A1:A10,0)", TRIM_SETUP),
    scalar("=TRIMMEAN(A1:A10,0.5)", TRIM_SETUP),
    scalar("=TRIMMEAN(A1:A10,1)", TRIM_SETUP),
    scalar('=TRIMMEAN(A1:A10,"0.2")', TRIM_SETUP),
    scalar("=TRIMMEAN(A1:A10,A11)", TRIM_SETUP + ";A11=n:0.2"),
    scalar("=TRIMMEAN(A1:A10,A11)", TRIM_SETUP + ";A11=blank"),
    scalar("=TRIMMEAN(A1:A10,A11)", TRIM_SETUP + ";A11=e:#N/A"),
    scalar("=TRIMMEAN(A1:B5,0.2)", GRID),
    scalar("=TRIMMEAN(A1:A5,0.2)", specs(A1="n:1", A2="t:2", A3="n:3", A4="blank", A5="n:5")),
    scalar("=TRIMMEAN(A1:A5,0.2)", specs(A1="n:1", A2="e:#N/A", A3="n:3", A4="n:4", A5="n:5")),
    scalar("=TRIMMEAN(A1:A5,0.2)", setup_values("A", ["n:7"] * 5)),
    scalar("=TRIMMEAN(A1,0.2)", specs(A1="n:7")),
    scalar("=TRIMMEAN({1,2,3,4,5,6,7,8,9,10},0.2)"),
]

Z_SETUP = setup_values("A", ["n:1", "n:2", "n:3", "n:4", "n:5"])
CASES["Z.TEST"] = [
    scalar("=Z.TEST(A1:A5,3)", Z_SETUP),
    scalar("=Z.TEST(A1:A5,3,2)", Z_SETUP),
    scalar("=Z.TEST(A1:A5,3,0)", Z_SETUP),
    scalar("=Z.TEST(A1:A5,3,-2)", Z_SETUP),
    scalar('=Z.TEST(A1:A5,"3")', Z_SETUP),
    scalar("=Z.TEST(A1:A5,A6)", Z_SETUP + ";A6=n:3"),
    scalar("=Z.TEST(A1:A5,A6)", Z_SETUP + ";A6=blank"),
    scalar("=Z.TEST(A1:A5,A6)", Z_SETUP + ";A6=e:#N/A"),
    scalar("=Z.TEST(A1:A5,3,2)", Z_SETUP + ";A3=e:#N/A"),
    scalar("=Z.TEST(A1:A5,3)", specs(A1="t:1", A2="t:2", A3="t:3", A4="t:4", A5="t:5")),
    scalar("=Z.TEST(A1:A5,3)", specs(A1="b:1", A2="b:0", A3="b:1", A4="b:0", A5="b:1")),
    scalar("=Z.TEST(A1:A5,3)", specs(A1="blank", A2="blank", A3="blank", A4="blank", A5="blank")),
    scalar("=Z.TEST(A1,1)", specs(A1="n:1")),
    scalar("=Z.TEST({1,2,3,4,5},3)"),
    scalar("=Z.TEST(A1:B3,3)", GRID),
]

CHI_BASE = "A1=n:10;B1=n:20;A2=n:20;B2=n:10;C1=n:12;D1=n:18;C2=n:18;D2=n:12"
CASES["CHISQ.TEST"] = [
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE),
    scalar("=CHISQ.TEST({10,20;20,10},{12,18;18,12})"),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("C1=n:12", "C1=n:0")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("A1=n:10", "A1=n:0")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("C1=n:12", "C1=t:12")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("D2=n:12", "D2=e:#N/A")),
    scalar("=CHISQ.TEST(A1:B2,C1:D1)", CHI_BASE),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("D2=n:12", "D2=blank")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("D2=n:12", "D2=n:-12")),
    scalar("=CHISQ.TEST(A1:B1,C1:D1)", CHI_BASE),
    scalar("=CHISQ.TEST(A1,C1)", CHI_BASE),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", specs(A1="blank", B1="blank", A2="blank", B2="blank", C1="n:1", D1="n:1", C2="n:1", D2="n:1")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("D2=n:12", "D2=n:12.5")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("C1=n:12", "C1=e:#VALUE!")),
    scalar("=CHISQ.TEST(A1:B2,C1:D2)", CHI_BASE.replace("A1=n:10", "A1=t:10")),
]


# ---- Regression and forecasting -------------------------------------------
def linear_forecast_cases(name: str) -> list[Case]:
    f = name
    return [
        scalar(f"={f}(6,A1:A4,B1:B4)", LINE),
        scalar(f"={f}(0,A1:A4,B1:B4)", LINE),
        scalar(f"={f}(-2,A1:A4,B1:B4)", LINE),
        scalar(f'={f}("6",A1:A4,B1:B4)', LINE),
        scalar(f"={f}(A5,A1:A4,B1:B4)", LINE + ";A5=n:6"),
        scalar(f"={f}(A5,A1:A4,B1:B4)", LINE + ";A5=blank"),
        scalar(f"={f}(A5,A1:A4,B1:B4)", LINE + ";A5=e:#N/A"),
        scalar(f"={f}(6,A1:A4,B1:B4)", LINE + ";B2=blank"),
        scalar(f"={f}(6,A1:A4,B1:B4)", LINE + ";B2=t:5"),
        scalar(f"={f}(6,A1:A4,B1:B4)", LINE + ";B2=b:1"),
        scalar(f"={f}(6,A1:A4,B1:B4)", LINE + ";B2=e:#N/A"),
        scalar(f"={f}(6,A1:A4,B1:B3)", LINE),
        scalar(f"={f}(6,{{3,5,7,9}},{{1,2,3,4}})"),
        scalar(f"={f}(2,A1,B1)", specs(A1="n:1", B1="n:3")),
        scalar(f"={f}(6,A1:B2,C1:D2)", specs(A1="n:1", B1="n:3", A2="n:2", B2="n:5", C1="n:1", D1="n:2", C2="n:3", D2="n:4")),
    ]


for _name in ["FORECAST", "FORECAST.LINEAR"]:
    CASES[_name] = linear_forecast_cases(_name)


def linest_cases() -> list[Case]:
    y = setup_values("A", ["n:3", "n:5", "n:7", "n:9"])
    x = setup_values("B", ["n:1", "n:2", "n:3", "n:4"])
    xy = y + ";" + x
    x2 = setup_values("C", ["n:2", "n:1", "n:4", "n:3"])
    return [
        cse("=LINEST(A1:A4,B1:B4)", xy, 1, 2),
        cse("=LINEST(A1:A4)", y, 1, 2),
        cse("=LINEST(A1:A4,B1:B4,FALSE)", xy, 1, 1),
        cse("=LINEST(A1:A4,B1:B4,TRUE)", xy, 1, 2),
        cse("=LINEST(A1:A4,B1:B4,,FALSE)", xy, 1, 2),
        cse("=LINEST(A1:A4,B1:B4,,TRUE)", xy, 5, 2),
        cse("=LINEST(A1:A4,B1:B4,FALSE,TRUE)", xy, 5, 2),
        cse("=LINEST(A1:A4,B1:C4)", xy + ";" + x2, 1, 3),
        cse("=LINEST(A1:A4,B1:C4,,TRUE)", xy + ";" + x2, 5, 2),
        cse("=LINEST(A1:A4,B1:B4)", xy.replace("A2=n:5", "A2=blank"), 1, 2),
        cse("=LINEST(A1:A4,B1:B4)", xy.replace("A2=n:5", "A2=t:5"), 1, 2),
        cse("=LINEST(A1:A4,B1:B4)", xy.replace("A2=n:5", "A2=b:1"), 1, 2),
        cse("=LINEST(A1:A4,B1:B4)", xy.replace("A2=n:5", "A2=e:#N/A"), 1, 2),
        cse("=LINEST(A1:A4,B1:B3)", xy, 1, 2),
        cse("=LINEST({3,5,7,9},{1,2,3,4})", "", 1, 2),
    ]


CASES["LINEST"] = linest_cases()


def logest_cases() -> list[Case]:
    y = setup_values("A", ["n:2", "n:4", "n:8", "n:16"])
    x = setup_values("B", ["n:1", "n:2", "n:3", "n:4"])
    xy = y + ";" + x
    x2 = setup_values("C", ["n:2", "n:1", "n:4", "n:3"])
    return [
        cse("=LOGEST(A1:A4,B1:B4)", xy, 1, 2),
        cse("=LOGEST(A1:A4)", y, 1, 2),
        cse("=LOGEST(A1:A4,B1:B4,FALSE)", xy, 1, 1),
        cse("=LOGEST(A1:A4,B1:B4,TRUE)", xy, 1, 2),
        cse("=LOGEST(A1:A4,B1:B4,,FALSE)", xy, 1, 2),
        cse("=LOGEST(A1:A4,B1:B4,,TRUE)", xy, 5, 2),
        cse("=LOGEST(A1:A4,B1:B4,FALSE,TRUE)", xy, 5, 2),
        cse("=LOGEST(A1:A4,B1:C4)", xy + ";" + x2, 1, 3),
        cse("=LOGEST(A1:A4,B1:C4,,TRUE)", xy + ";" + x2, 5, 2),
        cse("=LOGEST(A1:A4,B1:B4)", xy.replace("A2=n:4", "A2=blank"), 1, 2),
        cse("=LOGEST(A1:A4,B1:B4)", xy.replace("A2=n:4", "A2=t:4"), 1, 2),
        cse("=LOGEST(A1:A4,B1:B4)", xy.replace("A2=n:4", "A2=b:1"), 1, 2),
        cse("=LOGEST(A1:A4,B1:B4)", xy.replace("A2=n:4", "A2=n:-4"), 1, 2),
        cse("=LOGEST(A1:A4,B1:B4)", xy.replace("A2=n:4", "A2=e:#N/A"), 1, 2),
        cse("=LOGEST({2,4,8,16},{1,2,3,4})", "", 1, 2),
    ]


CASES["LOGEST"] = logest_cases()


def trend_cases(name: str) -> list[Case]:
    f = name
    ys = ["n:2", "n:4", "n:8", "n:16"] if name == "GROWTH" else ["n:3", "n:5", "n:7", "n:9"]
    xy = setup_values("A", ys) + ";" + setup_values("B", ["n:1", "n:2", "n:3", "n:4"])
    newx = setup_values("C", ["n:5", "n:6"])
    bad = "n:-2" if name == "GROWTH" else "n:-5"
    return [
        cse(f"={f}(A1:A4,B1:B4)", xy, 4, 1),
        cse(f"={f}(A1:A4,B1:B4,C1:C2)", xy + ";" + newx, 2, 1),
        cse(f"={f}(A1:A4,B1:B4,{{5,6,7}})", xy, 1, 3),
        cse(f"={f}(A1:D1,B1:D1)", ";".join(f"{col}1={val}" for col, val in zip("ABCD", ys)) + ";" + ";".join(f"{col}1=n:{i}" for i, col in enumerate("ABCD", 1)), 1, 4),
        cse(f"={f}(A1:A4,B1:B4)", xy.replace("A2=" + ys[1], "A2=blank"), 4, 1),
        cse(f"={f}(A1:A4,B1:B4)", xy.replace("A2=" + ys[1], f"A2=t:{ys[1][2:]}"), 4, 1),
        cse(f"={f}(A1:A4,B1:B4)", xy.replace("B2=n:2", "B2=t:2"), 4, 1),
        cse(f"={f}(A1:A4,B1:B4)", xy.replace("A2=" + ys[1], "A2=b:1"), 4, 1),
        cse(f"={f}(A1:A4,B1:B4)", xy.replace("A2=" + ys[1], "A2=e:#N/A"), 4, 1),
        cse(f"={f}(A1:A4,B1:B4,C1:C2)", xy + ";C1=n:5", 2, 1),
        cse(f"={f}(A1:A4)", setup_values("A", ys), 4, 1),
        cse(f"={f}(A1:A4,B1:B4,,TRUE)", xy, 4, 1),
        cse(f"={f}(A1:A4,B1:B4,,FALSE)", xy, 4, 1),
        cse(f"={f}(A1:A4,B1:B4)", xy.replace("A2=" + ys[1], "A2=" + bad), 4, 1),
        cse(f"={f}(A1,B1)", specs(A1=ys[0], B1="n:1"), 1, 1),
    ]


for _name in ["TREND", "GROWTH"]:
    CASES[_name] = trend_cases(_name)


# ---- ETS forecasting family -------------------------------------------------
ETS_VALUES = setup_values("A", ["n:10", "n:12", "n:11", "n:15", "n:14", "n:18", "n:17", "n:20"])
ETS_TIME = setup_values("B", [f"n:{i}" for i in range(1, 9)])
ETS = ETS_VALUES + ";" + ETS_TIME
ETS_UNSORTED = "A1=n:12;A2=n:10;A3=n:15;A4=n:11;A5=n:18;A6=n:14;A7=n:20;A8=n:17;B1=n:2;B2=n:1;B3=n:4;B4=n:3;B5=n:6;B6=n:5;B7=n:8;B8=n:7"
ETS_DUP = ETS.replace("B8=n:8", "B8=n:7")
ETS_IRREG = ETS.replace("B8=n:8", "B8=n:10")
ETS_MISMATCH = ETS + ";A9=n:22"

CASES["FORECAST.ETS"] = [
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,C1)", ETS + ";C1=n:9"),
    scalar('=FORECAST.ETS(A1:A8,B1:B8,"9")', ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,C1)", ETS + ";C1=blank"),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,C1)", ETS + ";C1=e:#N/A"),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9,0)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9,4)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9,-1)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9,1,0)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9,1,1)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9,1,1,1)", ETS),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9)", ETS_UNSORTED),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9)", ETS_DUP),
    scalar("=FORECAST.ETS(A1:A8,B1:B8,9)", ETS_IRREG),
    scalar("=FORECAST.ETS(A1:A9,B1:B8,9)", ETS_MISMATCH),
]

CASES["FORECAST.ETS.CONFINT"] = [
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.5)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.99)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,1)", ETS),
    scalar('=FORECAST.ETS.CONFINT(A1:A8,B1:B8,"9","0.95")', ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,C1,D1)", ETS + ";C1=n:9;D1=n:0.95"),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,C1,0.95)", ETS + ";C1=blank"),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,C1,0.95)", ETS + ";C1=e:#N/A"),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95,0)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95,4)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95,-1)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95,1,0,1)", ETS),
    scalar("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95)", ETS_DUP),
    scalar("=FORECAST.ETS.CONFINT(A1:A9,B1:B8,9,0.95)", ETS_MISMATCH),
]

CASES["FORECAST.ETS.SEASONALITY"] = [
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,0)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,4)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,-1)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,1,0)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,1,1)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,1,1,1)", ETS),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", ETS_UNSORTED),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", ETS_DUP),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", ETS_IRREG),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A9,B1:B8)", ETS_MISMATCH),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", ETS.replace("A4=n:15", "A4=e:#N/A")),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", ETS.replace("B4=n:4", "B4=e:#N/A")),
    scalar("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", setup_values("A", ["n:5"] * 8) + ";" + ETS_TIME),
    scalar('=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,"4")', ETS),
]

CASES["FORECAST.ETS.STAT"] = [
    scalar(f"=FORECAST.ETS.STAT(A1:A8,B1:B8,{i})", ETS) for i in range(1, 9)
] + [
    scalar("=FORECAST.ETS.STAT(A1:A8,B1:B8,0)", ETS),
    scalar("=FORECAST.ETS.STAT(A1:A8,B1:B8,9)", ETS),
    scalar('=FORECAST.ETS.STAT(A1:A8,B1:B8,"4")', ETS),
    scalar("=FORECAST.ETS.STAT(A1:A8,B1:B8,4,-1)", ETS),
    scalar("=FORECAST.ETS.STAT(A1:A8,B1:B8,4,1,0,1)", ETS),
    scalar("=FORECAST.ETS.STAT(A1:A9,B1:B8,4)", ETS_MISMATCH),
    scalar("=FORECAST.ETS.STAT(A1:A8,B1:B8,4)", ETS_DUP),
]


# ---- Reference and lookup functions ----------------------------------------
CASES["ADDRESS"] = [
    scalar("=ADDRESS(2,3)"),
    scalar("=ADDRESS(2,3,1)"),
    scalar("=ADDRESS(2,3,2)"),
    scalar("=ADDRESS(2,3,3)"),
    scalar("=ADDRESS(2,3,4)"),
    scalar("=ADDRESS(2,3,1,FALSE)"),
    scalar("=ADDRESS(2,3,1,FALSE,\"Data\")"),
    scalar('=ADDRESS("2","3","2")'),
    scalar("=ADDRESS(A1,B1,A2,A3,A4)", specs(A1="n:2", B1="n:3", A2="n:2", A3="b:0", A4="t:Data")),
    scalar("=ADDRESS(A1,B1)", specs(A1="blank", B1="n:3")),
    scalar("=ADDRESS(2,3,)",),
    scalar("=ADDRESS(2,3,TRUE)"),
    scalar("=ADDRESS(2,3,\"2\")"),
    scalar("=ADDRESS(A1,3)", specs(A1="e:#N/A")),
    scalar("=ADDRESS(2,A1)", specs(A1="e:#VALUE!")),
    scalar("=ADDRESS(1048576,16384)"),
    scalar("=ADDRESS(0,1)"),
    scalar("=ADDRESS(1,16385)"),
]
CASES["ADDRESS"] = CASES["ADDRESS"][:15]

CASES["AREAS"] = [
    scalar("=AREAS(A1)"),
    scalar("=AREAS(A1:C3)"),
    scalar("=AREAS((A1:A3,B1:B3))"),
    scalar("=AREAS((A1:A3,B1:B3,C1:C3))"),
    scalar("=AREAS((A1:A3,B1:B3,C1:C3,D1:D3))"),
    scalar("=AREAS((A1,A2,A3,A4,A5))"),
    scalar("=AREAS(A1:A3 A2:A4)"),
    scalar("=AREAS(A:A)"),
    scalar("=AREAS(1:1)"),
    scalar("=AREAS(A1:XFD1048576)"),
    scalar("=AREAS((A1:A3,A1:A3))"),
    scalar('=AREAS(INDIRECT("A1:B2"))'),
    scalar("=AREAS(1)"),
    scalar("=AREAS(A1)", specs(A1="e:#N/A")),
    scalar("=AREAS(OFFSET(A1,0,0,3,3))", specs(A1="blank")),
]


def axis_cases(name: str) -> list[Case]:
    f = name
    row = name == "ROW"
    return [
        scalar(f"={f}()"),
        scalar(f"={f}(A1)", specs(A1="n:7")),
        scalar(f"={f}(D5)", specs(D5="t:x")),
        dynamic(f"={f}(A1:C1)", specs(A1="n:1", B1="n:2", C1="n:3")),
        dynamic(f"={f}(A1:A3)", setup_values("A", ["n:1", "n:2", "n:3"])),
        dynamic(f"={f}((A1,C1))", specs(A1="n:1", C1="n:3")),
        scalar(f"={f}(H20)", specs(H20="blank")),
        scalar(f"={f}(A1048576)" if row else "=COLUMN(XFD1)"),
        scalar(f"={f}(\"A1\")"),
        scalar(f"={f}(A1)", specs(A1="e:#N/A")),
        scalar(f"={f}(A1:B2 C2:C3)"),
        scalar(f"={f}(A1#)", specs(A1="e:#REF!")),
        scalar(f"={f}(20:20)" if row else "=COLUMN(A:A)"),
        scalar(f"=SUM({f}(A1:A3))", BASIC.replace("A4=n:4", "A4=n:4")),
        scalar(f"={f}(1)" if row else "=COLUMN(TRUE)"),
    ]


for _name in ["COLUMN", "ROW"]:
    CASES[_name] = axis_cases(_name)

CASES["FORMULATEXT"] = [
    scalar("=FORMULATEXT(A1)", specs(A1="f:=1+1")),
    scalar("=FORMULATEXT(A1)", specs(A1="f2:=SUM(B1:B2)", B1="n:1", B2="n:2")),
    scalar("=FORMULATEXT(A1)", specs(A1='f:="abc"')),
    scalar("=FORMULATEXT(A1)", specs(A1="f:=NA()")),
    dynamic("=FORMULATEXT(A1:A3)", specs(A1="f:=1+1", A2="f2:=A1*2", A3='f:=""')),
    scalar("=FORMULATEXT(A1)", specs(A1="n:5")),
    scalar("=FORMULATEXT(A1)", specs(A1="t:=1+1")),
    scalar("=FORMULATEXT(A1)", specs(A1="blank")),
    scalar("=FORMULATEXT(A1)", specs(A1="e:#N/A")),
    scalar("=FORMULATEXT(A1)", specs(A1="b:1")),
    dynamic("=FORMULATEXT(A1:B1)", specs(A1="f:=1", B1="f:=2")),
    scalar('=FORMULATEXT("A1")'),
    scalar("=FORMULATEXT(A1)", specs(A1="f:=OFFSET(B1,1,1)", B1="n:3")),
    scalar("=FORMULATEXT(A1)", specs(A1="f2:=XMATCH(2,B1:B3)", B1="n:1", B2="n:2", B3="n:3")),
    scalar("=FORMULATEXT(A1)", specs(A1="f:=SUM({1,2;3,4})")),
]

CASES["INDIRECT"] = [
    scalar('=INDIRECT("A1")', specs(A1="n:7")),
    scalar('=INDIRECT("A"&1)', specs(A1="n:7")),
    scalar('=INDIRECT("R1C1",FALSE)', specs(A1="n:7")),
    scalar('=INDIRECT("Probe!A1")', specs(A1="n:7")),
    scalar('=INDIRECT("$B$2")', specs(B2="t:hello")),
    scalar('=SUM(INDIRECT("A1:A3"))', BASIC),
    scalar('=INDIRECT("Z100")'),
    scalar('=INDIRECT(A1)', specs(A1="t:B2", B2="n:9")),
    scalar('=INDIRECT(A1)', specs(A1="blank")),
    scalar('=INDIRECT(A1)', specs(A1="t:bad ref")),
    scalar('=INDIRECT(A1)', specs(A1="e:#N/A")),
    scalar('=INDIRECT("A0")'),
    scalar('=INDIRECT("A")'),
    Case('=SUM(INDIRECT("1:1"))', specs(A1="n:1", B1="n:2"), anchor="H20"),
    scalar('=INDIRECT("A1:B2")', specs(A1="n:1", B1="n:2", A2="n:3", B2="n:4")),
]
CASES["INDIRECT"][-1] = dynamic(CASES["INDIRECT"][-1].formula, CASES["INDIRECT"][-1].setup)

LOOK = "A1=n:10;B1=t:ten;A2=n:20;B2=t:twenty;A3=n:30;B3=t:thirty;A4=n:40;B4=t:forty"
CASES["LOOKUP"] = [
    scalar('=LOOKUP(20,A1:A4,B1:B4)', LOOK),
    scalar('=LOOKUP(25,A1:A4,B1:B4)', LOOK),
    scalar('=LOOKUP(5,A1:A4,B1:B4)', LOOK),
    scalar('=LOOKUP(45,A1:A4,B1:B4)', LOOK),
    scalar('=LOOKUP(20,A1:A4)', LOOK),
    scalar('=LOOKUP("twenty",A1:A4,B1:B4)', LOOK.replace("A1=n:10", "A1=t:10")),
    scalar('=LOOKUP("t*",A1:A4,B1:B4)', LOOK),
    scalar('=LOOKUP(A5,A1:A4,B1:B4)', LOOK + ";A5=n:25"),
    scalar('=LOOKUP(A5,A1:A4,B1:B4)', LOOK + ";A5=t:25"),
    scalar('=LOOKUP(A5,A1:A4,B1:B4)', LOOK + ";A5=blank"),
    scalar('=LOOKUP(A5,A1:A4,B1:B4)', LOOK + ";A5=e:#N/A"),
    scalar('=LOOKUP(20,A1:A4,B1:B4)', LOOK + ";B3=e:#N/A"),
    scalar('=LOOKUP(20,A1:A4,B1:B4)', LOOK.replace("A3=n:30", "A3=n:15")),
    cse('=LOOKUP(2,{1,2,3;10,20,30})', "", 1, 2),
    scalar('=LOOKUP(25,A1:A4,B1:B3)', LOOK),
]

CASES["OFFSET"] = [
    scalar("=OFFSET(A1,1,1)", specs(A1="n:1", B1="n:2", A2="n:3", B2="n:4")),
    scalar("=OFFSET(A1,0,0)", specs(A1="n:7")),
    scalar("=OFFSET(A1,-1,0)", specs(A1="n:7")),
    scalar("=SUM(OFFSET(A1,0,0,2,2))", specs(A1="n:1", B1="n:2", A2="n:3", B2="n:4")),
    scalar("=ROWS(OFFSET(A1,0,0,3,1))", specs(A1="n:1")),
    scalar("=COLUMNS(OFFSET(A1,0,0,1,4))", specs(A1="n:1")),
    scalar("=OFFSET(A1,0,0,0,1)", specs(A1="n:1")),
    scalar("=OFFSET(A1,0,0,1,0)", specs(A1="n:1")),
    scalar("=OFFSET(A1,0,0,-1,1)", specs(A1="n:1")),
    scalar('=OFFSET(A1,"1","1")', specs(A1="n:1", B1="n:2", A2="n:3", B2="n:4")),
    scalar("=OFFSET(A1,A2,B2)", specs(A1="n:1", A2="n:1", B2="n:1", B1="n:2")),
    scalar("=OFFSET(A1,A2,1)", specs(A1="n:1", A2="blank", B1="n:2")),
    scalar("=OFFSET(A1,A2,1)", specs(A1="n:1", A2="e:#N/A", B1="n:2")),
    scalar("=OFFSET(A1,1048576,1)", specs(A1="n:1")),
    dynamic("=OFFSET(A1:B2,1,1)", specs(A1="n:1", B1="n:2", A2="n:3", B2="n:4", B3="n:5", C2="n:6", C3="n:7")),
]

XLOOK = "A1=n:10;A2=n:20;A3=n:20;A4=n:30;A5=n:40"
XTEXT = "A1=t:Alpha;A2=t:alpine;A3=t:Beta;A4=t:Gamma"
CASES["XMATCH"] = [
    scalar("=XMATCH(20,A1:A5)", XLOOK),
    scalar("=XMATCH(20,A1:A5,0,-1)", XLOOK),
    scalar("=XMATCH(25,A1:A5,1)", XLOOK),
    scalar("=XMATCH(25,A1:A5,-1)", XLOOK),
    scalar('=XMATCH("a*",A1:A4,2)', XTEXT),
    scalar('=XMATCH("Al*",A1:A4,2)', XTEXT),
    scalar('=XMATCH("Alpha~*",A1:A4,2)', XTEXT.replace("A1=t:Alpha", "A1=t:Alpha*")),
    scalar("=XMATCH(99,A1:A5)", XLOOK),
    scalar('=XMATCH("20",A1:A5)', XLOOK),
    scalar("=XMATCH(A6,A1:A5)", XLOOK + ";A6=blank"),
    scalar("=XMATCH(A6,A1:A5)", XLOOK + ";A6=e:#N/A"),
    scalar("=XMATCH(20,A1:A5)", XLOOK.replace("A4=n:30", "A4=e:#N/A")),
    scalar("=XMATCH(4,{5,4,3,2,1},1)"),
    scalar("=XMATCH(35,A1:A5,1,2)", XLOOK),
    scalar("=XMATCH(35,A1:A5,-1,-2)", setup_values("A", ["n:40", "n:30", "n:20", "n:10"])),
    scalar("=XMATCH(20,A1:B2)", specs(A1="n:10", B1="n:20", A2="n:20", B2="n:30")),
]
CASES["XMATCH"] = CASES["XMATCH"][:15]


# ---- T.TEST has three tail modes and permits unequal sample sizes ----------
T1 = setup_values("A", ["n:1", "n:2", "n:3", "n:4"])
T2 = setup_values("B", ["n:2", "n:4", "n:6", "n:8", "n:10"])
CASES["T.TEST"] = [
    scalar("=T.TEST(A1:A4,B1:B5,2)", T1 + ";" + T2),
    scalar("=T.TEST(A1:A4,B1:B5,1)", T1 + ";" + T2),
    scalar("=T.TEST(A1:A4,B1:B4,3)", T1 + ";" + setup_values("B", ["n:2", "n:4", "n:6", "n:8"])),
    scalar('=T.TEST(A1:A4,B1:B5,"2")', T1 + ";" + T2),
    scalar("=T.TEST({1,2,3},{4,5,6},2)"),
    scalar("=T.TEST(A1:A4,B1:B5,0)", T1 + ";" + T2),
    scalar("=T.TEST(A1:A4,B1:B5,4)", T1 + ";" + T2),
    scalar('=T.TEST(A1:A4,B1:B5,"bad")', T1 + ";" + T2),
    scalar("=T.TEST(A1:A4,B1:B5,2)", T1 + ";" + T2 + ";B3=blank"),
    scalar("=T.TEST(A1:A4,B1:B5,2)", T1 + ";" + T2 + ";B3=t:6"),
    scalar("=T.TEST(A1:A4,B1:B5,2)", T1 + ";" + T2 + ";B3=b:1"),
    scalar("=T.TEST(A1:A4,B1:B5,2)", T1 + ";" + T2 + ";B3=e:#N/A"),
    scalar("=T.TEST(A1:A4,B1:B5,2)", T1 + ";" + setup_values("B", ["n:2"] * 5)),
    scalar("=T.TEST(A1,B1,2)", specs(A1="n:1", B1="n:2")),
    scalar("=T.TEST(A1:A4,B1:B5,2)", specs(A1="blank", A2="blank", A3="blank", A4="blank", B1="n:1", B2="n:2", B3="n:3", B4="n:4", B5="n:5")),
]


# ---- Remaining numeric aggregates and frequency distribution --------------
for _name in ["STDEV.P", "STDEV.S", "VAR.P", "VAR.S"]:
    CASES[_name] = aggregate_cases(_name)

FREQ_DATA = setup_values("A", ["n:1", "n:2", "n:2", "n:3", "n:4", "n:5"])
FREQ_BINS = "B1=n:2;B2=n:4"
CASES["FREQUENCY"] = [
    cse("=FREQUENCY(A1:A6,B1:B2)", FREQ_DATA + ";" + FREQ_BINS, 3),
    cse("=FREQUENCY({1,2,2,3,4,5},{2,4})", "", 3),
    cse("=FREQUENCY(A1:A4,B1:B1)", setup_values("A", ["n:1", "n:2", "n:3", "n:4"]) + ";B1=blank", 2),
    cse("=FREQUENCY(A1:A4,B1:B2)", setup_values("A", ["n:0", "n:1", "n:1", "n:1"]) + ";" + FREQ_BINS, 3),
    cse("=FREQUENCY(A1:A4,B1:B2)", setup_values("A", ["n:5", "n:6", "n:7", "n:8"]) + ";" + FREQ_BINS, 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", setup_values("A", ["n:1", "n:2", "n:2", "n:4", "n:4", "n:5"]) + ";" + FREQ_BINS, 3),
    cse("=FREQUENCY(A1:A4,B1:B3)", setup_values("A", ["n:1", "n:2", "n:3", "n:4"]) + ";B1=n:2;B2=n:2;B3=n:4", 4),
    cse("=FREQUENCY(A1:A4,B1:B2)", setup_values("A", ["n:1", "n:2", "n:3", "n:4"]) + ";B1=n:4;B2=n:2", 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", specs(A1="n:1", A2="n:2", A3="blank", A4="n:3", A5="n:4", A6="blank", B1="n:2", B2="n:4"), 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", specs(A1="n:1", A2="t:2", A3="n:2", A4="t:x", A5="n:4", A6="n:5", B1="n:2", B2="n:4"), 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", specs(A1="b:1", A2="b:0", A3="b:1", A4="n:2", A5="n:3", A6="n:4", B1="n:2", B2="n:4"), 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", FREQ_DATA.replace("A3=n:2", "A3=e:#N/A") + ";" + FREQ_BINS, 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", FREQ_DATA + ";" + FREQ_BINS.replace("B2=n:4", "B2=e:#N/A"), 3),
    cse("=FREQUENCY(A1:A4,B1:B2)", setup_values("A", ["n:1", "n:2", "n:3", "n:4"]) + ";B1=blank;B2=blank", 3),
    cse("=FREQUENCY(A1:A6,B1:B2)", specs(A1="blank", A2="blank", A3="blank", A4="blank", A5="blank", A6="blank", B1="n:2", B2="n:4"), 3),
]


# ---- Static syntax checks --------------------------------------------------
# Required/maximum positional argument counts from the English Excel syntax.
ARITIES = {
    "ADDRESS": (1, 5), "AREAS": (1, 1), "AVEDEV": (1, 255),
    "AVERAGEA": (1, 255), "AVERAGEIF": (2, 3), "AVERAGEIFS": (3, 127),
    "BETA.DIST": (4, 4), "BETA.INV": (3, 3), "BINOM.DIST": (4, 4),
    "BINOM.DIST.RANGE": (3, 4), "BINOM.INV": (3, 3), "CHISQ.DIST": (3, 3),
    "CHISQ.DIST.RT": (2, 2), "CHISQ.INV": (2, 2), "CHISQ.INV.RT": (2, 2),
    "CHISQ.TEST": (2, 2), "COLUMN": (0, 1), "CONFIDENCE.NORM": (3, 3),
    "CONFIDENCE.T": (3, 3), "CORREL": (2, 2), "COUNTBLANK": (1, 1),
    "COUNTIFS": (2, 127), "COVARIANCE.P": (2, 2), "COVARIANCE.S": (2, 2),
    "DEVSQ": (1, 255), "EXPON.DIST": (3, 3), "F.DIST": (4, 4),
    "F.DIST.RT": (3, 3), "F.INV": (3, 3), "F.INV.RT": (3, 3),
    "F.TEST": (2, 2), "FISHER": (1, 1), "FISHERINV": (1, 1),
    "FORECAST": (3, 3), "FORECAST.ETS": (3, 6),
    "FORECAST.ETS.CONFINT": (4, 7), "FORECAST.ETS.SEASONALITY": (2, 5),
    "FORECAST.ETS.STAT": (3, 6), "FORECAST.LINEAR": (3, 3),
    "FORMULATEXT": (1, 1), "FREQUENCY": (2, 2), "GAMMA": (1, 1),
    "GAMMA.DIST": (4, 4), "GAMMA.INV": (3, 3), "GAMMALN": (1, 1),
    "GAMMALN.PRECISE": (1, 1), "GAUSS": (1, 1), "GEOMEAN": (1, 255),
    "GROWTH": (1, 4), "HARMEAN": (1, 255), "HYPGEOM.DIST": (5, 5),
    "INDIRECT": (1, 2), "INTERCEPT": (2, 2), "KURT": (1, 255),
    "LARGE": (2, 2), "LINEST": (1, 4), "LOGEST": (1, 4),
    "LOGNORM.DIST": (4, 4), "LOGNORM.INV": (3, 3), "LOOKUP": (2, 3),
    "MAXA": (1, 255), "MAXIFS": (3, 127), "MINA": (1, 255),
    "MINIFS": (3, 127), "MODE.MULT": (1, 255), "MODE.SNGL": (1, 255),
    "NEGBINOM.DIST": (4, 4), "NORM.DIST": (4, 4), "NORM.S.DIST": (2, 2),
    "NORM.S.INV": (1, 1), "NORMINV": (3, 3), "OFFSET": (3, 5),
    "PEARSON": (2, 2), "PERCENTILE.EXC": (2, 2), "PERCENTILE.INC": (2, 2),
    "PERCENTRANK.EXC": (2, 3), "PERCENTRANK.INC": (2, 3), "PERMUT": (2, 2),
    "PERMUTATIONA": (2, 2), "PHI": (1, 1), "POISSON.DIST": (3, 3),
    "PROB": (3, 4), "QUARTILE.EXC": (2, 2), "QUARTILE.INC": (2, 2),
    "RANK.AVG": (2, 3), "RANK.EQ": (2, 3), "ROW": (0, 1), "RSQ": (2, 2),
    "SKEW": (1, 255), "SKEW.P": (1, 255), "SLOPE": (2, 2), "SMALL": (2, 2),
    "STANDARDIZE": (3, 3), "STDEV.P": (1, 255), "STDEV.S": (1, 255),
    "STDEVA": (1, 255), "STDEVPA": (1, 255), "STEYX": (2, 2),
    "T.DIST": (3, 3), "T.DIST.2T": (2, 2), "T.DIST.RT": (2, 2),
    "T.INV": (2, 2), "T.INV.2T": (2, 2), "T.TEST": (3, 3),
    "TREND": (1, 4), "TRIMMEAN": (2, 2), "VAR.P": (1, 255),
    "VAR.S": (1, 255), "VARA": (1, 255), "VARPA": (1, 255),
    "WEIBULL.DIST": (4, 4), "XMATCH": (2, 4), "Z.TEST": (2, 3),
}
assert set(ARITIES) == set(selected), (set(selected) - set(ARITIES), set(ARITIES) - set(selected))


def validate_formula_delimiters(formula: str) -> None:
    stack: list[str] = []
    in_string = False
    pairs = {")": "(", "}": "{"}
    i = 0
    while i < len(formula):
        ch = formula[i]
        if ch == '"':
            if in_string and i + 1 < len(formula) and formula[i + 1] == '"':
                i += 2
                continue
            in_string = not in_string
        elif not in_string:
            if ch in "({":
                stack.append(ch)
            elif ch in ")}":
                assert stack and stack.pop() == pairs[ch], formula
        i += 1
    assert not in_string and not stack, formula


def target_argument_count(formula: str, name: str) -> int:
    match = re.search(rf"(?i)(?<![A-Z0-9_.]){re.escape(name)}\s*\(", formula)
    assert match, (name, formula)
    start = match.end()
    depth, brace_depth, in_string = 0, 0, False
    commas, i = 0, start
    while i < len(formula):
        ch = formula[i]
        if ch == '"':
            if in_string and i + 1 < len(formula) and formula[i + 1] == '"':
                i += 2
                continue
            in_string = not in_string
        elif not in_string:
            if ch == "{": brace_depth += 1
            elif ch == "}": brace_depth -= 1
            elif ch == "(": depth += 1
            elif ch == ")":
                if depth == 0:
                    return 0 if formula[start:i].strip() == "" else commas + 1
                depth -= 1
            elif ch == "," and depth == 0 and brace_depth == 0:
                commas += 1
        i += 1
    raise AssertionError(f"unbalanced target call: {formula}")


# ---- Final coverage and output validation ---------------------------------
missing = [name for name in selected if name not in CASES]
extra = [name for name in CASES if name not in selected]
assert not missing, f"missing generators: {missing}"
assert not extra, f"unexpected generators: {extra}"

rows_out: list[list[str]] = []
for name in selected:
    cases = CASES[name]
    assert len(cases) == 15, f"{name}: {len(cases)} cases"
    assert len(set(cases)) == 15, f"{name}: duplicate complete cases"
    for i, case in enumerate(cases, 1):
        assert case.formula.startswith("="), (name, case)
        validate_formula_delimiters(case.formula)
        assert re.search(rf"(?i)(?<![A-Z0-9_.]){re.escape(name)}\s*\(", case.formula), (name, case.formula)
        nargs = target_argument_count(case.formula, name)
        minimum, maximum = ARITIES[name]
        assert minimum <= nargs <= maximum, (name, nargs, case.formula)
        assert "=NAME()" not in case.formula.upper()
        assert case.mode in {"normal", "dynamic", "cse"}
        assert case.rows >= 1 and case.cols >= 1
        if case.mode != "cse":
            assert case.rows == case.cols == 1
        assert re.fullmatch(r"[A-Z]+[1-9][0-9]*", case.anchor)
        assert json.loads("{}") == {}
        # Validate setup grammar and the A1:H20 restriction, respecting array constants.
        if case.setup:
            depth = 0
            items, buf = [], ""
            for ch in case.setup:
                if ch == "{": depth += 1
                elif ch == "}": depth -= 1
                assert depth >= 0
                if ch == ";" and depth == 0:
                    items.append(buf); buf = ""
                else:
                    buf += ch
            assert depth == 0
            items.append(buf)
            for item in items:
                addr, spec = item.split("=", 1)
                assert re.fullmatch(r"[A-H](?:[1-9]|1[0-9]|20)", addr), (name, addr)
                assert spec == "blank" or spec.startswith(("n:", "t:", "b:", "e:", "f:", "f2:")), (name, spec)
                assert not any(ch in item for ch in "\t\r\n")
        pid = f"w1-{name.lower()}-{i:03d}"
        rows_out.append([pid, case.anchor, case.mode, str(case.rows), str(case.cols), case.formula, case.setup, "{}"])

assert len(rows_out) == 113 * 15
assert len({r[0] for r in rows_out}) == len(rows_out)
assert all(len(r) == 8 for r in rows_out)

OUTPUT.parent.mkdir(parents=True, exist_ok=True)
with OUTPUT.open("w", encoding="utf-8", newline="") as f:
    f.write("# W1 registered/unimplemented catalog functions; concrete Excel 2024 probes.\n")
    f.write("# Columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json\n")
    writer = csv.writer(f, delimiter="\t", lineterminator="\n")
    writer.writerows(rows_out)

counts = Counter(r[0].rsplit("-", 1)[0] for r in rows_out)
print(f"wrote {OUTPUT}: {len(counts)} functions, {len(rows_out)} probes")
