#!/usr/bin/env python3
"""Generate the W3 real-Excel probe specification without invoking Excel.

Input:  corpus/spec/catalog.tsv
Output: corpus/probes/w3.tsv (run_probes3.ps1 v5, eight columns)

The probes intentionally include semantic error results.  Every formula is
syntactically valid; setup is restricted to A1:H20 and the v5 value specs.
"""
from __future__ import annotations

import csv
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "corpus" / "spec" / "catalog.tsv"
OUT = ROOT / "corpus" / "probes" / "w3.tsv"
MIN_PROBES = 15
DYNAMIC = {"MINVERSE", "MMULT", "MUNIT"}
SETUP_RE = re.compile(r"^\$?([A-H])\$?(20|[1-9]|1[0-9])=(.*)$")

# name -> [(formula, setup, optional mode), ...]
CASES: dict[str, list[tuple[str, str, str | None]]] = {}


def add(name: str, formula: str, setup: str = "", mode: str | None = None) -> None:
    assert formula.startswith("="), (name, formula)
    assert "\t" not in formula and "\n" not in formula
    CASES.setdefault(name, []).append((formula, setup, mode))


def add_scalar(
    name: str,
    arguments: list[str],
    extras: list[str] | None = None,
    *,
    ref_number: str = "0.5",
    ref_text: str = "0.5",
    ref_bool: str = "1",
) -> None:
    """A domain-aware scalar family: literals, coercion, cells, errors, formulas."""
    for arg in arguments:
        add(name, f"={name}({arg})")
    for formula in extras or []:
        add(name, formula)
    refs = [
        ("A1", f"n:{ref_number}"),
        ("A1", f"t:{ref_text}"),
        ("A1", f"b:{ref_bool}"),
        ("A1", "blank"),
        ("A1", "e:#N/A"),
        ("A1", "f:=1/4"),
        ("A1", "f2:=1/8"),
        ("A1", "t:not-a-number"),
    ]
    for cell, spec in refs:
        add(name, f"={name}({cell})", f"{cell}={spec}")


# Inverse, direct, and hyperbolic math functions.
add_scalar("ACOS", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "1e-12", '"0.75"'], [
    "=ACOS(1.0000001)", "=ACOS(-1.0000001)", "=ACOS(SQRT(2)/2)",
])
add_scalar("ACOSH", ["1", "2", "0.5", "0", "-1", "1.0001", "10", "1000000", '"2.5"'], [
    "=ACOSH(0.9999999)", "=ACOSH(EXP(1))",
])
add_scalar("ACOT", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", "-1e10", '"2"'], [
    "=ACOT(TAN(0.75))", "=1/ACOT(2)",
])
add_scalar("ACOTH", ["2", "-2", "1", "-1", "0", "1.0001", "-1.0001", "10", "-10", '"2.5"'], [
    "=ACOTH(0.9999999)", "=ACOTH(TANH(0.75))",
])
add_scalar("ASIN", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "1e-12", '"0.25"'], [
    "=ASIN(1.0000001)", "=ASIN(-1.0000001)", "=ASIN(SIN(PI()/6))",
])
add_scalar("ASINH", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", "-1e10", '"2.5"'], [
    "=ASINH(EXP(1))-1", "=ASINH(-EXP(1))+1",
])
add_scalar("ATAN", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", "-1e10", '"2.5"'], [
    "=ATAN(TAN(0.75))", "=ATAN(1)*4-PI()",
])
add_scalar("ATANH", ["0", "0.5", "-0.5", "0.0001", "-0.0001", "0.9999", "-0.9999", "1", "-1", '"0.25"'], [
    "=ATANH(1.0000001)", "=ATANH(TANH(0.75))",
])
add_scalar("COS", ["0", "1", "-1", "PI()/6", "-PI()/3", "0.0001", "-0.0001", "1e10", '"0.75"'], [
    "=COS(PI())", "=COS(PI()/2)", "=COS(RADIANS(60))",
])
add_scalar("COSH", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "10", "-10", '"0.75"'], [
    "=COSH(LN(2))", "=COSH(-ASINH(1))",
])
add_scalar("COT", ["1", "-1", "PI()/6", "-PI()/4", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", '"0.75"'], [
    "=COT(0)", "=COT(PI()/2)", "=COT(0.75)-1/TAN(0.75)",
])
add_scalar("COTH", ["1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "10", "-10", '"0.75"'], [
    "=COTH(0)", "=COTH(0.75)-1/TANH(0.75)", "=COTH(LN(3))",
])
add_scalar("CSC", ["PI()/2", "-PI()/2", "PI()/6", "-PI()/6", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", '"0.75"'], [
    "=CSC(0)", "=CSC(0.75)-1/SIN(0.75)", "=CSC(PI())",
])
add_scalar("CSCH", ["1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "10", "-10", '"0.75"'], [
    "=CSCH(0)", "=CSCH(0.75)-1/SINH(0.75)", "=CSCH(-LN(2))",
])
add_scalar("SIN", ["0", "1", "-1", "PI()/6", "-PI()/3", "0.0001", "-0.0001", "1e10", '"0.75"'], [
    "=SIN(PI())", "=SIN(PI()/2)", "=SIN(RADIANS(30))",
])
add_scalar("SINH", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "10", "-10", '"0.75"'], [
    "=SINH(LN(2))", "=SINH(-ASINH(1))",
])
add_scalar("SEC", ["0", "PI()/4", "-PI()/4", "PI()/6", "-PI()/6", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", '"0.75"'], [
    "=SEC(PI()/2)", "=SEC(0.75)-1/COS(0.75)", "=SEC(-PI()/3)",
])
add_scalar("SECH", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "10", "-10", '"0.75"'], [
    "=SECH(0.75)-1/COSH(0.75)", "=SECH(-LN(2))", "=SECH(1000)",
])
add_scalar("TAN", ["0", "PI()/4", "-PI()/4", "PI()/6", "-PI()/6", "0.5", "-0.5", "0.0001", "-0.0001", "1e10", '"0.75"'], [
    "=TAN(PI()/2)", "=TAN(0.75)-SIN(0.75)/COS(0.75)",
])
add_scalar("TANH", ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "10", "-10", '"0.75"'], [
    "=TANH(1000)", "=TANH(-1000)", "=TANH(ATANH(0.25))",
])
add_scalar("DEGREES", ["0", "PI()", "-PI()", "PI()/2", "-PI()/6", "0.5", "-0.5", "1e-10", "1e10", '"1.5"'], [
    "=DEGREES(RADIANS(180))", "=DEGREES(2*PI())",
])
add_scalar("RADIANS", ["0", "180", "-180", "90", "-45", "0.5", "-0.5", "360", "1e-10", "1e10", '"90"'], [
    "=RADIANS(DEGREES(PI()))", "=RADIANS(270)",
])
add_scalar("EXP", ["0", "1", "-1", "0.5", "-0.5", "LN(2)", "1e-10", "10", "-10", '"0.25"'], [
    "=EXP(709)", "=EXP(710)", "=EXP(LN(10))",
])
add_scalar("SQRTPI", ["0", "1", "2", "0.5", "-0.5", "0.0001", "1e10", '"2.25"'], [
    "=SQRTPI(-1)", "=SQRTPI(PI())", "=SQRTPI(4)^2",
])
add_scalar("SIGN", ["0", "1", "-1", "0.5", "-0.5", "1e-300", "-1e-300", '"2.5"', '"-2.5"'], [
    "=SIGN(1/0)", "=SIGN(-0)", "=SIGN(A1-A1)",
], ref_bool="1")

# Two-coordinate inverse tangent: all quadrants, axes, zero, and coercion.
for x, y in [("1", "1"), ("-1", "1"), ("-1", "-1"), ("1", "-1"), ("0", "1"), ("1", "0"), ("0", "-1"), ("-1", "0"), ("0.5", "-0.5")]:
    add("ATAN2", f"=ATAN2({x},{y})")
for formula, setup in [
    ("=ATAN2(A1,A2)", "A1=n:3;A2=n:4"),
    ("=ATAN2(A1,A2)", "A1=t:3;A2=t:4"),
    ("=ATAN2(A1,A2)", "A1=b:1;A2=b:0"),
    ("=ATAN2(A1,A2)", "A1=blank;A2=n:1"),
    ("=ATAN2(A1,A2)", "A1=n:1;A2=e:#N/A"),
    ("=ATAN2(A1,A2)", "A1=f:=1+2;A2=f2:=3+4"),
    ('=ATAN2("x",1)', ""),
    ("=ATAN2(0,0)", ""),
    ("=DEGREES(ATAN2(1,1))", ""),
    ("=ATAN2(-1,-1)+PI()", ""),
]:
    add("ATAN2", formula, setup)

# Logarithms and combinatorics.
add_scalar("LN", ["1", "EXP(1)", "2", "0.5", "10", "0.0001", "1e10", '"2.5"'], [
    "=LN(0)", "=LN(-1)", "=LN(1+1e-12)", "=EXP(LN(7))",
])
for args in ["8", "8,2", "100,10", "0.125,0.5", "2,10", "16,2", "1,10", '"16",2', "TRUE,2", "2,TRUE"]:
    add("LOG", f"=LOG({args})")
for formula, setup in [
    ("=LOG(A1,3)", "A1=n:27"), ("=LOG(A1,3)", "A1=t:81"),
    ("=LOG(A1,3)", "A1=blank"), ("=LOG(A1,3)", "A1=e:#N/A"),
    ("=LOG(A1,3)", "A1=f:=9*3"), ("=LOG(A1,3)", "A1=f2:=3^4"),
    ("=LOG(0,10)", ""), ("=LOG(-1,10)", ""), ("=LOG(10,1)", ""),
    ("=LOG(10,0)", ""), ("=LOG(10,-2)", ""), ('=LOG("abc",10)', ""),
]:
    add("LOG", formula, setup)
add_scalar("LOG10", ["1", "10", "100", "0.1", "0.0001", "2", "1000000", '"1000"'], [
    "=LOG10(0)", "=LOG10(-1)", "=LOG10(10^6)",
])

