#!/usr/bin/env python3
"""Generate the W5 v5 probe TSV. This script never invokes Excel or COM.

Official semantic references consulted:
https://support.microsoft.com/en-us/excel/functions/arraytotext-function
https://support.microsoft.com/en-us/excel/functions/valuetotext-function
https://support.microsoft.com/en-us/excel/logical-functions-reference
https://support.microsoft.com/en-us/excel/lookup-and-reference-functions-reference
https://support.microsoft.com/en-us/excel/functions/isomitted-function
https://support.microsoft.com/en-us/excel/functions/lambda-function
https://support.microsoft.com/en-us/excel/functions/let-function
and the individual Microsoft function pages linked from those references.
"""

from __future__ import annotations

import csv
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "corpus/spec/catalog.tsv"
OUTPUT = ROOT / "corpus/probes/w5.tsv"

PROBES: list[tuple[str, str, str, int, int, str, str, str]] = []


def grid(spec: str) -> str:
    """Encode a small row-major A1 grid; whitespace separates cell specs."""
    rows = spec.split(";")
    items: list[str] = []
    for r, row in enumerate(rows, 1):
        for c, value in enumerate(row.split(), 1):
            col = chr(ord("A") + c - 1)
            items.append(f"{col}{r}={value}")
    return ";".join(items)


def add(
    function: str,
    formula: str,
    setup: str = "",
    mode: str = "dynamic",
    anchor: str = "J1",
    rows: int = 1,
    cols: int = 1,
    options: dict | None = None,
) -> None:
    PROBES.append(
        (
            function,
            anchor,
            mode,
            rows,
            cols,
            formula,
            setup,
            json.dumps(options or {}, separators=(",", ":")),
        )
    )


# ARRAYTOTEXT: concise scalar text vs shape-preserving strict text.
F = "ARRAYTOTEXT"
add(F, "=ARRAYTOTEXT(A1:B2)", grid("n:1 t:alpha;b:1 e:#N/A"), "normal")
add(F, "=ARRAYTOTEXT(A1:B2,0)", grid("n:1 t:alpha;b:1 e:#N/A"), "normal")
add(F, "=ARRAYTOTEXT(A1:B2,1)", grid("n:1 t:alpha;b:1 e:#N/A"))
add(F, "=ARRAYTOTEXT(A1:C1,1)", grid("n:1 t:x b:1"))
add(F, "=ARRAYTOTEXT(A1:A3,1)", grid("n:1;t:x;b:1"))
add(F, "=ARRAYTOTEXT(A1)", "A1=n:42", "normal")
add(F, "=ARRAYTOTEXT(A1,1)", "A1=n:42")
add(F, "=ARRAYTOTEXT(A1:B2)", grid("blank n:2;n:3 blank"), "normal")
add(F, "=ARRAYTOTEXT(A1:B2,1)", grid("blank n:2;n:3 blank"))
add(F, "=ARRAYTOTEXT(A1:A2)", grid("e:#N/A;e:#DIV/0!"), "normal")
add(F, "=ARRAYTOTEXT(A1:A2,1)", grid("e:#N/A;e:#DIV/0!"))
add(F, "=ARRAYTOTEXT(A1:B2,1)", grid("b:1 b:0;t:TRUE t:FALSE"))
add(F, '=ARRAYTOTEXT({"a,b","a""b";"x;y","line"},1)')
add(F, "=ARRAYTOTEXT({1,-2,3.5},0)", mode="normal")
add(F, '=ARRAYTOTEXT({1,"a";TRUE,#N/A},1)')
add(F, "=ARRAYTOTEXT(A1,2)", "A1=n:1", "normal")
add(F, '=ARRAYTOTEXT({1,"001"},1)')
add(F, "=ARRAYTOTEXT(A1#,1)", "A1=f2:=SEQUENCE(2,2)")
add(F, "=LEN(ARRAYTOTEXT(A1:B2,0))", grid("n:1 n:2;n:3 n:4"), "normal")

