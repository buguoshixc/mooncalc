#!/usr/bin/env python3
"""Generate deterministic MAP shape probes; Excel remains the answer oracle."""
from __future__ import annotations

import argparse
import random
from pathlib import Path

SHAPES = [(1, 1), (1, 2), (1, 3), (2, 1), (3, 1), (2, 2), (2, 3), (3, 2)]


def array(rows, cols, offset=1, kind="number"):
    values = []
    for r in range(rows):
        for c in range(cols):
            n = offset + r * cols + c
            if kind == "text":
                values.append(f'"t{n}"')
            elif kind == "bool":
                values.append("TRUE" if n % 2 else "FALSE")
            elif kind == "error" and n % 3 == 0:
                values.append("#N/A")
            else:
                values.append(str(n))
    if rows == 1 and cols > 1:
        return "{" + ",".join(values) + "}"
    return "{" + ";".join(",".join(values[r * cols:(r + 1) * cols]) for r in range(rows)) + "}"


def emit(rows, pid, anchor, mode, formula, setup="", nrows=1, ncols=1, options=""):
    rows.append("\t".join([pid, anchor, mode, str(nrows), str(ncols), formula, setup, options]))


def matrix():
    rows = []
    index = 0
    for shape_a in SHAPES:
        for shape_b in SHAPES:
            for body in ("x", "y"):
                index += 1
                split = "d" if index <= 64 else "h"
                local = index if index <= 64 else index - 64
                formula = f"=MAP({array(*shape_a)},{array(*shape_b, offset=11)},LAMBDA(x,y,{body}))"
                emit(rows, f"q1m-{split}{local:03d}", "J1", "dynamic", formula)
    extras = [
        ("=MAP(7,{10;20;30},LAMBDA(x,y,x+y))", "", 1, 1),
        ("=MAP({1,2},3,LAMBDA(x,y,x+y))", "", 1, 1),
        ("=MAP(7,3,LAMBDA(x,y,x+y))", "", 1, 1),
        ("=MAP({1,2;3,4},A1:C3,LAMBDA(x,y,x+y))", "A1=n:10;A2=n:20;A3=n:30;B1=n:40;B2=n:50;B3=n:60;C1=n:70;C2=n:80;C3=n:90", 2, 2),
        ("=MAP(A1:C2,{10;20;30},LAMBDA(x,y,x+y))", "A1=n:1;A2=n:2;A3=n:3;B1=n:4;B2=n:5;C1=n:6;C2=n:7", 2, 2),
        ("=MAP({1,2;3,4},{10;20;30},{100;200},LAMBDA(x,y,z,x+y+z))", "", 3, 2),
        ("=MAP({1,2},{10;20;30},{100,200,300;400,500,600},LAMBDA(x,y,z,y))", "", 3, 3),
        ("=MAP({1,2;3,4},A1,LAMBDA(x,y,x+y))", "A1=n:10", 2, 2),
        ("=MAP({1,2;3,4},{TRUE,FALSE;TRUE,FALSE},LAMBDA(x,y,IF(y,x,99)))", "", 2, 2),
        ("=MAP({\"a\",\"b\";\"c\",\"d\"},{10;20;30},LAMBDA(x,y,x&y))", "", 3, 2),
        ("=MAP({1,#N/A;3,4},{10;20;30},LAMBDA(x,y,IF(ISNUMBER(x),x+y,999)))", "", 3, 2),
        ("=MAP({1,2;3,4},{10,#DIV/0!;30,40},LAMBDA(x,y,IF(ISNUMBER(y),x+y,999)))", "", 2, 2),
        ("=MAP({}, {1,2},LAMBDA(x,y,x))", "", 1, 1),
        ("=MAP({1,2}, {},LAMBDA(x,y,y))", "", 1, 1),
        ("=MAP({1,2;3,4},{10;20;30},LAMBDA(x,y,x+y))", "", 3, 2),
        ("=MAP({1,2;3,4},{10;20;30},LAMBDA(x,y,x+y))", "", 2, 2),
    ]
    for i, (formula, setup, nrows, ncols) in enumerate(extras, 1):
        emit(rows, f"q1x-d{i:03d}", "J1", "dynamic", formula, setup)
    for i, (formula, setup, nrows, ncols) in enumerate(extras, 1):
        mode = "normal" if i <= 8 else "cse"
        emit(rows, f"q1x-h{i:03d}", "J1", mode, formula, setup, nrows, ncols)
    return rows


def differential(count=240, seed=20261127):
    rng = random.Random(seed)
    rows = []
    bodies = ["x", "y", "x+y", "x*10+y", 'IF(ISNUMBER(x),x&y,"bad")']
    for i in range(1, count + 1):
        argc = 2 if i % 3 else 3
        shapes = [(rng.randint(1, 4), rng.randint(1, 4)) for _ in range(argc)]
        kind = rng.choice(["number", "number", "text", "bool", "error"])
        args = [array(*shape, offset=1 + j * 20, kind=kind) for j, shape in enumerate(shapes)]
        params = ["x", "y", "z"][:argc]
        formula = "=MAP(" + ",".join(args) + f",LAMBDA({','.join(params)},{rng.choice(bodies)}))"
        mode = "dynamic" if i % 5 else "normal"
        emit(rows, f"q1d-{i:04d}", "J1", mode, formula)
    return rows


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--matrix", type=Path)
    parser.add_argument("--diff", type=Path)
    parser.add_argument("--count", type=int, default=240)
    args = parser.parse_args()
    if args.matrix:
        rows = matrix()
        args.matrix.write_text("\n".join(rows) + "\n", encoding="utf-8")
        print(f"{args.matrix}: {len(rows)} probes")
    if args.diff:
        rows = differential(args.count)
        args.diff.write_text("\n".join(rows) + "\n", encoding="utf-8")
        print(f"{args.diff}: {len(rows)} probes")


if __name__ == "__main__":
    main()