for args in ["0", "1", "5", "10", "0.9", "5.9", '"5"', "TRUE"]:
    add("FACT", f"=FACT({args})")
for formula, setup in [
    ("=FACT(A1)", "A1=n:6"), ("=FACT(A1)", "A1=t:7"),
    ("=FACT(A1)", "A1=b:1"), ("=FACT(A1)", "A1=blank"),
    ("=FACT(A1)", "A1=e:#N/A"), ("=FACT(A1)", "A1=f:=3+4"),
    ("=FACT(A1)", "A1=f2:=5+1"), ("=FACT(-1)", ""),
    ("=FACT(-0.5)", ""), ("=FACT(171)", ""), ('=FACT("abc")', ""),
    ("=FACT(5)/PRODUCT(FACT(3),FACT(2))", ""),
]:
    add("FACT", formula, setup)

for args in ["0", "1", "2", "3", "4", "5", "6", "7", "8", "0.9", "7.9", '"8"', "TRUE"]:
    add("FACTDOUBLE", f"=FACTDOUBLE({args})")
for formula, setup in [
    ("=FACTDOUBLE(A1)", "A1=n:9"), ("=FACTDOUBLE(A1)", "A1=t:10"),
    ("=FACTDOUBLE(A1)", "A1=b:1"), ("=FACTDOUBLE(A1)", "A1=blank"),
    ("=FACTDOUBLE(A1)", "A1=e:#N/A"), ("=FACTDOUBLE(A1)", "A1=f:=4+5"),
    ("=FACTDOUBLE(A1)", "A1=f2:=5+5"), ("=FACTDOUBLE(-1)", ""),
    ("=FACTDOUBLE(-0.5)", ""), ("=FACTDOUBLE(302)", ""), ('=FACTDOUBLE("abc")', ""),
    ("=FACTDOUBLE(8)/FACT(4)", ""),
]:
    add("FACTDOUBLE", formula, setup)

for args in ["5,0", "5,1", "5,2", "5,5", "5,6", "5.9,2.9", '"5",2', "TRUE,FALSE"]:
    add("COMBIN", f"=COMBIN({args})")
for formula, setup in [
    ("=COMBIN(A1,A2)", "A1=n:10;A2=n:3"), ("=COMBIN(A1,A2)", "A1=t:10;A2=t:3"),
    ("=COMBIN(A1,A2)", "A1=blank;A2=n:2"), ("=COMBIN(A1,A2)", "A1=e:#N/A;A2=n:2"),
    ("=COMBIN(A1,A2)", "A1=f:=6+4;A2=f2:=2+1"), ("=COMBIN(-1,2)", ""),
    ("=COMBIN(5,-1)", ""), ("=COMBIN(0,0)", ""), ('=COMBIN("abc",2)', ""),
    ("=COMBIN(52,5)", ""),
]:
    add("COMBIN", formula, setup)

for args in ["5,0", "5,1", "5,2", "5,5", "5,6", "5.9,2.9", '"5",2', "TRUE,FALSE"]:
    add("COMBINA", f"=COMBINA({args})")
for formula, setup in [
    ("=COMBINA(A1:A4,2)", "A1=n:1;A2=n:2;A3=t:3;A4=b:1"),
    ("=COMBINA(A1:A4,2)", "A1=n:1;A2=blank;A3=t:x;A4=b:0"),
    ("=COMBINA(A1:A4,2)", "A1=n:1;A2=e:#N/A;A3=n:3;A4=n:4"),
    ("=COMBINA(A1:A2,A3)", "A1=n:1;A2=n:2;A3=f:=1+2"),
    ("=COMBINA(A1:A2,A3)", "A1=n:1;A2=n:2;A3=f2:=2+2"),
    ("=COMBINA(A1:A2,0)", "A1=n:1;A2=n:2"),
    ("=COMBINA(A1:A2,3)", "A1=n:1;A2=n:2"),
    ("=COMBINA(A1:A2,-1)", "A1=n:1;A2=n:2"),
    ("=COMBINA(A1:A2,1.9)", "A1=n:1;A2=n:2"),
    ("=COMBINA(A1:A2,2.9)", "A1=n:1;A2=n:2"),
    ('=COMBINA("abc",2)', ""),
]:
    add("COMBINA", formula, setup)

# Rounding families.
add_scalar("CEILING.MATH", ["0", "1", "-1", "4.3", "-4.3", "0.1", "-0.1", "2.5", "-2.5", '"4.3"'], [
    "=CEILING.MATH(4.3,1)", "=CEILING.MATH(-4.3,1)", "=CEILING.MATH(4.3,2)",
    "=CEILING.MATH(-4.3,2)", "=CEILING.MATH(-4.3,-2)", "=CEILING.MATH(4.3,0.5)",
    "=CEILING.MATH(6,1,1)", "=CEILING.MATH(-6,1,1)", "=CEILING.MATH(4.3,2,1)",
], ref_number="4.3", ref_text="4.3")
add_scalar("CEILING.PRECISE", ["0", "1", "-1", "4.3", "-4.3", "0.1", "-0.1", "2.5", "-2.5", '"4.3"'], [
    "=CEILING.PRECISE(4.3,1)", "=CEILING.PRECISE(-4.3,1)", "=CEILING.PRECISE(4.3,2)",
    "=CEILING.PRECISE(-4.3,2)", "=CEILING.PRECISE(-4.3,-2)", "=CEILING.PRECISE(4.3,0.5)",
    "=CEILING.PRECISE(-4.3,0.5)", "=CEILING.PRECISE(6,0)",
], ref_number="4.3", ref_text="4.3")
add_scalar("FLOOR.MATH", ["0", "1", "-1", "4.3", "-4.3", "0.1", "-0.1", "2.5", "-2.5", '"4.3"'], [
    "=FLOOR.MATH(4.3,1)", "=FLOOR.MATH(-4.3,1)", "=FLOOR.MATH(4.3,2)",
    "=FLOOR.MATH(-4.3,2)", "=FLOOR.MATH(-4.3,-2)", "=FLOOR.MATH(4.3,0.5)",
    "=FLOOR.MATH(6,1,1)", "=FLOOR.MATH(-6,1,1)", "=FLOOR.MATH(4.3,2,1)",
], ref_number="4.3", ref_text="4.3")
add_scalar("FLOOR.PRECISE", ["0", "1", "-1", "4.3", "-4.3", "0.1", "-0.1", "2.5", "-2.5", '"4.3"'], [
    "=FLOOR.PRECISE(4.3,1)", "=FLOOR.PRECISE(-4.3,1)", "=FLOOR.PRECISE(4.3,2)",
    "=FLOOR.PRECISE(-4.3,2)", "=FLOOR.PRECISE(-4.3,-2)", "=FLOOR.PRECISE(4.3,0.5)",
    "=FLOOR.PRECISE(-4.3,0.5)", "=FLOOR.PRECISE(6,0)",
], ref_number="4.3", ref_text="4.3")
add_scalar("ISO.CEILING", ["0", "1", "-1", "4.3", "-4.3", "0.1", "-0.1", "2.5", "-2.5", '"4.3"'], [
    "=ISO.CEILING(4.3,1)", "=ISO.CEILING(-4.3,1)", "=ISO.CEILING(4.3,2)",
    "=ISO.CEILING(-4.3,2)", "=ISO.CEILING(-4.3,-2)", "=ISO.CEILING(4.3,0.5)",
    "=ISO.CEILING(-4.3,0.5)", "=ISO.CEILING(6,0)",
], ref_number="4.3", ref_text="4.3")
add_scalar("EVEN", ["0", "1", "-1", "2", "-2", "1.1", "-1.1", "2.1", "-2.1", '"3.1"'], [
    "=EVEN(0.0001)", "=EVEN(-0.0001)", "=EVEN(TRUE)", "=EVEN(A1-A1)",
], ref_number="3.1", ref_text="3.1")
add_scalar("ODD", ["0", "1", "-1", "2", "-2", "1.1", "-1.1", "2.1", "-2.1", '"3.1"'], [
    "=ODD(0.0001)", "=ODD(-0.0001)", "=ODD(TRUE)", "=ODD(A1-A1)",
], ref_number="3.1", ref_text="3.1")
for args in ["0,1", "1,1", "-1,1", "10,5", "-10,5", "1.3,0.2", "-1.3,0.2", "2.5,1", "-2.5,1", '"6.4","0.2"', "TRUE,1", "6,0", "10,-5", "-10,-5", "0,0", "1.3,-0.2"]:
    add("MROUND", f"=MROUND({args})")
for formula, setup in [
    ("=MROUND(10,6)", ""), ("=MROUND(-10,6)", ""), ("=MROUND(10,-6)", ""),
    ("=MROUND(-10,-6)", ""), ("=MROUND(6.4,0.2)", ""), ("=MROUND(5,2)", ""),
    ("=MROUND(-5,2)", ""), ("=MROUND(5,0)", ""),
    ("=MROUND(6.05,0.1)", ""), ("=MROUND(7.05,0.1)", ""),
    ("=MROUND(A1,A2)", "A1=n:6.4;A2=n:0.2"),
    ("=MROUND(A1,A2)", "A1=t:6.4;A2=t:0.2"),
    ("=MROUND(A1,A2)", "A1=b:1;A2=n:2"),
    ("=MROUND(A1,A2)", "A1=blank;A2=n:1"),
    ("=MROUND(A1,A2)", "A1=e:#N/A;A2=n:2"),
    ("=MROUND(A1,A2)", "A1=n:6.4;A2=e:#N/A"),
    ("=MROUND(A1,A2)", "A1=f:=3+3.4;A2=f2:=0.1+0.1"),
    ("=MROUND(A1,A2)", "A1=t:abc;A2=n:1"),
]:
    add("MROUND", formula, setup)