# BYCOL: one scalar callback result per source column.
F = "BYCOL"
add(F, "=BYCOL(A1:B2,LAMBDA(c,SUM(c)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,MAX(c)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,MIN(c)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,AVERAGE(c)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,SUMSQ(c)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:C2,LAMBDA(c,COUNT(c)))", grid("n:1 blank t:x;n:2 n:3 t:y"))
add(F, "=BYCOL(A1:B3,LAMBDA(c,INDEX(c,2)))", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,c*2))", grid("n:1 n:2;n:3 n:4"))
add(F, '=BYCOL(A1:B2,LAMBDA(c,IFERROR(SUM(c),"bad")))', grid("e:#N/A n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,SUM(c)))", grid("e:#N/A n:2;n:3 n:4"))
add(F, "=BYCOL({1,2;3,4},LAMBDA(c,PRODUCT(c)))")
add(F, "=BYCOL({1,2,3},LAMBDA(c,SUM(c)))")
add(F, "=BYCOL({1;2;3},LAMBDA(c,SUM(c)))")
add(F, "=LET(f,LAMBDA(c,MAX(c)),BYCOL(A1:B2,f))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,LET(s,SUM(c),s*2)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,ROWS(c)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,ISERROR(INDEX(c,1))))", grid("e:#N/A n:2;n:3 n:4"))
add(F, "=BYCOL(A1:B2,LAMBDA(c,NA()))", grid("n:1 n:2;n:3 n:4"))

# BYROW: one scalar callback result per source row.
F = "BYROW"
add(F, "=BYROW(A1:B2,LAMBDA(r,SUM(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,MAX(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,MIN(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,SUMSQ(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:C2,LAMBDA(r,COUNT(r)))", grid("n:1 blank t:x;n:2 n:3 t:y"))
add(F, "=BYROW(A1:B3,LAMBDA(r,INDEX(r,1,2)))", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=BYROW(A1:B2,LAMBDA(r,AVERAGE(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,PRODUCT(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,r*2))", grid("n:1 n:2;n:3 n:4"))
add(F, '=BYROW(A1:B2,LAMBDA(r,IFERROR(SUM(r),"bad")))', grid("e:#N/A n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,SUM(r)))", grid("e:#N/A n:2;n:3 n:4"))
add(F, "=BYROW({1,2,3;4,5,6},LAMBDA(r,SUM(r)))")
add(F, "=BYROW({1,2,3},LAMBDA(r,SUM(r)))")
add(F, "=LET(f,LAMBDA(r,MAX(r)),BYROW(A1:B2,f))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,LET(s,SUM(r),s*2)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,COLUMNS(r)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,ISERROR(INDEX(r,1,1))))", grid("e:#N/A n:2;n:3 n:4"))
add(F, "=BYROW(A1:B2,LAMBDA(r,NA()))", grid("n:1 n:2;n:3 n:4"))

# CHOOSECOLS: positive/negative, repeated, array indices and errors.
F = "CHOOSECOLS"
add(F, "=CHOOSECOLS(A1:C2,1)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,3)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,1,3)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,3,1)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,-1)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,-1,-2)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,2,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,{1,3})", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,{1;3})", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS({1,2;3,4},2)")
add(F, "=CHOOSECOLS(A1:C2,3,1)", grid("blank e:#N/A t:x;n:4 blank b:1"))
add(F, "=CHOOSECOLS(A1:C2,0)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(A1:C2,4)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, '=CHOOSECOLS(A1:C2,"x")', grid("n:1 n:2 n:3;n:4 n:5 n:6"))
add(F, "=CHOOSECOLS(CHOOSECOLS(A1:D2,1,3,4),2)", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"))
add(F, "=LET(x,{1,2,3;4,5,6},CHOOSECOLS(x,3,1))")
add(F, "=CHOOSECOLS(A1#,2)", "A1=f2:=HSTACK({1,2},{3,4})")
add(F, "=CHOOSECOLS(TRANSPOSE(A1:B3),2)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))

# CHOOSEROWS: positive/negative, repeated, array indices and errors.
F = "CHOOSEROWS"
add(F, "=CHOOSEROWS(A1:B3,1)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,2)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,1,3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,3,1)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,-1)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,-1,-2)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,2,2)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,{1,3})", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,{1;3})", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS({1,2;3,4},2)")
add(F, "=CHOOSEROWS(A1:B3,3,1)", grid("blank e:#N/A;n:3 n:4;t:x b:1"))
add(F, "=CHOOSEROWS(A1:B3,0)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(A1:B3,4)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, '=CHOOSEROWS(A1:B3,"x")', grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=CHOOSEROWS(CHOOSEROWS(A1:C4,1,2,3,4),2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=LET(x,{1,2,3;4,5,6;7,8,9},CHOOSEROWS(x,3,1))")
add(F, "=CHOOSEROWS(A1#,2)", "A1=f2:=VSTACK({1,2},{3,4},{5,6})")
add(F, "=CHOOSEROWS(TRANSPOSE(A1:C2),2)", grid("n:1 n:2 n:3;n:4 n:5 n:6"))

# DROP: start/end row and column removal, empty-result errors.
F = "DROP"
add(F, "=DROP(A1:C4,1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,-1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,-2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,1,1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,-1,-1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,,1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,,-1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,1,1)", grid("t:h1 t:h2 t:h3;blank e:#N/A n:3;n:4 n:5 n:6;t:foot t:foot t:foot"))
add(F, "=DROP(A1:C4,0)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,1,0)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,99)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1:C4,1.5)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP({1,2;3,4},1)")
add(F, "=DROP(TRANSPOSE(A1:B3),,1)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=LET(x,A1:C4,DROP(x,1,1))", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=DROP(A1#,1)", "A1=f2:=SEQUENCE(3,2)")
add(F, "=ROWS(DROP(A1:C4,1))", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"), "normal")

# EXPAND: dimensions, omitted axes, padding and invalid sizes.
F = "EXPAND"
add(F, "=EXPAND(A1:B2,3,3)", grid("n:1 n:2;n:3 n:4"))
add(F, '=EXPAND(A1:B2,3,3,"-")', grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,3,3,0)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,3,3,FALSE)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,,3)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,3)", grid("n:1 n:2;n:3 n:4"))
add(F, '=EXPAND(A1,3,3,"x")', "A1=n:7")
add(F, "=EXPAND(A1:C1,3,3,0)", grid("n:1 n:2 n:3"))
add(F, '=EXPAND(A1:A3,3,4,"")', grid("n:1;n:2;n:3"))
add(F, "=EXPAND(A1:B2,2,2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,3,3,0)", grid("blank n:2;n:3 blank"))
add(F, "=EXPAND(A1:B2,3,3,0)", grid("e:#N/A n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,1,2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,2,1)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,0,2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1:B2,-1,2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=EXPAND(A1,2,2,#N/A)", "A1=n:7")
add(F, '=LET(x,{1,2},EXPAND(x,3,4,"z"))')
add(F, "=ROWS(EXPAND(A1:B2,3,3))", grid("n:1 n:2;n:3 n:4"), "normal")

# HSTACK: horizontal concatenation, unequal row padding and error preservation.
F = "HSTACK"
add(F, "=HSTACK(A1:B2,C1:D2)", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"))
add(F, "=HSTACK(A1:B2,C1:D2,E1:F1)", grid("n:1 n:2 n:3 n:4 n:5 n:6;n:7 n:8 n:9 n:10 n:11 n:12"))
add(F, "=HSTACK(A1:A3,B1:B2)", grid("n:1 n:2;n:3 n:4;n:5 blank"))
add(F, "=HSTACK(A1:A2,9)", grid("n:1;n:2"))
add(F, "=HSTACK(A1:A3,B1:B2)", grid("n:1 n:2;n:3 n:4;n:5 e:#N/A"))
add(F, "=HSTACK(A1:A2,B1:B2)", grid("e:#N/A t:x;n:2 b:1"))
add(F, "=HSTACK(A1:A2,{10,20})", grid("n:1;n:2"))
add(F, "=HSTACK(A1:A2,B1:B2,C1:C2)", grid("t:a n:1 b:1;t:b n:2 b:0"))
add(F, '=IFERROR(HSTACK(A1:A3,B1:B2),"bad")', grid("n:1 n:2;n:3 n:4;n:5 blank"))
add(F, "=HSTACK({1,2},{3,4})")
add(F, "=HSTACK(SEQUENCE(2),SEQUENCE(2,2))")
add(F, "=HSTACK(A1:B2,C1:D2)", grid("t:a t:b t:c t:d;t:e t:f t:g t:h"))
add(F, "=LET(x,{1,2},HSTACK(x,x*2))")
add(F, "=COLUMNS(HSTACK(A1:B2,C1:D2))", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"), "normal")
add(F, "=INDEX(HSTACK(A1:B2,C1:D2),2,3)", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"), "normal")
add(F, "=HSTACK(A1#,B1#)", "A1=f2:=SEQUENCE(2);B1=f2:=SEQUENCE(2,2)")
add(F, "=HSTACK(A1#,B1:B2)", "A1=f2:=SEQUENCE(2);B1=n:8;B2=n:9")
add(F, "=HSTACK(IFERROR(A1:A2,\"bad\"),{9})", grid("e:#N/A;n:2"))
add(F, "=TRANSPOSE(HSTACK(A1:B2,C1:D2))", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"))

# ISOMITTED: omitted LAMBDA parameters, distinct from blank/zero/error values.
F = "ISOMITTED"
add(F, "=LAMBDA(x,y,ISOMITTED(y))(1,)")
add(F, "=LAMBDA(x,y,ISOMITTED(y))(1,2)")
add(F, "=LAMBDA(x,ISOMITTED(x))()")
add(F, "=LAMBDA(x,ISOMITTED(x))(0)")
add(F, '=LAMBDA(x,ISOMITTED(x))("")')
add(F, "=LAMBDA(x,ISOMITTED(x))(#N/A)")
add(F, "=LAMBDA(x,ISOMITTED(x))(A1)", "A1=blank", "normal")
add(F, "=LAMBDA(x,y,IF(ISOMITTED(y),x,x+y))(5,)")
add(F, "=LAMBDA(x,y,IF(ISOMITTED(y),x,x+y))(5,7)")
add(F, "=LAMBDA(a,b,c,ISOMITTED(a)+ISOMITTED(b)+ISOMITTED(c))(,2,)")
add(F, "=LET(f,LAMBDA(x,ISOMITTED(x)),f())")
add(F, "=LET(f,LAMBDA(x,ISOMITTED(x)),f(99))")
add(F, "=MAP({1,2},LAMBDA(x,ISOMITTED(x)))")
add(F, "=BYROW({1,2;3,4},LAMBDA(r,ISOMITTED(INDEX(r,1,1))))")
add(F, "=REDUCE(0,{1,2},LAMBDA(a,x,IF(ISOMITTED(x),a,a+1)))", mode="normal")
add(F, "=LAMBDA(x,y,ISOMITTED(y))(A1,)", "A1=blank", "normal")
add(F, "=ISOMITTED(A1)", "A1=blank", "normal")
add(F, "=Optional(A1,)", "A1=n:3", "normal", options={"names":[{"scope":"*","name":"Optional","ref":"=LAMBDA(x,ISOMITTED(x))"}]})

# LAMBDA: inline/named invocation, parameter binding, arrays, errors and recursion.
F = "LAMBDA"
add(F, "=LAMBDA(x,x+1)(4)", mode="normal")
add(F, "=LAMBDA(a,b,a^2+b^2)(3,4)", mode="normal")
add(F, '=LAMBDA(txt,UPPER(txt))("mix")', mode="normal")
add(F, '=LAMBDA(x,IF(ISOMITTED(x),"omitted",x))()', mode="normal")
add(F, "=LAMBDA(x,y,IF(ISOMITTED(y),x,x+y))(4,)", mode="normal")
add(F, "=LET(f,LAMBDA(x,x*2),f(A1))", "A1=n:6", "normal")
add(F, "=MAP({1,2,3},LAMBDA(x,x+10))")
add(F, "=LAMBDA(v,SUM(v))({1,2;3,4})", mode="normal")
add(F, "=LAMBDA(v,TAKE(v,2))({1,2;3,4;5,6})")
add(F, "=LAMBDA(x,x/0)(1)", mode="normal")
add(F, "=LAMBDA(x,NA())(1)", mode="normal")
add(F, "=LAMBDA(x,IF(x>0,x,-x))(-9)", mode="normal")
add(F, "=LAMBDA(42)()", mode="normal")
add(F, "=LAMBDA(x,x)(A1#)", "A1=f2:=SEQUENCE(3)")
add(F, "=LAMBDA(x,x)(#N/A)", mode="normal")
add(F, '=LAMBDA(x,y,x&y)("a","b")', mode="normal")
add(F, "=LAMBDA(x,x)(TRUE)", mode="normal")
add(F, "=SQUARE(A1)", "A1=n:7", "normal", options={"names":[{"scope":"*","name":"SQUARE","ref":"=LAMBDA(x,x^2)"}]})
add(F, "=FACTX(5)", mode="normal", options={"names":[{"scope":"*","name":"FACTX","ref":"=LAMBDA(n,IF(n<=1,1,n*FACTX(n-1)))"}]})
add(F, "=LAMBDA(x,x+1)", mode="normal")

# LET: scalar/array bindings, dependency chains, blanks/errors and callback values.
F = "LET"
add(F, "=LET(x,5,SUM(x,1))", mode="normal")
add(F, "=LET(x,A1,y,x*2,x+y)", "A1=n:3", "normal")
add(F, "=LET(v,{1,2;3,4},SUM(v))", mode="normal")
add(F, "=LET(v,{1,2;3,4},v*2)")
add(F, '=LET(x,1/0,IFERROR(x,"caught"))', mode="normal")
add(F, "=LET(x,NA(),ISNA(x))", mode="normal")
add(F, '=LET(x,"a",y,x&"b",UPPER(y))', mode="normal")
add(F, "=LET(x,TRUE,IF(x,1,0))", mode="normal")
add(F, "=LET(x,A1,x)", "A1=blank", "normal")
add(F, "=LET(x,SEQUENCE(3),SUM(x))", mode="normal")
add(F, "=LET(x,SEQUENCE(2,2),x+10)")
add(F, "=LET(x,{1,2,3},FILTER(x,x>1))")
add(F, "=LET(f,LAMBDA(v,v^2),MAP({1,2,3},f))")
add(F, '=LET(x,A1,IF(ISBLANK(x),"blank","value"))', "A1=blank", "normal")
add(F, "=LET(x,5,x+1,x*2)", mode="normal")
add(F, '=LET(x,"a""b",x)', mode="normal")
add(F, "=LET(x,A1#,SUM(x))", "A1=f2:=SEQUENCE(2,2)", "normal")
add(F, "=LET(c,5,c)", mode="normal")
add(F, "=LET(x,A1,ISERROR(x))", "A1=e:#SPILL!", "normal")

# MAKEARRAY: generated shapes, index callbacks, cell-sized arrays and invalid sizes.
F = "MAKEARRAY"
add(F, "=MAKEARRAY(3,3,LAMBDA(rr,cc,rr*cc))")
add(F, "=MAKEARRAY(2,3,LAMBDA(rr,cc,rr+cc))")
add(F, "=MAKEARRAY(4,1,LAMBDA(rr,cc,rr^2))")
add(F, "=MAKEARRAY(1,4,LAMBDA(rr,cc,cc*10))")
add(F, '=MAKEARRAY(2,2,LAMBDA(rr,cc,IF(rr=cc,"diag","off")))')
add(F, '=MAKEARRAY(3,2,LAMBDA(rr,cc,rr&"-"&cc))')
add(F, '=MAKEARRAY(2,2,LAMBDA(rr,cc,CHOOSE(MOD(rr+cc,2),"odd","even")))')
add(F, "=MAKEARRAY(3,3,LAMBDA(rr,cc,A1))", "A1=n:7")
add(F, "=MAKEARRAY(ROWS(A1:B2),COLUMNS(A1:B2),LAMBDA(rr,cc,INDEX(A1:B2,rr,cc)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=MAKEARRAY(2,2,LAMBDA(rr,cc,NA()))")
add(F, "=MAKEARRAY(2,2,LAMBDA(rr,cc,1/0))")
add(F, "=MAKEARRAY(0,2,LAMBDA(rr,cc,rr+cc))")
add(F, "=MAKEARRAY(2,0,LAMBDA(rr,cc,rr+cc))")
add(F, "=MAKEARRAY(-1,2,LAMBDA(rr,cc,rr+cc))")
add(F, '=MAKEARRAY(2,"x",LAMBDA(rr,cc,rr+cc))')
add(F, "=MAKEARRAY(2,2,LAMBDA(rr,cc,rr))")
add(F, "=MAKEARRAY(2,2,LAMBDA(rr,cc,cc))")
add(F, "=MAKEARRAY(A1,A2,LAMBDA(rr,cc,rr*cc))", grid("n:2 n:3"))
add(F, "=LET(n,3,MAKEARRAY(n,n,LAMBDA(rr,cc,rr+cc)))")

# MAP: elementwise callbacks, multiple arrays, shape mismatch and error mapping.
F = "MAP"
add(F, "=MAP({1,2,3},LAMBDA(x,x^2))")
add(F, "=MAP({1;2;3},LAMBDA(x,x+1))")
add(F, "=MAP(A1:B2,LAMBDA(x,x*2))", grid("n:1 n:2;n:3 n:4"))
add(F, "=MAP(A1:A3,B1:B3,LAMBDA(a,b,a+b))", grid("n:1 n:10;n:2 n:20;n:3 n:30"))
add(F, "=MAP({1,2,3},{10,20,30},LAMBDA(a,b,a*b))")
add(F, '=MAP({TRUE,FALSE,TRUE},LAMBDA(x,IF(x,"Y","N")))')
add(F, '=MAP({"a","bb","ccc"},LAMBDA(s,LEN(s)))')
add(F, '=MAP(A1:A3,LAMBDA(x,IFERROR(1/x,"bad")))', grid("n:1;n:0;n:2"))
add(F, '=MAP(A1:A3,LAMBDA(x,IFERROR(x,"caught")))', grid("e:#N/A;n:2;e:#DIV/0!"))
add(F, "=MAP(A1:A2,LAMBDA(x,NA()))", grid("n:1;n:2"))
add(F, "=MAP(A1:A2,LAMBDA(x,x))", grid("blank;t:x"))
add(F, "=MAP(A1:A2,LAMBDA(x,x+1))", grid("e:#N/A;n:2"))
add(F, "=MAP({1,2},{10,20,30},LAMBDA(a,b,a+b))")
add(F, "=LET(f,LAMBDA(x,x^2),MAP({1,2,3},f))")
add(F, "=MAP(A1:B2,LAMBDA(x,LET(y,x*2,y+1)))", grid("n:1 n:2;n:3 n:4"))
add(F, "=MAP(SEQUENCE(2,2),LAMBDA(x,x+10))")
add(F, "=MAP(A1:A2,LAMBDA(x,ISOMITTED(x)))", grid("n:1;n:2"))
add(F, "=MAP(A1:A2,LAMBDA(a,b,a+b))", grid("n:1;n:2"))
add(F, "=MAP(A1#,LAMBDA(x,x*3))", "A1=f2:=SEQUENCE(2,2)")

# REDUCE: accumulators, omitted initial values, order, blanks and errors.
F = "REDUCE"
add(F, "=REDUCE(0,{1,2,3},LAMBDA(a,x,a+x))", mode="normal")
add(F, "=REDUCE(,{1,2,3},LAMBDA(a,x,a+x))", mode="normal")
add(F, "=REDUCE(0,{1,2,3},LAMBDA(a,x,a+x^2))", mode="normal")
add(F, "=REDUCE(1,{2,3,4},LAMBDA(a,x,a*x))", mode="normal")
add(F, "=REDUCE(,{2,3,4},LAMBDA(a,x,a*x))", mode="normal")
add(F, "=REDUCE(0,{3,1,4,2},LAMBDA(a,x,MAX(a,x)))", mode="normal")
add(F, '=REDUCE("",{"a","b","c"},LAMBDA(a,x,a&x))', mode="normal")
add(F, "=REDUCE(0,{1,2,4,5},LAMBDA(a,x,a+IF(ISEVEN(x),1,0)))", mode="normal")
add(F, "=REDUCE(0,{1,2;3,4},LAMBDA(a,x,a+x))", mode="normal")
add(F, '=REDUCE("z",{"a","b","c"},LAMBDA(a,x,a&x))', mode="normal")
add(F, "=REDUCE(TRUE,{TRUE,FALSE,TRUE},LAMBDA(a,x,AND(a,x)))", mode="normal")
add(F, "=REDUCE(0,{1,#N/A,3},LAMBDA(a,x,a+x))", mode="normal")
add(F, '=REDUCE(0,{1,#N/A,3},LAMBDA(a,x,IFERROR(a+x,"bad")))', mode="normal")
add(F, "=REDUCE(0,A1:A3,LAMBDA(a,x,a+x))", grid("n:1;blank;n:3"), "normal")
add(F, "=LET(f,LAMBDA(a,x,a+x),REDUCE(0,{1,2,3},f))", mode="normal")
add(F, "=LET(v,{1,2,3},REDUCE(10,v,LAMBDA(a,x,a+x)))", mode="normal")
add(F, "=REDUCE(0,{1,2},LAMBDA(a,a))", mode="normal")
add(F, '=REDUCE("",A1:A2,LAMBDA(a,x,a&x))', grid("t:a;t:b"), "normal")
add(F, "=REDUCE(0,A1#,LAMBDA(a,x,a+x))", "A1=f2:=SEQUENCE(2,2)", "normal")

# SCAN: every intermediate accumulator, shapes, omitted initial value and errors.
F = "SCAN"
add(F, "=SCAN(0,{1,2,3},LAMBDA(a,x,a+x))")
add(F, "=SCAN(,{1,2,3},LAMBDA(a,x,a+x))")
add(F, '=SCAN("",{"a","b","c"},LAMBDA(a,x,a&x))')
add(F, "=SCAN(1,{1,2,3,4},LAMBDA(a,x,a*x))")
add(F, "=SCAN(0,{3,1,4,2},LAMBDA(a,x,MAX(a,x)))")
add(F, "=SCAN(0,{1,2,4,5},LAMBDA(a,x,a+IF(ISEVEN(x),1,0)))")
add(F, "=SCAN(0,{1,2;3,4},LAMBDA(a,x,a+x))")
add(F, "=SCAN(0,{1;2;3},LAMBDA(a,x,a+x))")
add(F, "=SCAN(0,{1,-2,3},LAMBDA(a,x,a+x))")
add(F, "=LET(acc,10,SCAN(acc,{1,2},LAMBDA(a,x,a+x)))")
add(F, "=LET(f,LAMBDA(a,x,a+x),SCAN(0,{1,2,3},f))")
add(F, "=SCAN(0,{1,#N/A,3},LAMBDA(a,x,a+x))")
add(F, '=SCAN(0,{1,#N/A,3},LAMBDA(a,x,IFERROR(a+x,99)))')
add(F, "=SCAN(0,A1:A3,LAMBDA(a,x,a+x))", grid("n:1;blank;n:3"))
add(F, "=SCAN(TRUE,{TRUE,FALSE,TRUE},LAMBDA(a,x,AND(a,x)))")
add(F, "=SCAN(0,{1,2},LAMBDA(a,a))")
add(F, "=SCAN(0,A1#,LAMBDA(a,x,a+x))", "A1=f2:=SEQUENCE(2,2)")
add(F, "=INDEX(SCAN(0,{1,2,3},LAMBDA(a,x,a+x)),3)", mode="normal")
add(F, "=SCAN(0,{1,2,3},LAMBDA(a,x,a&x))")

# TAKE: contiguous start/end slices, omitted axes, clamping and empty errors.
F = "TAKE"
add(F, "=TAKE(A1:C4,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,-2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,,-2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,2,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,-2,-2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,,1)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,99)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,,99)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,0)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1:C4,1,0)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1,1)", "A1=n:7")
add(F, "=TAKE({1,2;3,4},-1)")
add(F, "=TAKE(A1:C4,2,2)", grid("blank e:#N/A n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=TAKE(A1#,2)", "A1=f2:=SEQUENCE(3,2)")
add(F, "=TAKE(TAKE(A1:C4,3),2,2)", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=LET(x,A1:C4,TAKE(x,-1,2))", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"))
add(F, "=ROWS(TAKE(A1:C4,-2))", grid("n:1 n:2 n:3;n:4 n:5 n:6;n:7 n:8 n:9;n:10 n:11 n:12"), "normal")

# TOCOL: row/column scan order and all ignore modes.
F = "TOCOL"
add(F, "=TOCOL(A1:B2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=TOCOL(A1:B2,0,FALSE)", grid("n:1 n:2;n:3 n:4"))
add(F, "=TOCOL(A1:B2,0,TRUE)", grid("n:1 n:2;n:3 n:4"))
add(F, "=TOCOL(A1:B2,1)", grid("n:1 blank;blank n:4"))
add(F, "=TOCOL(A1:B2,2)", grid("n:1 e:#N/A;e:#DIV/0! n:4"))
add(F, "=TOCOL(A1:B2,3)", grid("blank e:#N/A;e:#DIV/0! n:4"))
add(F, "=TOCOL(A1:B2,3,TRUE)", grid("blank e:#N/A;e:#DIV/0! n:4"))
add(F, "=TOCOL(A1:B2,0,TRUE)", grid("t:a b:1;n:2 t:b"))
add(F, "=TOCOL(A1:B2,2,TRUE)", grid("e:#N/A n:2;n:3 e:#DIV/0!"))
add(F, "=TOCOL(A1:B2,0,FALSE)", grid("blank n:2;n:3 blank"))
add(F, "=TOCOL({1,2,3;4,5,6})")
add(F, "=TOCOL({1;2;3})")
add(F, "=TOCOL({1,2,3})")
add(F, "=TOCOL(A1)", "A1=n:7")
add(F, "=TOCOL(A1:A3,1)", grid("t:;blank;t:x"))
add(F, "=TOCOL(HSTACK({1,2},{3,4}),0,TRUE)")
add(F, "=LET(x,{1,2;3,4},TOCOL(x,0,TRUE))")
add(F, "=SUM(TOCOL(A1:B2,1))", grid("n:1 blank;blank n:4"), "normal")
add(F, "=TOCOL(A1#)", "A1=f2:=SEQUENCE(2,2)")
add(F, "=INDEX(TOCOL({1,2;3,4}),4)", mode="normal")

# TOROW: row/column scan order and all ignore modes.
F = "TOROW"
add(F, "=TOROW(A1:B2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=TOROW(A1:B2,0,FALSE)", grid("n:1 n:2;n:3 n:4"))
add(F, "=TOROW(A1:B2,0,TRUE)", grid("n:1 n:2;n:3 n:4"))
add(F, "=TOROW(A1:B2,1)", grid("n:1 blank;blank n:4"))
add(F, "=TOROW(A1:B2,2)", grid("n:1 e:#N/A;e:#DIV/0! n:4"))
add(F, "=TOROW(A1:B2,3)", grid("blank e:#N/A;e:#DIV/0! n:4"))
add(F, "=TOROW(A1:B2,3,TRUE)", grid("blank e:#N/A;e:#DIV/0! n:4"))
add(F, "=TOROW(A1:B2,0,TRUE)", grid("t:a b:1;n:2 t:b"))
add(F, "=TOROW(A1:B2,2,TRUE)", grid("e:#N/A n:2;n:3 e:#DIV/0!"))
add(F, "=TOROW(A1:B2,0,FALSE)", grid("blank n:2;n:3 blank"))
add(F, "=TOROW({1,2,3;4,5,6})")
add(F, "=TOROW({1;2;3})")
add(F, "=TOROW({1,2,3})")
add(F, "=TOROW(A1)", "A1=n:7")
add(F, "=TOROW(A1:A3,1)", grid("t:;blank;t:x"))
add(F, "=TOROW(VSTACK({1,2},{3,4}),0,FALSE)")
add(F, "=LET(x,{1,2;3,4},TOROW(x,0,TRUE))")
add(F, "=SUM(TOROW(A1:B2,1))", grid("n:1 blank;blank n:4"), "normal")
add(F, "=TOROW(A1#)", "A1=f2:=SEQUENCE(2,2)")
add(F, "=INDEX(TOROW({1,2;3,4}),4)", mode="normal")

# TRANSPOSE: dynamic spills, legacy CSE, blanks/errors and spill obstruction.
F = "TRANSPOSE"
add(F, "=TRANSPOSE(A1:A3)", grid("n:1;n:2;n:3"))
add(F, "=TRANSPOSE(A1:C1)", grid("n:1 n:2 n:3"))
add(F, "=TRANSPOSE(A1:B3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=TRANSPOSE(A1:B2)", grid("blank e:#N/A;t:x b:1"))
add(F, "=TRANSPOSE({1,2,3;4,5,6})")
add(F, "=TRANSPOSE(A1)", "A1=n:7")
add(F, "=TRANSPOSE(A1:B2)", grid("t:a t:b;t:c t:d"))
add(F, "=TRANSPOSE(A1:B2)", "A1=f:=A2+1;B1=n:5;A2=n:2;B2=f:=B1*2")
add(F, "=TRANSPOSE(TRANSPOSE(A1:B3))", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, "=SUM(TRANSPOSE(A1:B2))", grid("n:1 n:2;n:3 n:4"), "normal")
add(F, "=INDEX(TRANSPOSE(A1:B3),2,3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"), "normal")
add(F, "=TRANSPOSE(A1:B3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"), "cse", rows=2, cols=3)
add(F, "=TRANSPOSE(A1:C1)", grid("n:1 n:2 n:3"), "cse", rows=3, cols=1)
add(F, "=TRANSPOSE(A1:B2)", grid("blank e:#N/A;t:x b:1"), "cse", rows=2, cols=2)
add(F, "=TRANSPOSE(A1#)", "A1=f2:=SEQUENCE(2,2)")
add(F, "=TRANSPOSE(LET(x,{1,2;3,4},x+10))")
add(F, "=TRANSPOSE(A1:C2)", grid("n:1 n:2 n:3;n:4 n:5 n:6"), "cse", rows=1, cols=3)
add(F, "=TRANSPOSE({1,2;3,4})", "H1=n:99", anchor="G1")
add(F, "=TRANSPOSE({TRUE,FALSE;#N/A,\"x\"})")

# VALUETOTEXT: scalar vs strict text, arrays, blanks/errors and invalid formats.
F = "VALUETOTEXT"
add(F, "=VALUETOTEXT(A1)", "A1=t:hello", "normal")
add(F, "=VALUETOTEXT(A1)", "A1=n:1234.5", "normal")
add(F, "=VALUETOTEXT(A1)", "A1=b:1", "normal")
add(F, "=VALUETOTEXT(#N/A)", mode="normal")
add(F, "=VALUETOTEXT(A1)", "A1=blank", "normal")
add(F, "=VALUETOTEXT(A1,1)", "A1=n:1234.5", "normal")
add(F, "=VALUETOTEXT(A1,1)", "A1=t:hello", "normal")
add(F, "=VALUETOTEXT(A1,1)", "A1=b:0", "normal")
add(F, "=VALUETOTEXT(#DIV/0!,1)", mode="normal")
add(F, "=VALUETOTEXT(A1,1)", "A1=blank", "normal")
add(F, "=VALUETOTEXT(A1)", "A1=t:001", "normal")
add(F, "=VALUETOTEXT({1,2;3,4})", mode="normal")
add(F, "=VALUETOTEXT({1,2;3,4},1)", mode="normal")
add(F, '=VALUETOTEXT({1,"a";TRUE,#N/A})', mode="normal")
add(F, '=VALUETOTEXT({1,"a";TRUE,#N/A},1)', mode="normal")
add(F, "=VALUETOTEXT(A1,2)", "A1=n:1", "normal")
add(F, "=VALUETOTEXT(A1,-1)", "A1=n:1", "normal")
add(F, "=LET(x,{1,\"a\";TRUE,#N/A},VALUETOTEXT(x,1))", mode="normal")
add(F, "=VALUETOTEXT(A1#)", "A1=f2:=SEQUENCE(2,2)", "normal")
add(F, "=LEN(VALUETOTEXT(A1,1))", "A1=t:hello", "normal")

# VSTACK: vertical concatenation, unequal width padding and error preservation.
F = "VSTACK"
add(F, "=VSTACK(A1:B2,C1:D2)", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"))
add(F, "=VSTACK(A1:B2,C1:D2,E1:F2)", grid("n:1 n:2 n:3 n:4 n:5 n:6;n:7 n:8 n:9 n:10 n:11 n:12"))
add(F, "=VSTACK(A1:B2,A3:A4)", grid("n:1 n:2;n:3 n:4;n:5 blank;n:6 blank"))
add(F, "=VSTACK(A1:B2,9)", grid("n:1 n:2;n:3 n:4"))
add(F, "=VSTACK(A1:B2,A3:A4)", grid("n:1 n:2;n:3 n:4;e:#N/A blank;n:6 blank"))
add(F, "=VSTACK(A1:B2,C1:D2)", grid("e:#N/A t:x;n:2 b:1;t:y n:3;t:z b:0"))
add(F, "=VSTACK({1,2},{3,4})")
add(F, "=VSTACK(A1:B2,C1:C2)", grid("t:a n:1 b:1;t:b n:2 b:0"))
add(F, '=IFERROR(VSTACK(A1:B2,A3:A4),"bad")', grid("n:1 n:2;n:3 n:4;n:5 blank;n:6 blank"))
add(F, "=VSTACK(SEQUENCE(2),SEQUENCE(2,2))")
add(F, "=LET(x,{1,2},VSTACK(x,x*2))")
add(F, "=COLUMNS(VSTACK(A1:B2,A3:A4))", grid("n:1 n:2;n:3 n:4;n:5 blank;n:6 blank"), "normal")
add(F, "=INDEX(VSTACK(A1:B2,C1:D2),3,2)", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"), "normal")
add(F, "=VSTACK(A1#,B1#)", "A1=f2:=SEQUENCE(2);B1=f2:=SEQUENCE(2)")
add(F, "=VSTACK(A1:A2,B1:B2)", "A1=f2:=SEQUENCE(2);B1=n:8;B2=n:9")
add(F, "=VSTACK(A1:B2,C1:C3)", grid("n:1 n:2;n:3 n:4;n:5 blank;n:6 blank;n:7 blank"))
add(F, "=TRANSPOSE(VSTACK({1,2},{3,4}))")
add(F, "=ROWS(VSTACK(A1:B2,C1:D2))", grid("n:1 n:2 n:3 n:4;n:5 n:6 n:7 n:8"), "normal")
add(F, '=VSTACK(IFERROR(A1:A2,"bad"),{9})', grid("e:#N/A;n:2"))

# WRAPCOLS: column-major wrapping, padding, one-dimensional requirement.
F = "WRAPCOLS"
add(F, "=WRAPCOLS(A1:G1,3)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, '=WRAPCOLS(A1:G1,3,"x")', grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:A7,3)", grid("n:1;n:2;n:3;n:4;n:5;n:6;n:7"))
add(F, "=WRAPCOLS(A1:G1,1)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:G1,7)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:G1,10)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:F1,3)", grid("n:1 n:2 n:3 n:4 n:5 n:6"))
add(F, "=WRAPCOLS(A1:G1,3,0)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, '=WRAPCOLS(A1:G1,3,"")', grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:G1,3,FALSE)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:G1,3)", grid("n:1 blank n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:G1,3)", grid("n:1 n:2 e:#N/A n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS({1,2,3,4,5},2)")
add(F, "=WRAPCOLS(A1:B2,2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=WRAPCOLS(A1:G1,0)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(A1:G1,-1)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, '=WRAPCOLS(A1:G1,"x")', grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPCOLS(TOROW(A1:B3,1,TRUE),3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, '=LET(v,{1,2,3,4,5},WRAPCOLS(v,2,"z"))')
add(F, "=ROWS(WRAPCOLS(A1:G1,3))", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"), "normal")
add(F, "=WRAPCOLS(A1#,2)", "A1=f2:=SEQUENCE(5,1)")

# WRAPROWS: row-major wrapping, padding, one-dimensional requirement.
F = "WRAPROWS"
add(F, "=WRAPROWS(A1:G1,3)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, '=WRAPROWS(A1:G1,3,"x")', grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:A7,3)", grid("n:1;n:2;n:3;n:4;n:5;n:6;n:7"))
add(F, "=WRAPROWS(A1:G1,1)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:G1,7)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:G1,10)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:F1,3)", grid("n:1 n:2 n:3 n:4 n:5 n:6"))
add(F, "=WRAPROWS(A1:G1,3,0)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, '=WRAPROWS(A1:G1,3,"")', grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:G1,3,FALSE)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:G1,3)", grid("n:1 blank n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:G1,3)", grid("n:1 n:2 e:#N/A n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS({1,2,3,4,5},2)")
add(F, "=WRAPROWS(A1:B2,2)", grid("n:1 n:2;n:3 n:4"))
add(F, "=WRAPROWS(A1:G1,0)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(A1:G1,-1)", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, '=WRAPROWS(A1:G1,"x")', grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"))
add(F, "=WRAPROWS(TOCOL(A1:B3,1,TRUE),3)", grid("n:1 n:2;n:3 n:4;n:5 n:6"))
add(F, '=LET(v,{1,2,3,4,5},WRAPROWS(v,2,"z"))')
add(F, "=COLUMNS(WRAPROWS(A1:G1,3))", grid("n:1 n:2 n:3 n:4 n:5 n:6 n:7"), "normal")
add(F, "=WRAPROWS(A1#,2)", "A1=f2:=SEQUENCE(5,1)")


EXPECTED = [
    "ARRAYTOTEXT", "BYCOL", "BYROW", "CHOOSECOLS", "CHOOSEROWS", "DROP",
    "EXPAND", "HSTACK", "ISOMITTED", "LAMBDA", "LET", "MAKEARRAY", "MAP",
    "REDUCE", "SCAN", "TAKE", "TOCOL", "TOROW", "TRANSPOSE", "VALUETOTEXT",
    "VSTACK", "WRAPCOLS", "WRAPROWS",
]


def validate() -> tuple[list[str], Counter]:
    with CATALOG.open(encoding="utf-8", newline="") as handle:
        selected = [
            row["name"]
            for row in csv.DictReader(handle, delimiter="\t")
            if row["official_status"] == "registered"
            and row["implemented"] == "no"
            and row["wave"] == "W5"
        ]
    assert selected == EXPECTED, (selected, EXPECTED)

    counts = Counter(function for function, *_ in PROBES)
    assert set(counts) == set(EXPECTED)
    assert all(counts[function] >= 15 for function in EXPECTED), counts
    assert len(PROBES) == len(set(PROBES)), "exact duplicate probes"

    ids: set[str] = set()
    per_function: Counter = Counter()
    address_re = re.compile(r"^([A-H])(\d+)$")
    for function, anchor, mode, rows, cols, formula, setup, options in PROBES:
        per_function[function] += 1
        probe_id = f"w5-{function.lower()}-{per_function[function]:03d}"
        assert probe_id not in ids
        ids.add(probe_id)
        assert formula.startswith("="), probe_id
        assert re.search(rf"(?i)\b{re.escape(function)}\s*\(", formula + options), probe_id
        assert mode in {"normal", "dynamic", "cse"}, probe_id
        assert rows >= 1 and cols >= 1, probe_id
        assert anchor == "J1" or (anchor == "G1" and function == "TRANSPOSE"), probe_id
        assert isinstance(json.loads(options), dict), probe_id
        assert "\t" not in formula and "\t" not in setup and "\t" not in options
        # Setup is restricted to A1:H20. Formula text is not mistaken for setup.
        if setup:
            for item in setup.split(";"):
                addr, spec = item.split("=", 1)
                match = address_re.fullmatch(addr)
                assert match and 1 <= int(match.group(2)) <= 20, (probe_id, addr)
                assert spec, (probe_id, item)
        # A lightweight lexical balance check, ignoring quoted Excel strings.
        depth = 0
        in_string = False
        i = 0
        while i < len(formula):
            ch = formula[i]
            if ch == '"':
                if in_string and i + 1 < len(formula) and formula[i + 1] == '"':
                    i += 2
                    continue
                in_string = not in_string
            elif not in_string:
                if ch == "(":
                    depth += 1
                elif ch == ")":
                    depth -= 1
                    assert depth >= 0, probe_id
            i += 1
        assert depth == 0 and not in_string, probe_id
    return selected, counts


def main() -> None:
    selected, counts = validate()
    lines = [
        "# W5 reference probes for desktop Excel, generated by gen_w5.py without Excel/COM.",
        "# v5 columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json",
        "# Setup cells are restricted to A1:H20; J1 isolates dynamic spills from setup.",
        "# modes: dynamic spills; normal scalar results; cse legacy array targets.",
        "# Selected catalog: official_status=registered, implemented=no, wave=W5 (23 functions).",
    ]
    serial: Counter = Counter()
    for function, anchor, mode, rows, cols, formula, setup, options in PROBES:
        serial[function] += 1
        probe_id = f"w5-{function.lower()}-{serial[function]:03d}"
        lines.append("\t".join(map(str, (probe_id, anchor, mode, rows, cols, formula, setup, options))))
    OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    written = [line for line in OUTPUT.read_text(encoding="utf-8").splitlines() if line and not line.startswith("#")]
    assert len(written) == len(PROBES)
    assert all(len(line.split("\t")) == 8 for line in written)
    print(f"wrote {OUTPUT}")
    print(f"functions={len(selected)} probes={len(PROBES)} min_per_function={min(counts.values())}")
    print("counts=" + ",".join(f"{name}:{counts[name]}" for name in selected))


if __name__ == "__main__":
    main()