add_scalar("TRUNC", ["0", "1", "-1", "4.9", "-4.9", "0.99", "-0.99", "123.456", "-123.456", '"4.9"'], [
    "=TRUNC(4.9,0)", "=TRUNC(-4.9,0)", "=TRUNC(123.456,2)", "=TRUNC(-123.456,2)",
    "=TRUNC(123.456,-1)", "=TRUNC(-123.456,-1)", "=TRUNC(1.5,1.9)",
], ref_number="123.456", ref_text="123.456")
for args in ["5,2", "-5,2", "5,-2", "-5,-2", "5.9,2.9", "-5.9,2.9", "0,3", "1,2", '"5",2', "TRUE,FALSE"]:
    add("QUOTIENT", f"=QUOTIENT({args})")
for formula, setup in [
    ("=QUOTIENT(5,0)", ""), ("=QUOTIENT(10,3)", ""), ("=QUOTIENT(-10,3)", ""),
    ("=QUOTIENT(10,-3)", ""),
    ("=QUOTIENT(A1,A2)", "A1=n:5;A2=n:2"),
    ("=QUOTIENT(A1,A2)", "A1=t:5;A2=t:2"),
    ("=QUOTIENT(A1,A2)", "A1=b:1;A2=n:2"),
    ("=QUOTIENT(A1,A2)", "A1=blank;A2=n:1"),
    ("=QUOTIENT(A1,A2)", "A1=e:#N/A;A2=n:2"),
    ("=QUOTIENT(A1,A2)", "A1=n:5;A2=e:#N/A"),
    ("=QUOTIENT(A1,A2)", "A1=f:=4+1;A2=f2:=1+1"),
    ("=QUOTIENT(A1,A2)", "A1=t:abc;A2=n:1"),
]:
    add("QUOTIENT", formula, setup)

# GCD/LCM and multinomial.
for name, args in [
    ("GCD", ["0,0", "0,5", "5,0", "12,18", "-12,18", "12.9,18.1", "12,18,24", "7,13", '"12",18', "TRUE,6"]),
    ("LCM", ["0,0", "0,5", "5,0", "12,18", "-12,18", "12.9,18.1", "12,18,24", "7,13", '"12",18', "TRUE,6"]),
]:
    for arg in args:
        add(name, f"={name}({arg})")
    for formula, setup in [
        (f"={name}(A1:A4)", "A1=n:12;A2=n:18;A3=n:24;A4=n:30"),
        (f"={name}(A1:A4)", "A1=n:12;A2=blank;A3=t:18;A4=b:1"),
        (f"={name}(A1:A4)", "A1=n:12;A2=e:#N/A;A3=n:18;A4=n:24"),
        (f"={name}(A1,A2)", "A1=f:=6+6;A2=f2:=9+9"),
        (f"={name}(A1:A2,6)", "A1=n:4;A2=n:10"),
        (f'={name}("abc",6)', ""),
    ]:
        add(name, formula, setup)

for args in ["2", "2,3", "2,3,4", "0,3", "3,0", "2.9,3.9", "-1,2", '"2",3', "TRUE,FALSE"]:
    add("MULTINOMIAL", f"=MULTINOMIAL({args})")
for formula, setup in [
    ("=MULTINOMIAL(A1:A4)", "A1=n:2;A2=n:3;A3=n:4;A4=n:5"),
    ("=MULTINOMIAL(A1:A4)", "A1=n:2;A2=blank;A3=t:4;A4=b:1"),
    ("=MULTINOMIAL(A1:A4)", "A1=n:2;A2=e:#N/A;A3=n:4;A4=n:5"),
    ("=MULTINOMIAL(A1:A2)", "A1=f:=1+1;A2=f2:=2+1"),
    ("=MULTINOMIAL(A1:B2)", "A1=n:1;A2=n:2;B1=n:3;B2=n:4"),
    ("=MULTINOMIAL(A1:A2,3)", "A1=n:1;A2=n:2"),
    ("=MULTINOMIAL(1,1,2)", ""),
]:
    add("MULTINOMIAL", formula, setup)

# Roman/Arabic and base notation.
for arg in ['"I"', '"IV"', '"IX"', '"XLII"', '"MCMXCIX"', '"MMXXVI"', '"mcmxcix"', '"DCCCLXXXVIII"', '""', '"0"', '"IIII"', '"VX"', '"ABC"', "1", "TRUE"]:
    add("ARABIC", f"=ARABIC({arg})")
for formula, setup in [
    ("=ARABIC(A1)", "A1=t:XIV"), ("=ARABIC(A1)", "A1=t: mmxxiv "),
    ("=ARABIC(A1)", "A1=n:14"), ("=ARABIC(A1)", "A1=blank"),
    ("=ARABIC(A1)", "A1=e:#N/A"), ("=ARABIC(A1)", "A1=f:=\"X\"&\"IV\""),
    ("=ARABIC(A1)", "A1=f2:=\"M\"&\"M\""), ("=ARABIC(\"IIIIIIII\")", ""),
    ("=ARABIC(\"MMMM\")", ""), ("=ARABIC(\"IC\")", ""), ("=ARABIC(\"I I\")", ""),
]:
    add("ARABIC", formula, setup)

for args in ["0,2", "1,2", "10,2", "255,16", "35,36", "36,36", "100,10", "-255,16", "255.9,16", "0,2,8", "10,2,8", "-10,16,4", '"10",2', "TRUE,2", "2,1", "2,37"]:
    add("BASE", f"=BASE({args})")
for formula, setup in [
    ("=BASE(A1,16,4)", "A1=n:255"), ("=BASE(A1,16,4)", "A1=t:255"),
    ("=BASE(A1,16,4)", "A1=b:1"), ("=BASE(A1,16,4)", "A1=blank"),
    ("=BASE(A1,16,4)", "A1=e:#N/A"), ("=BASE(A1,16,4)", "A1=f:=255+0"),
    ("=BASE(A1,16,4)", "A1=f2:=250+5"), ("=BASE(A1,2,256)", "A1=n:1"),
    ("=BASE(255,16,256)", ""), ("=BASE(-255,16,1)", ""), ("=BASE(255,16,-1)", ""),
]:
    add("BASE", formula, setup)

for args in ['"101",2', '"-101",2', '"FF",16', '"Z",36', '"z",36', '"0",2', '"10",2', '"10",16', '"1.9",10', '"",10', '"G",16', '"2",1', '"2",37', "101,10", "TRUE,2"]:
    add("DECIMAL", f"=DECIMAL({args})")
for formula, setup in [
    ("=DECIMAL(A1,16)", "A1=t:FF"), ("=DECIMAL(A1,2)", "A1=t:1010"),
    ("=DECIMAL(A1,10)", "A1=n:123"), ("=DECIMAL(A1,10)", "A1=b:1"),
    ("=DECIMAL(A1,10)", "A1=blank"), ("=DECIMAL(A1,10)", "A1=e:#N/A"),
    ("=DECIMAL(A1,16)", "A1=f:=\"F\"&\"F\""), ("=DECIMAL(A1,2)", "A1=f2:=\"10\"&\"10\""),
    ("=DECIMAL(\"-\"&\"FF\",16)", ""), ("=DECIMAL(\"  FF  \",16)", ""),
    ("=DECIMAL(\"1E2\",16)", ""),
]:
    add("DECIMAL", formula, setup)

for num, formulas in {
    "I": ["I", "II", "IV", "IX", "XIV", "XLII", "XCIX", "CDXLIV", "MCMXCIX", "MMXXVI", "MMMCMXCIX"],
    "classic": [1, 4, 9, 14, 40, 90, 400, 944, 1999, 2026, 3999],
}.items():
    if num == "I":
        for value in formulas:
            add("ROMAN", f'=ROMAN({value})' if isinstance(value, str) else f"=ROMAN({value})")
    else:
        for value in formulas:
            add("ROMAN", f"=ROMAN({value})")
for args in ["0", "-1", "3999.9", "4000", '"14"', "TRUE", "14,1", "14,2", "14,3", "14,4", "4,0", "9,0", "40,0", "90,0", "400,0", "14,-1", "14,5"]:
    add("ROMAN", f"=ROMAN({args})")
for formula, setup in [
    ("=ROMAN(A1)", "A1=n:2026"), ("=ROMAN(A1)", "A1=t:14"),
    ("=ROMAN(A1)", "A1=b:1"), ("=ROMAN(A1)", "A1=blank"),
    ("=ROMAN(A1)", "A1=e:#N/A"), ("=ROMAN(A1)", "A1=f:=7*2"),
    ("=ROMAN(A1)", "A1=f2:=1000+24"), ('=ROMAN("abc")', ""),
]:
    add("ROMAN", formula, setup)

# Engineering special functions.
def add_bessel(name: str, x_values: list[str], extras: list[str]) -> None:
    for x, n in x_values:
        add(name, f"={name}({x},{n})")
    for formula in extras:
        add(name, formula)
    for formula, setup in [
        (f"={name}(A1,A2)", "A1=n:1.5;A2=n:2"),
        (f"={name}(A1,A2)", "A1=t:1.5;A2=t:2"),
        (f"={name}(A1,A2)", "A1=n:1.5;A2=t:2"),
        (f"={name}(A1,A2)", "A1=blank;A2=n:0"),
        (f"={name}(A1,A2)", "A1=n:1.5;A2=e:#N/A"),
        (f"={name}(A1,A2)", "A1=f:=3/2;A2=f2:=1+1"),
        (f"={name}(A1,A2)", "A1=t:abc;A2=n:1"),
        (f"={name}(1.5,-1)", ""),
        (f"={name}(A1,A2)", "A1=e:#N/A;A2=n:1"),
    ]:
        add(name, formula, setup)

add_bessel("BESSELI", [("0", "0"), ("1.9", "2"), ("0.5", "0"), ("-1", "2"), ("5", "3"), ("0", "2"), ("1", "0"), ("2.5", "1.9"), ('"1.5"', "2")], [
    "=BESSELI(10,0)", "=BESSELI(-2.5,3)", "=BESSELI(1,1.9)",
])
add_bessel("BESSELJ", [("0", "0"), ("1.9", "2"), ("0.5", "0"), ("5", "3"), ("0", "2"), ("1", "0"), ("2.5", "1.9"), ('"1.5"', "2")], [
    "=BESSELJ(-1,2)", "=BESSELJ(10,0)", "=BESSELJ(1,1.9)",
])
add_bessel("BESSELK", [("1.5", "1"), ("0.5", "0"), ("5", "3"), ("1", "2"), ("2.5", "1.9"), ('"1.5"', "2")], [
    "=BESSELK(0,1)", "=BESSELK(-1,1)", "=BESSELK(10,0)", "=BESSELK(1,1.9)",
])
add_bessel("BESSELY", [("1.5", "1"), ("0.5", "0"), ("5", "3"), ("1", "2"), ("2.5", "1.9"), ('"1.5"', "2")], [
    "=BESSELY(0,1)", "=BESSELY(-1,1)", "=BESSELY(10,0)", "=BESSELY(1,1.9)",
])

for name in ["BITAND", "BITOR", "BITXOR"]:
    for a, b in [("0", "0"), ("5", "3"), ("13", "25"), ("1", "5"), ("1099511627776", "1099511627777"), ("281474976710655", "281474976710655"), ('"5"', '"3"')]:
        add(name, f"={name}({a},{b})")
    for formula, setup in [
        (f"={name}(A1,A2)", "A1=n:5;A2=n:3"),
        (f"={name}(A1,A2)", "A1=t:5;A2=t:3"),
        (f"={name}(A1,A2)", "A1=b:1;A2=n:3"),
        (f"={name}(A1,A2)", "A1=blank;A2=n:3"),
        (f"={name}(A1,A2)", "A1=e:#N/A;A2=n:3"),
        (f"={name}(A1,A2)", "A1=f:=4+1;A2=f2:=2+1"),
        (f'={name}("abc",3)', ""),
        (f"={name}(-1,5)", ""),
        (f"={name}(5.5,3)", ""),
        (f"={name}(281474976710656,1)", ""),
        (f"={name}(0,281474976710655)", ""),
    ]:
        add(name, formula, setup)

for name in ["BITLSHIFT", "BITRSHIFT"]:
    for number, shift in [("1", "1"), ("1", "-1"), ("5", "2"), ("5", "-2"), ("0", "10"), ("1099511627776", "1"), ("281474976710655", "0"), ("281474976710655", "-1"), ("5", "0"), ('"5"', '"2"')]:
        add(name, f"={name}({number},{shift})")
    for formula, setup in [
        (f"={name}(A1,A2)", "A1=n:5;A2=n:2"),
        (f"={name}(A1,A2)", "A1=t:5;A2=t:2"),
        (f"={name}(A1,A2)", "A1=b:1;A2=n:1"),
        (f"={name}(A1,A2)", "A1=blank;A2=n:1"),
        (f"={name}(A1,A2)", "A1=e:#N/A;A2=n:1"),
        (f"={name}(A1,A2)", "A1=f:=4+1;A2=f2:=1+1"),
        (f"={name}(-1,0)", ""),
        (f"={name}(5.5,1)", ""),
        (f"={name}(5,53)", ""),
        (f"={name}(5,-53)", ""),
        (f"={name}(5,1.9)", ""),
        (f'={name}("abc",1)', ""),
    ]:
        add(name, formula, setup)

# Signed radix conversion families.
for name, formulas in {
    "BIN2DEC": [
        "=BIN2DEC(0)", "=BIN2DEC(1)", "=BIN2DEC(10)", "=BIN2DEC(1100100)",
        "=BIN2DEC(1111111111)", "=BIN2DEC(1000000000)", '=BIN2DEC("101")',
        '=BIN2DEC("0000000001")', "=BIN2DEC(1012)", "=BIN2DEC(10000000000)",
        '=BIN2DEC("")', '=BIN2DEC("abc")', "=BIN2DEC(TRUE)", "=BIN2DEC(-1)",
    ],
    "BIN2HEX": [
        "=BIN2HEX(0)", "=BIN2HEX(1)", "=BIN2HEX(1110)", "=BIN2HEX(11111011,4)",
        "=BIN2HEX(1111111111)", '=BIN2HEX("101",4)', "=BIN2HEX(1012)",
        "=BIN2HEX(10000000000)", "=BIN2HEX(1,0)", "=BIN2HEX(1,11)",
        '=BIN2HEX("")', '=BIN2HEX("abc")', "=BIN2HEX(TRUE,4)", "=BIN2HEX(-1,4)",
    ],
    "BIN2OCT": [
        "=BIN2OCT(0)", "=BIN2OCT(1)", "=BIN2OCT(1100100)", "=BIN2OCT(1001,3)",
        "=BIN2OCT(1111111111)", '=BIN2OCT("101",4)', "=BIN2OCT(1012)",
        "=BIN2OCT(10000000000)", "=BIN2OCT(1,0)", "=BIN2OCT(1,11)",
        '=BIN2OCT("")', '=BIN2OCT("abc")', "=BIN2OCT(TRUE,4)", "=BIN2OCT(-1,4)",
    ],
    "DEC2BIN": [
        "=DEC2BIN(0)", "=DEC2BIN(9,4)", "=DEC2BIN(10)", "=DEC2BIN(-100)",
        "=DEC2BIN(511)", "=DEC2BIN(-512)", "=DEC2BIN(512)", "=DEC2BIN(-513)",
        "=DEC2BIN(9.9,4)", "=DEC2BIN(-9.9,4)", '=DEC2BIN("9",4)',
        "=DEC2BIN(TRUE,4)", "=DEC2BIN(9,0)", "=DEC2BIN(9,11)", '=DEC2BIN("abc")',
    ],
    "DEC2HEX": [
        "=DEC2HEX(0)", "=DEC2HEX(100,4)", "=DEC2HEX(-54)", "=DEC2HEX(255)",
        "=DEC2HEX(-1)", "=DEC2HEX(549755813887)", "=DEC2HEX(549755813888)",
        "=DEC2HEX(-549755813888)", "=DEC2HEX(-549755813889)", "=DEC2HEX(100.9,4)",
        '=DEC2HEX("100",4)', "=DEC2HEX(TRUE,4)", "=DEC2HEX(1,0)", "=DEC2HEX(1,11)",
    ],
    "DEC2OCT": [
        "=DEC2OCT(0)", "=DEC2OCT(58,3)", "=DEC2OCT(-100)", "=DEC2OCT(255)",
        "=DEC2OCT(-1)", "=DEC2OCT(536870911)", "=DEC2OCT(536870912)",
        "=DEC2OCT(-536870912)", "=DEC2OCT(-536870913)", "=DEC2OCT(58.9,3)",
        '=DEC2OCT("58",3)', "=DEC2OCT(TRUE,3)", "=DEC2OCT(1,0)", "=DEC2OCT(1,11)",
    ],
    "HEX2BIN": [
        '=HEX2BIN("F",8)', '=HEX2BIN("B7")', '=HEX2BIN("0",8)',
        '=HEX2BIN("1",1)', '=HEX2BIN("FF",1)', '=HEX2BIN("FFFFFFFFFF")',
        '=HEX2BIN("FFFFFFFFF")', '=HEX2BIN("8000000000")', '=HEX2BIN("100")',
        '=HEX2BIN("f",4)', '=HEX2BIN("G")', '=HEX2BIN("10000000000")',
        '=HEX2BIN("1",0)', '=HEX2BIN("1",11)', '=HEX2BIN("")', '=HEX2BIN(10)',
    ],
    "HEX2DEC": [
        '=HEX2DEC("A5")', '=HEX2DEC("FFFFFFFF5B")', '=HEX2DEC("3DA408B9")',
        '=HEX2DEC("0")', '=HEX2DEC("7FFFFFFFFF")', '=HEX2DEC("8000000000")',
        '=HEX2DEC("FFFFFFFFF")', '=HEX2DEC("f")', '=HEX2DEC("0000000001")',
        '=HEX2DEC("G")', '=HEX2DEC("10000000000")', '=HEX2DEC("")', "=HEX2DEC(10)",
    ],
    "HEX2OCT": [
        '=HEX2OCT("F",3)', '=HEX2OCT("3B4E")', '=HEX2OCT("FFFFFFFF00")',
        '=HEX2OCT("0",4)', '=HEX2OCT("1",1)', '=HEX2OCT("FF",1)',
        '=HEX2OCT("FFFFFFFFFF")', '=HEX2OCT("FFFFFFFFF")', '=HEX2OCT("100")',
        '=HEX2OCT("f",4)', '=HEX2OCT("G")', '=HEX2OCT("10000000000")',
        '=HEX2OCT("1",0)', '=HEX2OCT("1",11)', '=HEX2OCT("")',
    ],
    "OCT2BIN": [
        "=OCT2BIN(3,3)", "=OCT2BIN(10)", "=OCT2BIN(777)", '=OCT2BIN("7",4)',
        "=OCT2BIN(7777777000)", "=OCT2BIN(7777777533)", "=OCT2BIN(0,8)",
        "=OCT2BIN(8)", "=OCT2BIN(10000000000)", "=OCT2BIN(1,0)", "=OCT2BIN(1,11)",
        '=OCT2BIN("")', '=OCT2BIN("abc")', "=OCT2BIN(TRUE,4)",
    ],
    "OCT2DEC": [
        "=OCT2DEC(0)", "=OCT2DEC(54)", "=OCT2DEC(7777777533)", "=OCT2DEC(1000000000)",
        "=OCT2DEC(7777777000)", '=OCT2DEC("10")', "=OCT2DEC(8)",
        "=OCT2DEC(10000000000)", '=OCT2DEC("")', '=OCT2DEC("abc")', "=OCT2DEC(TRUE)",
    ],
    "OCT2HEX": [
        "=OCT2HEX(100,4)", "=OCT2HEX(7777777533)", "=OCT2HEX(10)", "=OCT2HEX(0,4)",
        "=OCT2HEX(1,1)", "=OCT2HEX(777,1)", "=OCT2HEX(7777777000)", '=OCT2HEX("10",4)',
        "=OCT2HEX(8)", "=OCT2HEX(10000000000)", "=OCT2HEX(1,0)", "=OCT2HEX(1,11)",
        '=OCT2HEX("")', '=OCT2HEX("abc")', "=OCT2HEX(TRUE,4)",
    ],
}.items():
    for formula in formulas:
        add(name, formula)
    cell = "FF" if name.startswith("HEX") else ("101" if name.startswith("BIN") else "54")
    spec = "t:" + cell
    suffix = ",4" if name in {"BIN2HEX", "BIN2OCT", "HEX2BIN", "HEX2OCT", "OCT2BIN", "OCT2HEX"} else ""
    for value, value_spec in [(spec, spec), ("n:10", "n:10"), ("blank", "blank"), ("e:#N/A", "e:#N/A"), ("f:=\"10\"", "f:=\"10\""), ("f2:=\"10\"", "f2:=\"10\"")]:
        add(name, f"={name}(A1{suffix})", f"A1={value_spec}")

# DELTA, GESTEP, ERF and ERFC.
for args in ["1,1", "1,2", "0,0", "0,1", "-1,-1", "0.5,0.5", "0.5,0.6", '"1",1', '"1","1"', "TRUE,1"]:
    add("DELTA", f"=DELTA({args})")
for formula, setup in [
    ("=DELTA(A1,A2)", "A1=n:2;A2=n:2"), ("=DELTA(A1,A2)", "A1=t:2;A2=t:2"),
    ("=DELTA(A1,A2)", "A1=blank;A2=n:0"), ("=DELTA(A1,A2)", "A1=e:#N/A;A2=n:1"),
    ("=DELTA(A1,A2)", "A1=f:=1+1;A2=f2:=2"), ('=DELTA("abc",1)', ""),
]:
    add("DELTA", formula, setup)

for args in ["5,4", "4,4", "3,4", "0,0", "-1,0", "0.5,0.5", "0.5,0.6", '"5",4', '"5","4"', "TRUE,0"]:
    add("GESTEP", f"=GESTEP({args})")
for formula, setup in [
    ("=GESTEP(A1,A2)", "A1=n:5;A2=n:4"), ("=GESTEP(A1,A2)", "A1=t:5;A2=t:4"),
    ("=GESTEP(A1,A2)", "A1=blank;A2=n:0"), ("=GESTEP(A1,A2)", "A1=e:#N/A;A2=n:1"),
    ("=GESTEP(A1,A2)", "A1=f:=2+3;A2=f2:=4"), ('=GESTEP("abc",1)', ""),
]:
    add("GESTEP", formula, setup)

for name in ["ERF", "ERF.PRECISE"]:
    for args in ["0", "1", "-1", "0.745", "-0.745", "0,1", "-1,1", "1,1", "1,0", "0.5,1.5", '"0.5"', '"0.5","1.5"', "TRUE,FALSE"]:
        add(name, f"={name}({args})")
    for formula, setup in [
        (f"={name}(A1)", "A1=n:0.5"), (f"={name}(A1)", "A1=t:0.5"),
        (f"={name}(A1)", "A1=b:1"), (f"={name}(A1)", "A1=blank"),
        (f"={name}(A1)", "A1=e:#N/A"), (f"={name}(A1)", "A1=f:=1/2"),
        (f"={name}(A1)", "A1=f2:=3/4"), (f"={name}(A1,A2)", "A1=n:-1;A2=n:1"),
        (f"={name}(A1,A2)", "A1=n:1;A2=t:2"), (f"={name}(A1,A2)", "A1=n:1;A2=e:#N/A"),
        (f'={name}("abc")', ""),
    ]:
        add(name, formula, setup)

for name in ["ERFC", "ERFC.PRECISE"]:
    add_scalar(name, ["0", "1", "-1", "0.5", "-0.5", "0.0001", "-0.0001", "5", "-5", '"0.5"'], [
        f"={name}(ERF(0.5))", f"={name}(10)", f"={name}(-10)",
    ])

# COMPLEX and complex unary functions.
for args in ["3,4", "3,4,\"j\"", "0,1", "1,0", "0,0", "-3,-4", "3,-4,\"j\"", "1.5,-2.75", '"3",4', "3,TRUE", "3,4,\"I\"", "3,4,\"J\"", "3,4,\"k\""]:
    add("COMPLEX", f"=COMPLEX({args})")
for formula, setup in [
    ("=COMPLEX(A1,A2)", "A1=n:3;A2=n:4"), ("=COMPLEX(A1,A2)", "A1=t:3;A2=t:4"),
    ("=COMPLEX(A1,A2)", "A1=b:1;A2=b:0"), ("=COMPLEX(A1,A2)", "A1=blank;A2=n:1"),
    ("=COMPLEX(A1,A2)", "A1=e:#N/A;A2=n:1"), ("=COMPLEX(A1,A2)", "A1=f:=1+2;A2=f2:=2+2"),
    ('=COMPLEX("abc",1)', ""),
    ("=IMABS(COMPLEX(3,4))", ""),
]:
    add("COMPLEX", formula, setup)

COMPLEX_UNARY = ["IMABS", "IMAGINARY", "IMARGUMENT", "IMCONJUGATE", "IMCOS", "IMCOSH", "IMCOT", "IMCSC", "IMCSCH", "IMEXP", "IMLN", "IMLOG10", "IMLOG2", "IMREAL", "IMSEC", "IMSECH", "IMSIN", "IMSINH", "IMSQRT", "IMTAN"]
for name in COMPLEX_UNARY:
    for arg in ['"3+4i"', '"3-4i"', '"-3-4j"', '"0"', '"1"', '"-1"', '"2+0i"', '"0-2j"', '"1.5+2.75i"', '"1e2+2e2j"', '"3+4I"', '"abc"', '""', "3", "TRUE"]:
        add(name, f"={name}({arg})")
    for formula, setup in [
        (f"={name}(A1)", "A1=t:3+4i"),
        (f"={name}(A1)", "A1=t:1-2j"),
        (f"={name}(A1)", "A1=n:3"),
        (f"={name}(A1)", "A1=b:1"),
        (f"={name}(A1)", "A1=blank"),
        (f"={name}(A1)", "A1=e:#N/A"),
        (f"={name}(A1)", "A1=f:=COMPLEX(3,4)"),
        (f"={name}(A1)", "A1=f2:=IMSUM(\"1+2i\",\"3+4i\")"),
        (f"={name}(COMPLEX(3,4))", ""),
    ]:
        add(name, formula, setup)
    if name in {"IMARGUMENT", "IMLN", "IMLOG10", "IMLOG2", "IMCSC", "IMCOT", "IMCSCH", "IMSEC"}:
        add(name, f"={name}(0)")

for name in ["IMDIV", "IMSUB"]:
    for a, b in [('"3+4i"', '"1+2i"'), ('"1+2i"', '"3+4i"'), ('"3-4i"', '"1-2j"'), ('"3-4i"', '"1-2i"'), ('"1"', '"2"'), ('"0"', '"1"'), ('"3+4i"', '"0"'), ('"-1-2j"', '"-3+4j"'), ('"1.5+2.5i"', '"0.5-1.5i"'), ('"abc"', '"1"'), ('"1"', '"abc"')]:
        add(name, f"={name}({a},{b})")
    for formula, setup in [
        (f"={name}(A1,A2)", "A1=t:3+4i;A2=t:1+2i"),
        (f"={name}(A1,A2)", "A1=f:=COMPLEX(3,4);A2=f2:=COMPLEX(1,2)"),
        (f"={name}(A1,A2)", "A1=n:3;A2=n:1"),
        (f"={name}(A1,A2)", "A1=b:1;A2=b:0"),
        (f"={name}(A1,A2)", "A1=blank;A2=t:1+1i"),
        (f"={name}(A1,A2)", "A1=e:#N/A;A2=t:1+1i"),
        (f"={name}(A1,A2)", "A1=t:1+2i;A2=t:3+4j"),
    ]:
        add(name, formula, setup)

for power in ["0", "1", "2", "3", "-1", "-2", "2.9", "-2.9", '"2"', "TRUE"]:
    add("IMPOWER", f'=IMPOWER("2+3i",{power})')
for formula, setup in [
    ('=IMPOWER("0",1)', ""), ('=IMPOWER("0",0)', ""), ('=IMPOWER("0",-1)', ""),
    ('=IMPOWER("1+2i","abc")', ""), ('=IMPOWER("abc",2)', ""),
    ('=IMPOWER(A1,A2)', "A1=t:2+3i;A2=n:2"),
    ('=IMPOWER(A1,A2)', "A1=f:=COMPLEX(2,3);A2=f2:=1+1"),
    ('=IMPOWER(A1,A2)', "A1=t:2+3i;A2=t:2"),
    ('=IMPOWER(A1,A2)', "A1=t:2+3i;A2=b:1"),
    ('=IMPOWER(A1,A2)', "A1=blank;A2=n:2"),
    ('=IMPOWER(A1,A2)', "A1=e:#N/A;A2=n:2"),
]:
    add("IMPOWER", formula, setup)

for name in ["IMPRODUCT", "IMSUM"]:
    minimum_args = ',"3-4i"' if name == "IMPRODUCT" else ""
    add(name, f'={name}("1+2i"{minimum_args})')
    add(name, f'={name}("1+2i","3-4i","-2+0j")')
    add(name, f'={name}("0","1")')
    add(name, f'={name}("-1","-2")')
    add(name, f'={name}("1.5+2.5i","0.5-1.5j")')
    add(name, f'={name}("1","2","3","4")')
    add(name, f'={name}("1+2i","3+4j")')
    add(name, f'={name}("abc","1")')
    add(name, f'={name}("","1")')
    add(name, f'={name}(A1:A6)', "A1=t:1+2i;A2=t:3-4i;A3=t:-2+0j;A4=t:0.5-1.5i;A5=t:4+3i;A6=t:-1-2j")
    add(name, f'={name}(A1:A4)', "A1=t:1+2i;A2=blank;A3=t:3-4i;A4=b:1")
    add(name, f'={name}(A1:A4)', "A1=t:1+2i;A2=t:abc;A3=t:3-4i;A4=t:4")
    add(name, f'={name}(A1:A4)', "A1=t:1+2i;A2=e:#N/A;A3=t:3-4i;A4=t:4")
    add(name, f'={name}(A1:A3)', "A1=f:=COMPLEX(1,2);A2=f2:=COMPLEX(3,-4);A3=f:=IMSUM(\"1\",\"2\")")
    add(name, f'={name}(A1:B2)', "A1=t:1+2i;A2=t:3-4i;B1=t:-2+0j;B2=t:0.5-1.5i")
    add(name, f'={name}(A1:A2,3)', "A1=t:1+2i;A2=t:3-4i")
    add(name, f'={name}(A1:A2)', "A1=n:1;A2=n:2")

# CONVERT: official unit abbreviations and intentional semantic errors.
for args in [
    "1,\"lbm\",\"kg\"", "68,\"F\",\"C\"", "32,\"F\",\"C\"", "0,\"C\",\"K\"",
    "-40,\"C\",\"F\"", "-40,\"F\",\"C\"", "1,\"mi\",\"km\"", "12,\"in\",\"ft\"",
    "1,\"Nmi\",\"mi\"", "1,\"yr\",\"day\"", "2.5,\"hr\",\"mn\"", "90,\"sec\",\"mn\"",
    "1,\"atm\",\"Pa\"", "14.6959488,\"psi\",\"atm\"", "760,\"mmHg\",\"atm\"",
    "1,\"J\",\"cal\"", "1,\"kWh\",\"J\"", "1,\"HP\",\"W\"", "1,\"N\",\"dyn\"",
    "1,\"gal\",\"l\"", "6,\"tsp\",\"tbs\"", "1,\"acre\",\"m2\"", "1,\"m2\",\"ft2\"",
    "8,\"bit\",\"byte\"", "1,\"KiB\",\"byte\"", "60,\"mph\",\"m/s\"", "1,\"kn\",\"mph\"",
    "1,\"T\",\"ga\"", "1,\"m\",\"cm\"", "1,\"km\",\"m\"", "1,\"kg\",\"g\"",
    "2.5,\"ft\",\"sec\"", "1,\"furlong\",\"m\"", "1,\"M\",\"m\"", "1,\"m\",\"M\"",
    '1,"m","CM"', '"12.5","in","cm"', "TRUE,\"in\",\"cm\"", "0,\"K\",\"C\"", "-1,\"K\",\"C\"",
]:
    add("CONVERT", f"=CONVERT({args})")
for formula, setup in [
    ("=CONVERT(A1,\"mi\",\"km\")", "A1=n:6"),
    ("=CONVERT(A1,\"F\",\"C\")", "A1=t:68"),
    ("=CONVERT(A1,\"m\",\"ft\")", "A1=b:1"),
    ("=CONVERT(A1,\"m\",\"ft\")", "A1=blank"),
    ("=CONVERT(A1,\"m\",\"ft\")", "A1=e:#N/A"),
    ("=CONVERT(A1,\"m\",\"ft\")", "A1=f:=1/2"),
    ("=CONVERT(A1,\"m\",\"ft\")", "A1=f2:=3+4"),
    ('=CONVERT("abc","m","ft")', ""),
    ("=CONVERT(1,\"m\",A1)", "A1=t:ft"),
    ("=CONVERT(1,A1,\"ft\")", "A1=t:m"),
    ("=CONVERT(CONVERT(1,\"mi\",\"m\"),\"m\",\"ft\")", ""),
]:
    add("CONVERT", formula, setup)

# AGGREGATE: every function number, option behavior, reference and array forms.
MIXED = "A1=n:1;A2=n:2;A3=n:2;A4=n:4;A5=blank;A6=t:x;A7=e:#N/A;A8=f:=5+1"
for function_num in range(1, 20):
    if function_num <= 13:
        add("AGGREGATE", f"=AGGREGATE({function_num},6,A1:A8)", MIXED)
    else:
        k = 2
        add("AGGREGATE", f"=AGGREGATE({function_num},6,A1:A8,{k})", MIXED)
for formula, setup in [
    ("=AGGREGATE(9,6,A1:A5)", "A1=n:1;A2=e:#DIV/0!;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(9,4,A1:A5)", "A1=n:1;A2=e:#DIV/0!;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(1,6,A1:A5)", "A1=n:1;A2=e:#DIV/0!;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(2,6,A1:A5)", "A1=n:1;A2=e:#DIV/0!;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(3,6,A1:A5)", "A1=n:1;A2=blank;A3=t:3;A4=b:1;A5=n:5"),
    ("=AGGREGATE(14,6,A1:A5,1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(15,6,A1:A5,5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(16,6,A1:A5,0.5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(17,6,A1:A5,3)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(18,6,A1:A5,0.5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(19,6,A1:A5,3)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(14,6,(A1:A5)/(A1:A5>2),1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(15,6,(A1:A5)/(A1:A5>2),1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(16,6,(A1:A5)/(A1:A5>0),0.5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("=AGGREGATE(9,6,A1:A2,A3:A4)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4"),
    ("=AGGREGATE(9,0,A1:A4)", "A1=n:1;A2=f:=SUBTOTAL(9,A3:A4);A3=n:3;A4=n:4"),
    ("=AGGREGATE(9,5,A1:A4)", "A1=n:1;A2=f:=SUBTOTAL(9,A3:A4);A3=n:3;A4=n:4"),
    ("=AGGREGATE(9,6,A1:A3)", "A1=f:=1+1;A2=f2:=2+2;A3=n:5"),
    ("=AGGREGATE(9,6,A1:A3)", "A1=t:1;A2=t:2;A3=n:5"),
    ("=AGGREGATE(9,6,A1:A3)", "A1=b:1;A2=b:0;A3=n:5"),
    ("=AGGREGATE(9,6,A1:A3)", "A1=blank;A2=blank;A3=n:5"),
    ("=AGGREGATE(14,6,A1:A3,0)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=AGGREGATE(14,6,A1:A3,4)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=AGGREGATE(9,8,A1:A3)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=AGGREGATE(0,6,A1:A3)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=AGGREGATE(20,6,A1:A3,1)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=AGGREGATE(9,6,{1,2,3})", ""),
    ("=SUM(AGGREGATE(9,6,A1:A3))", "A1=n:1;A2=n:2;A3=n:3"),
]:
    add("AGGREGATE", formula, setup)

# Matrix functions (dynamic formula entry for array results).
for formula, setup in [
    ("=MDETERM({5})", ""), ("=MDETERM({1,2;3,4})", ""),
    ("=MDETERM({1,2;2,4})", ""), ("=MDETERM({1.5,2.25;-0.5,3})", ""),
    ("=MDETERM({-1,2;3,-4})", ""), ("=MDETERM({1,0,0;0,1,0;0,0,1})", ""),
    ("=MDETERM({1,2,3;2,4,6;0,1,1})", ""),
    ("=MDETERM(A1:B2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
    ("=MDETERM(A1:B2)", "A1=n:1;B1=n:2;A2=n:2;B2=n:4"),
    ("=MDETERM(A1:B2)", "A1=n:1.5;B1=n:2.25;A2=n:-0.5;B2=n:3"),
    ("=MDETERM(A1:B3)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;A3=n:5;B3=n:6"),
    ("=MDETERM(A1:B2)", "A1=n:1;B1=t:x;A2=n:3;B2=n:4"),
    ("=MDETERM(A1:B2)", "A1=n:1;B1=blank;A2=n:3;B2=n:4"),
    ("=MDETERM(A1:B2)", "A1=n:1;B1=e:#N/A;A2=n:3;B2=n:4"),
    ("=MDETERM(A1:B2)", "A1=f:=1+0;B1=f2:=1+1;A2=f:=2+1;B2=f2:=2+2"),
    ("=ROUND(MDETERM(A1:B2),6)", "A1=n:1.1;B1=n:2.2;A2=n:3.3;B2=n:4.4"),
    ("=ABS(MDETERM(A1:B2))", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
    ("=MDETERM(A1:B2)^2", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
    ("=ISNUMBER(MDETERM(A1:B2))", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
]:
    add("MDETERM", formula, setup)

for formula, setup in [
    ("=MINVERSE({1})", ""), ("=MINVERSE({1,2;3,4})", ""),
    ("=MINVERSE({2,0;0,4})", ""), ("=MINVERSE({1.5,2.25;-0.5,3})", ""),
    ("=MINVERSE({0,1;1,0})", ""), ("=MINVERSE({1,2;2,4})", ""),
    ("=MINVERSE({1,0,0;0,1,0;0,0,1})", ""),
    ("=MINVERSE(A1:B2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
    ("=MINVERSE(A1:B2)", "A1=n:1;B1=n:2;A2=n:2;B2=n:4"),
    ("=MINVERSE(A1:B2)", "A1=n:1;B1=t:x;A2=n:3;B2=n:4"),
    ("=MINVERSE(A1:B2)", "A1=n:1;B1=blank;A2=n:3;B2=n:4"),
    ("=MINVERSE(A1:B2)", "A1=n:1;B1=e:#N/A;A2=n:3;B2=n:4"),
    ("=MINVERSE(A1:B3)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;A3=n:5;B3=n:6"),
    ("=INDEX(MINVERSE(A1:B2),1,1)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
    ("=INDEX(MINVERSE(A1:B2),2,2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
    ("=SUM(MINVERSE({2,0;0,4}))", ""),
    ("=ROUND(INDEX(MINVERSE(A1:B2),1,2),6)", "A1=n:1.1;B1=n:2.2;A2=n:3.3;B2=n:4.4"),
    ("=MINVERSE(A1:B2)", "A1=f:=1+0;B1=f2:=1+1;A2=f:=2+1;B2=f2:=2+2"),
]:
    add("MINVERSE", formula, setup, "dynamic")

for formula, setup in [
    ("=MMULT({1,2;3,4},{5,6;7,8})", ""),
    ("=MMULT({1,2,3},{4;5;6})", ""),
    ("=MMULT({1;2;3},{4,5,6})", ""),
    ("=MMULT({1.5,2.25;-0.5,3},{2,0;0,4})", ""),
    ("=MMULT({1,2},{3})", ""),
    ("=MMULT({1,2;3,4},{5,6,7;8,9,10})", ""),
    ("=MMULT(A1:B2,D1:E2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;D1=n:5;E1=n:6;D2=n:7;E2=n:8"),
    ("=MMULT(A1:A2,D1:E2)", "A1=n:1;A2=n:2;D1=n:5;E1=n:6;D2=n:7;E2=n:8"),
    ("=MMULT(A1:B2,D1:E2)", "A1=n:1;B1=t:x;A2=n:3;B2=n:4;D1=n:5;E1=n:6;D2=n:7;E2=n:8"),
    ("=MMULT(A1:B2,D1:E2)", "A1=n:1;B1=blank;A2=n:3;B2=n:4;D1=n:5;E1=n:6;D2=n:7;E2=n:8"),
    ("=MMULT(A1:B2,D1:E2)", "A1=n:1;B1=e:#N/A;A2=n:3;B2=n:4;D1=n:5;E1=n:6;D2=n:7;E2=n:8"),
    ("=INDEX(MMULT({1,2;3,4},{5,6;7,8}),1,1)", ""),
    ("=INDEX(MMULT({1,2;3,4},{5,6;7,8}),2,2)", ""),
    ("=SUM(MMULT({1,2;3,4},{5,6;7,8}))", ""),
    ("=MMULT(MMULT({1,2;3,4},{5,6;7,8}),{1,0;0,1})", ""),
    ("=MMULT(A1:B2,D1:E2)", "A1=f:=1+0;B1=f2:=1+1;A2=f:=2+1;B2=f2:=2+2;D1=n:1;E1=n:0;D2=n:0;E2=n:1"),
    ("=MMULT(A1:B2,D1:E2)", "A1=b:1;B1=b:0;A2=b:0;B2=b:1;D1=n:2;E1=n:3;D2=n:4;E2=n:5"),
]:
    add("MMULT", formula, setup, "dynamic")

for formula in [
    "=MUNIT(1)", "=MUNIT(2)", "=MUNIT(3)", "=MUNIT(5)", "=MUNIT(2.9)",
    "=MUNIT(0)", "=MUNIT(-1)", "=MUNIT(53)", "=MUNIT(52)", '=MUNIT("3")',
    "=MUNIT(TRUE)", "=SUM(MUNIT(3))", "=INDEX(MUNIT(3),2,2)",
    "=MMULT(MUNIT(2),{1,2;3,4})", "=MDETERM(MUNIT(3))", "=SUM(MUNIT(1))",
]:
    add("MUNIT", formula, "", "dynamic")
for formula, setup in [
    ("=MUNIT(A1)", "A1=n:3"), ("=MUNIT(A1)", "A1=t:2"),
    ("=MUNIT(A1)", "A1=b:1"), ("=MUNIT(A1)", "A1=blank"),
    ("=MUNIT(A1)", "A1=e:#N/A"), ("=MUNIT(A1)", "A1=f:=1+2"),
    ("=MUNIT(A1)", "A1=f2:=2+1"),
]:
    add("MUNIT", formula, setup, "dynamic")

# PI and random functions use meaningful scalar properties rather than raw repetition.
for formula in [
    "=PI()", "=PI()*2", "=PI()/2", "=PI()^2", "=SQRT(PI())", "=ROUND(PI(),6)",
    "=DEGREES(PI())", "=SIN(PI()/2)", "=COS(PI())", "=EXP(LN(PI()))",
    "=TEXT(PI(),\"0.0000\")", "=PI()>3", "=ISNUMBER(PI())", "=PI()-PI()",
    "=--PI()", "=SUM(PI())", "=PI()+NA()",
]:
    add("PI", formula)

for formula in [
    "=RAND()", "=ISNUMBER(RAND())", "=RAND()>=0", "=RAND()<1",
    "=AND(RAND()>=0,RAND()<1)", "=INT(RAND()*100)", "=ROUND(RAND(),6)",
    "=SUM(RAND(),RAND())", "=RAND()-RAND()", "=ABS(RAND()-0.5)<=0.5",
    "=COUNT(RAND())", "=TYPE(RAND())", "=IF(RAND()<0.5,\"low\",\"high\")",
    "=RAND()^2", "=RAND()+NA()", "=1-RAND()", "=RAND()*10-5",
]:
    add("RAND", formula)

for formula in [
    "=RANDBETWEEN(1,10)", "=RANDBETWEEN(10,1)", "=RANDBETWEEN(-5,5)",
    "=RANDBETWEEN(0,0)", "=RANDBETWEEN(1.9,5.9)", "=RANDBETWEEN(-5.9,-1.9)",
    '=RANDBETWEEN("1","10")', "=RANDBETWEEN(TRUE,FALSE)",
    "=AND(RANDBETWEEN(1,10)>=1,RANDBETWEEN(1,10)<=10)",
    "=RANDBETWEEN(1,10)+RANDBETWEEN(1,10)", "=INT(RANDBETWEEN(1,10)/3)",
    "=ISNUMBER(RANDBETWEEN(-2,2))", "=RANDBETWEEN(2,1)",
    '=RANDBETWEEN("abc",10)', "=RANDBETWEEN(1,10)+NA()", "=TYPE(RANDBETWEEN(1,2))",
]:
    add("RANDBETWEEN", formula)
for formula, setup in [
    ("=RANDBETWEEN(A1,A2)", "A1=n:-3;A2=n:7"),
    ("=RANDBETWEEN(A1,A2)", "A1=t:1;A2=t:10"),
    ("=RANDBETWEEN(A1,A2)", "A1=b:0;A2=b:1"),
    ("=RANDBETWEEN(A1,A2)", "A1=blank;A2=n:10"),
    ("=RANDBETWEEN(A1,A2)", "A1=e:#N/A;A2=n:10"),
    ("=RANDBETWEEN(A1,A2)", "A1=f:=1+1;A2=f2:=5+5"),
]:
    add("RANDBETWEEN", formula, setup)

# SERIESSUM.
COEFF = "A1=n:1;A2=n:2;A3=n:3;A4=n:4"
for formula, setup in [
    ("=SERIESSUM(2,1,0,A1:A4)", COEFF),
    ("=SERIESSUM(1,0,1,{1,1,1})", ""),
    ("=SERIESSUM(-1,2,-1,{1,2,3})", ""),
    ("=SERIESSUM(0,0,0,{1,2,3})", ""),
    ("=SERIESSUM(0.5,1.9,2.9,{1,2,3})", ""),
    ("=SERIESSUM(A1,A2,A3,A4:A7)", "A1=n:2;A2=n:1;A3=n:0;A4=n:1;A5=n:2;A6=n:3;A7=n:4"),
    ("=SERIESSUM(A1,A2,A3,A4:A6)", "A1=f:=1+1;A2=f2:=0+1;A3=n:0;A4=f:=1;A5=f2:=2;A6=n:3"),
    ("=SERIESSUM(2,1,0,A1:A4)", "A1=n:1;A2=blank;A3=t:3;A4=b:1"),
    ("=SERIESSUM(2,1,0,A1:A4)", "A1=n:1;A2=e:#N/A;A3=n:3;A4=n:4"),
    ("=SERIESSUM(2,-1,0,{1,1})", ""),
    ('=SERIESSUM("2",1,0,{1,2})', ""),
    ('=SERIESSUM(2,"1",0,{1,2})', ""),
    ('=SERIESSUM(2,1,"0",{1,2})', ""),
    ('=SERIESSUM(2,1,0,"abc")', ""),
    ("=SERIESSUM(TRUE,1,0,{1,2})", ""),
    ("=SUM(SERIESSUM(2,1,0,{1,2,3}))", ""),
    ("=ROUND(SERIESSUM(2,1,0,{1,2,3}),6)", ""),
    ("=SERIESSUM(PI()/4,0,2,A1:A4)", "A1=f:=1;A2=f:=-1/FACT(2);A3=f:=1/FACT(4);A4=f:=-1/FACT(6)"),
    ("=SERIESSUM(A1:B2,1,0,A4:D5)", "A1=n:2;A2=n:3;B1=n:4;B2=n:5;A4=n:1;A5=n:2;B4=n:3;B5=n:4;C4=n:5;C5=n:6;D4=n:7;D5=n:8"),
]:
    add("SERIESSUM", formula, setup)

# SUBTOTAL: all 22 function numbers, nested exclusion, and value-type behavior.
SUB = "A1=n:1;A2=n:2;A3=n:2;A4=n:4;A5=blank;A6=t:x;A7=b:1;A8=f:=5+1;A9=n:6"
for function_num in list(range(1, 12)) + list(range(101, 112)):
    add("SUBTOTAL", f"=SUBTOTAL({function_num},A1:A9)", SUB)
for formula, setup in [
    ("=SUBTOTAL(9,A1:A4)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4"),
    ("=SUBTOTAL(109,A1:A4)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4"),
    ("=SUBTOTAL(9,A1:A4,A5:A6)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;A6=n:6"),
    ("=SUBTOTAL(9,A1:A4,A5:A6)", "A1=n:1;A2=f:=SUBTOTAL(9,A3:A4);A3=n:3;A4=n:4;A5=n:5;A6=n:6"),
    ("=SUBTOTAL(109,A1:A4,A5:A6)", "A1=n:1;A2=f:=SUBTOTAL(9,A3:A4);A3=n:3;A4=n:4;A5=n:5;A6=n:6"),
    ("=SUBTOTAL(9,A1:A3)", "A1=f:=1+1;A2=f2:=2+2;A3=n:5"),
    ("=SUBTOTAL(9,A1:A3)", "A1=t:1;A2=t:2;A3=n:5"),
    ("=SUBTOTAL(103,A1:A3)", "A1=t:1;A2=t:2;A3=n:5"),
    ("=SUBTOTAL(9,A1:A3)", "A1=b:1;A2=b:0;A3=n:5"),
    ("=SUBTOTAL(9,A1:A3)", "A1=blank;A2=blank;A3=n:5"),
    ("=SUBTOTAL(9,1,2,3)", ""),
    ("=SUBTOTAL(9,A1)", "A1=e:#N/A"),
    ("=SUBTOTAL(0,A1:A3)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=SUBTOTAL(12,A1:A3)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=SUBTOTAL(100,A1:A3)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=SUBTOTAL(112,A1:A3)", "A1=n:1;A2=n:2;A3=n:3"),
    ("=SUBTOTAL(9,A1:A2,3)", "A1=n:1;A2=n:2"),
    ("=SUM(SUBTOTAL(9,A1:A3))", "A1=n:1;A2=n:2;A3=n:3"),
]:
    add("SUBTOTAL", formula, setup)

# SUMIFS and paired-array sums.
SUMIFS_SETUP = "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:10;B2=n:20;B3=n:30;B4=n:40;B5=n:50;C1=t:east;C2=t:west;C3=t:east;C4=t:west;C5=t:east;D1=t:x;D2=blank;D3=t:y;D4=t:x;D5=blank"
for formula in [
    '=SUMIFS(B1:B5,A1:A5,">=2")', '=SUMIFS(B1:B5,A1:A5,"<=2")',
    '=SUMIFS(B1:B5,C1:C5,"east")', '=SUMIFS(B1:B5,A1:A5,">1",C1:C5,"west")',
    "=SUMIFS(B1:B5,A1:A5,2)", '=SUMIFS(B1:B5,A1:A5,"<>2")',
    '=SUMIFS(B1:B5,C1:C5,"e*")', '=SUMIFS(B1:B5,A1:A5,"")',
    '=SUMIFS(B1:B5,A1:A5,">0",C1:C5,"<>east")', '=SUMIFS(B1:B5,D1:D5,"<>")',
    '=SUMIFS(B1:B5,A1:A5,">2",C1:C5,"west")',
    '=SUMIFS(B1:B5,A1:A3,">1")', '=SUMIFS(B1:B5,A1:A5,">1",C1:C4,"west")',
    '=SUMIFS(B1:B5,A1:A5,">1",C1:C5,"east",D1:D5,"<>")',
    "=SUMIFS(B1:B5,A1:A5,A1)", '=SUMIFS(B1:B5,A1:A5,"2")',
    '=SUMIFS(B1:B5,A1:A5,">"&2)', '=SUMIFS(B1:B5,A1:A5,">=2",C1:C5,"east")+SUMIFS(B1:B5,A1:A5,">=2",C1:C5,"west")',
    "=SUMIFS(B1:B5,A1:A5,NA())", '=SUMIFS(B1:B5,A1:A5,">1",C1:C5,NA())',
    '=IFERROR(SUMIFS(B1:B5,A1:A5,">2",C1:C5,"west"),-1)',
    '=SUMIFS(B1:B5,A1:A5,TRUE)', '=SUMIFS(B1:B5,A1:A5,"*")',
]:
    add("SUMIFS", formula, SUMIFS_SETUP)
for formula, setup in [
    ("=SUMIFS(B1:B3,A1:A3,\">1\")", "A1=f:=1+1;A2=f2:=1+2;A3=n:4;B1=n:10;B2=n:20;B3=n:30"),
    ("=SUMIFS(B1:B3,A1:A3,\">1\")", "A1=t:1;A2=t:2;A3=t:3;B1=n:10;B2=n:20;B3=n:30"),
    ("=SUMIFS(B1:B3,A1:A3,\">0\")", "A1=b:0;A2=b:1;A3=b:1;B1=n:10;B2=n:20;B3=n:30"),
    ("=SUMIFS(B1:B3,A1:A3,\">0\")", "A1=blank;A2=blank;A3=n:1;B1=n:10;B2=n:20;B3=n:30"),
    ("=SUMIFS(B1:B3,A1:A3,\">0\")", "A1=e:#N/A;A2=n:2;A3=n:3;B1=n:10;B2=n:20;B3=n:30"),
    ("=SUMIFS(B1:B3,A1:A3,\">0\")", "A1=n:1;A2=n:2;A3=n:3;B1=e:#N/A;B2=n:20;B3=n:30"),
    ("=SUMIFS(B1:B2,A1:A2,\">0\")", "A1=n:1;A2=n:2;B1=t:10;B2=t:20"),
]:
    add("SUMIFS", formula, setup)

PAIR_SETUP = "A1=n:1;A2=n:2;A3=n:3;A4=n:4;B1=n:5;B2=n:6;B3=n:7;B4=n:8"
for name in ["SUMSQ", "SUMX2MY2", "SUMX2PY2", "SUMXMY2"]:
    if name == "SUMSQ":
        formulas = [
            "=SUMSQ(1,2,3)", "=SUMSQ(-1,-2,-3)", "=SUMSQ(0)", "=SUMSQ(0.5,-1.5)",
            '=SUMSQ("1","2")', '=SUMSQ("abc")', "=SUMSQ(TRUE,FALSE)", "=SUMSQ(A1:A4)",
            "=SUMSQ(A1:B2)", "=SUMSQ(A1:A4,B1:B4)", "=SUMSQ(A1)", "=SUMSQ(1/0)",
        ]
    else:
        formulas = [
            f"={name}(A1:A4,B1:B4)", f"={name}(A1:B2,B1:B2)", f"={name}({{1,2,3}},{{4,5,6}})",
            f"={name}({{1;2;3}},{{4;5;6}})", f"={name}({{1,2}},{{3,4;5,6}})",
            f"={name}(A1:A3,B1:B4)", f"={name}(0,0)", f"={name}(TRUE,FALSE)",
            f"={name}({{-1,-2}},{{3,4}})", f"={name}({{0.5,1.5}},{{2.5,-3.5}})",
            f"={name}({{\"1\",\"2\"}},{{3,4}})", f"={name}({{TRUE,FALSE}},{{1,2}})",
            f"={name}(A1:A2,B1:B2)+{name}(A3:A4,B3:B4)",
        ]
    for formula in formulas:
        add(name, formula, PAIR_SETUP if "A1" in formula or "A1" in formula else "")
    for formula, setup in [
        (f"={name}(A1:A3,B1:B3)" if name != "SUMSQ" else "=SUMSQ(A1:A3)", "A1=n:1;A2=t:2;A3=b:1;B1=n:4;B2=n:5;B3=n:6"),
        (f"={name}(A1:A3,B1:B3)" if name != "SUMSQ" else "=SUMSQ(A1:A3)", "A1=n:1;A2=blank;A3=n:3;B1=n:4;B2=n:5;B3=n:6"),
        (f"={name}(A1:A3,B1:B3)" if name != "SUMSQ" else "=SUMSQ(A1:A3)", "A1=n:1;A2=e:#N/A;A3=n:3;B1=n:4;B2=n:5;B3=n:6"),
        (f"={name}(A1:A2,B1:B2)" if name != "SUMSQ" else "=SUMSQ(A1:A2)", "A1=f:=1+1;A2=f2:=2+2;B1=f:=4+1;B2=f2:=5+1"),
    ]:
        add(name, formula, setup)


def selected_names() -> list[str]:
    with CATALOG.open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle, delimiter="\t"))
    names = [row["name"] for row in rows if row["official_status"] == "registered" and row["implemented"] == "no" and row["wave"] == "W3"]
    assert len(names) == 119, f"catalog selection changed: {len(names)}"
    assert len(set(names)) == len(names)
    return names


def validate_setup(name: str, setup: str) -> None:
    for item in setup.split(";") if setup else []:
        match = SETUP_RE.fullmatch(item)
        assert match, (name, "bad setup address", item)
        assert f"{match.group(1)}1" != "F1", (name, "setup overwrites anchor", item)
        spec = match.group(3)
        assert spec == "blank" or spec.startswith(("n:", "t:", "b:", "e:", "f:", "f2:")), (name, "bad setup spec", item)


def main() -> None:
    names = selected_names()
    assert set(CASES) == set(names), f"missing={sorted(set(names)-set(CASES))}; extra={sorted(set(CASES)-set(names))}"
    counts = Counter()
    lines = [
        "# W3 real-Excel semantic probes; catalog: registered, implemented=no, wave=W3.",
        "# v5 columns: id, anchor, mode(normal|dynamic|cse), rows, cols, formula, setup, options-json.",
        "# Setup uses only A1:H20 with n:/t:/b:/e:/f:/f2:/blank; anchor F1 is never setup.",
    ]
    seen_ids: set[str] = set()
    for name in names:
        family = CASES[name]
        assert len(family) >= MIN_PROBES, (name, len(family))
        function_pattern = re.compile(r"(?<![A-Z0-9_.])" + re.escape(name) + r"\s*\(", re.IGNORECASE)
        for index, (formula, setup, requested_mode) in enumerate(family, 1):
            probe_id = f"w3-{name.lower()}-{index:03d}"
            assert probe_id not in seen_ids
            seen_ids.add(probe_id)
            assert function_pattern.search(formula), (probe_id, "target function absent", formula)
            validate_setup(name, setup)
            mode = requested_mode or ("dynamic" if name in DYNAMIC else "normal")
            assert mode in {"normal", "dynamic", "cse"}
            lines.append("\t".join([probe_id, "F1", mode, "1", "1", formula, setup, "{}"]))
            counts[name] += 1
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"functions={len(names)} probes={sum(counts.values())} min={min(counts.values())} max={max(counts.values())}")
    print(f"normal={sum(1 for line in lines[3:] if line.split(chr(9))[2] == 'normal')} dynamic={sum(1 for line in lines[3:] if line.split(chr(9))[2] == 'dynamic')}")
    print(f"output={OUT}")


if __name__ == "__main__":
    main()
