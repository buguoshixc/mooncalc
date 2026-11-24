#!/usr/bin/env python3
"""Generate the W4 real-Excel probe specification (no Excel/COM invocation).

Selection is read from corpus/spec/catalog.tsv: registered, implemented=no, W4.
The output is the eight-column v5 TSV consumed by run_probes3.ps1:
id, anchor, mode, rows, cols, formula, setup, options-json.

Finance/day-count choices follow Microsoft Support, notably:
- COUPDAYBS: https://support.microsoft.com/en-us/office/coupdaybs-function-eb9a8dfb-2fb2-4c61-8e5d-690b320cf872
- DAYS360: https://support.microsoft.com/en-us/office/days360-function-a2cead98-9e77-4691-8f2e-1587f113f1ef
- YEARFRAC: https://support.microsoft.com/en-us/office/yearfrac-function-3844141e-c76d-4143-82b6-208454ddc6a8
- WORKDAY.INTL: https://support.microsoft.com/en-us/office/workday-intl-function-a378391c-9ba7-4678-8a39-39611a9bf81d
- NETWORKDAYS.INTL: https://support.microsoft.com/en-us/office/networkdays-intl-function-a9b26239-4f20-46a1-9ab8-4e925bfd5e28
- Financial reference: https://support.microsoft.com/en-us/office/financial-functions-reference-5658d81e-6035-4f24-89c1-fbf124c2b1d8
- DATEDIF: https://support.microsoft.com/en-us/office/datedif-function-25dba1a4-2812-480b-84dd-8b32a451b35c

Only setup cells A1:H20 and the v5 n:/t:/b:/e:/f:/f2:/blank forms are used.
"""
from __future__ import annotations

import csv
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "corpus/spec/catalog.tsv"
OUT = ROOT / "corpus/probes/w4.tsv"

PROBES: dict[str, list[tuple[str, str]]] = {}


def D(y: int, m: int, d: int) -> str:
    return f"DATE({y},{m},{d})"


def add(name: str, *items: str | tuple[str, str]) -> None:
    assert name not in PROBES, name
    rows = []
    for item in items:
        if isinstance(item, str):
            rows.append((item, ""))
        else:
            rows.append(item)
    PROBES[name] = rows


# Accrued interest. ACCRINT defaults calc_method to TRUE; FALSE starts at
# first_interest when settlement is later. Basis 0..4 is shared by the family.
add(
    "ACCRINT",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2,0,TRUE)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2,1)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2,2)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2,3)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2,4)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,10,15)},0.1,1000,2,1,FALSE)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,10,15)},0.1,1000,2,1,TRUE)",
    f"=ACCRINT({D(2011,1,1)},{D(2012,1,1)},{D(2011,6,15)},0.08,2500,1,0)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,4,1)},{D(2011,2,15)},0.06,100,4,1)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,7,1)},0.1,1000,2,0)",
    f"=ACCRINT({D(2011,1,1)}+0.75,{D(2011,7,1)}+0.5,{D(2011,4,15)}+0.25,0.1,1000,2.9,1.9)",
    '=ACCRINT(DATE(2011,1,1),DATE(2011,7,1),DATE(2011,4,15),"0.1",1000,2,0)',
    '=ACCRINT(DATE(2011,1,1),DATE(2011,7,1),DATE(2011,4,15),0.1,1000,"2",0)',
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0,1000,2,0)",
    f"=ACCRINT({D(2011,1,1)},{D(2011,7,1)},{D(2011,4,15)},0.1,0,2,0)",
    f"=ACCRINT({D(2011,4,15)},{D(2011,7,1)},{D(2011,4,15)},0.1,1000,2,0)",
    ("=ACCRINT(A1,A2,A3,A4,A5,2,1)", f"A1=f:={D(2011,1,1)};A2=f2:={D(2011,7,1)};A3=e:#N/A;A4=n:0.1;A5=n:1000"),
)

add(
    "ACCRINTM",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,0)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,1)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,2)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,3)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,4)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,1,1)},0.1,1000,0)",
    f'=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},"0.1",1000,0)',
    '=ACCRINTM("2011-01-01",DATE(2011,7,1),0.1,1000,0)',
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},TRUE,1000,0)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,0,0)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0,1000,0)",
    f"=ACCRINTM({D(2011,7,1)},{D(2011,1,1)},0.1,1000,0)",
    f"=ACCRINTM({D(2011,1,1)}+0.9,{D(2011,7,1)}+0.1,0.1,1000,1.9)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,-1)",
    f"=ACCRINTM({D(2011,1,1)},{D(2011,7,1)},0.1,1000,5)",
    ("=ACCRINTM(A1,A2,A3,A4,1)", f"A1=f:={D(2011,1,1)};A2=f2:={D(2011,7,1)};A3=e:#N/A;A4=n:1000"),
)


def amortization_probes(name: str) -> None:
    c, p, e, s, n, r = "2400", D(2008,1,15), D(2008,12,31), "300", "1", "0.15"
    add(
        name,
        f"={name}({c},{p},{e},{s},{n},{r})",
        f"={name}({c},{p},{e},{s},{n},{r},0)",
        f"={name}({c},{p},{e},{s},{n},{r},1)",
        f"={name}({c},{p},{e},{s},{n},{r},3)",
        f"={name}({c},{p},{e},{s},{n},{r},4)",
        f"={name}({c},{p},{e},{s},2,{r},1)",
        f"={name}({c},{p},{e},{s},3,{r},1)",
        f"={name}({c},{D(2008,8,15)},{D(2008,12,31)},{s},{n},{r},1)",
        f"={name}({c},{e},{e},{s},{n},{r},1)",
        f"={name}({c},{p},{e},{s},1.9,{r},1)",
        f'={name}({c},{p},{e},{s},{n},"0.15",1)',
        f'={name}({c},"2008-08-15",{e},{s},{n},{r},1)',
        f"={name}({c},{p},{e},{s},{n},0,1)",
        f"={name}({c},{p},{e},{c},{n},{r},1)",
        f"={name}({c},{p},{e},{s},{n},{r},2)",
        f"={name}({c},{p},{D(2008,8,1)},{s},{n},{r},1)",
        (f"={name}(A1,A2,A3,A4,A5,A6,1)", f"A1=f:=2400;A2=f2:={p};A3=e:#N/A;A4=n:300;A5=n:1;A6=n:0.15"),
    )


amortization_probes("AMORDEGRC")
amortization_probes("AMORLINC")


def coupon_probes(name: str) -> None:
    s, m = D(2011,1,25), D(2011,11,15)
    add(
        name,
        f"={name}({s},{m},2,1)",
        f"={name}({s},{m},2)",
        f"={name}({s},{m},2,0)",
        f"={name}({s},{m},2,2)",
        f"={name}({s},{m},2,3)",
        f"={name}({s},{m},2,4)",
        f"={name}({s},{D(2012,11,15)},1,1)",
        f"={name}({s},{m},4,1)",
        f"={name}({D(2011,5,15)},{D(2012,11,15)},2,1)",
        f"={name}({D(2024,2,29)},{D(2024,7,31)},4,1)",
        f"={name}({s}+0.75,{m}+0.5,2.9,1.9)",
        f'={name}("2011-01-25",{m},2,1)',
        f'={name}({s},{m},"2",1)',
        f"={name}({s},{m},3,1)",
        f"={name}({s},{m},2,5)",
        f"={name}({m},{m},2,1)",
        (f"={name}(A1,A2,A3,1)", f"A1=f:={s};A2=f2:={m};A3=e:#N/A"),
    )


for _name in ("COUPDAYBS", "COUPDAYS", "COUPDAYSNC", "COUPNCD", "COUPNUM", "COUPPCD"):
    coupon_probes(_name)


def cumulative_annuity_probes(name: str) -> None:
    r, n, pv = "0.05/12", "360", "200000"
    add(
        name,
        f"={name}({r},{n},{pv},1,12,0)",
        f"={name}({r},{n},{pv},1,12,1)",
        f"={name}({r},{n},{pv},6,6,0)",
        f"={name}({r},{n},{pv},1,{n},0)",
        f"={name}(0,{n},{pv},1,12,0)",
        f"={name}(-0.01,{n},{pv},1,12,0)",
        f"={name}({r},{n},-{pv},1,12,0)",
        f"={name}({r},360.9,{pv},1,12,0)",
        f"={name}({r},{n},{pv},1.9,12.9,0)",
        f"={name}({r},{n},{pv},0,12,0)",
        f"={name}({r},{n},{pv},1,361,0)",
        f"={name}({r},{n},{pv},12,1,0)",
        f"={name}({r},{n},{pv},1,12,2)",
        f'={name}("0.05",{n},{pv},1,12,0)',
        f'={name}({r},"360",{pv},1,12,0)',
        f"={name}({r},{n},TRUE,1,12,0)",
        (f"={name}(A1,A2,A3,1,12,0)", f"A1=f:=0.05/12;A2=f2:=360;A3=e:#N/A"),
    )


cumulative_annuity_probes("CUMIPMT")
cumulative_annuity_probes("CUMPRINC")

add(
    "DATEDIF",
    f'=DATEDIF({D(2001,1,1)},{D(2003,1,1)},"Y")',
    f'=DATEDIF({D(2001,6,1)},{D(2002,8,15)},"M")',
    f'=DATEDIF({D(2001,6,1)},{D(2002,8,15)},"D")',
    f'=DATEDIF({D(2001,6,1)},{D(2002,8,15)},"MD")',
    f'=DATEDIF({D(2001,6,1)},{D(2002,8,15)},"YM")',
    f'=DATEDIF({D(2001,6,1)},{D(2002,8,15)},"YD")',
    f'=DATEDIF({D(2024,2,29)},{D(2025,2,28)},"Y")',
    f'=DATEDIF({D(2024,1,31)},{D(2024,2,29)},"M")',
    f'=DATEDIF({D(2024,2,29)},{D(2024,2,29)},"D")',
    f'=DATEDIF({D(2024,3,1)},{D(2024,2,29)},"D")',
    f'=DATEDIF({D(2001,1,30)},{D(2003,1,29)},"Q")',
    f'=DATEDIF({D(2001,1,30)},{D(2003,1,29)},"y")',
    f'=DATEDIF("2001-01-30",{D(2003,1,29)},"Y")',
    f'=DATEDIF({D(2001,1,30)},"2003-01-29","Y")',
    f'=DATEDIF({D(2001,1,30)}+0.9,{D(2003,1,29)}+0.1,"Y")',
    ("=DATEDIF(A1,A2,A3)", f"A1=f:={D(2001,1,30)};A2=f2:={D(2003,1,29)};A3=e:#N/A"),
    ("=DATEDIF(A1,A2,A3)", f"A1=f:={D(2001,1,30)};A2=f2:={D(2003,1,29)};A3=blank"),
)

add(
    "DATEVALUE",
    '=DATEVALUE("2024-02-29")',
    '=DATEVALUE("29-Feb-2024")',
    '=DATEVALUE("February 29, 2024")',
    '=DATEVALUE("2023-02-29")',
    '=DATEVALUE("2024-13-01")',
    '=DATEVALUE("1900-01-01")',
    '=DATEVALUE("9999-12-31")',
    "=DATEVALUE(45292)",
    '=DATEVALUE("45292")',
    '=DATEVALUE("  2024-02-29  ")',
    "=DATEVALUE(TRUE)",
    ("=DATEVALUE(A1)", "A1=blank"),
    '=DATEVALUE("not a date")',
    '=DATEVALUE("2024-02-29 12:34:56")',
    '=DATEVALUE("01/02/2024")',
    ("=DATEVALUE(A1)", "A1=e:#N/A"),
    ("=DATEVALUE(A1)", "A1=f2:=TEXT(DATE(2024,2,29),\"yyyy-mm-dd\")"),
)

add(
    "DAYS",
    f"=DAYS({D(2024,3,1)},{D(2024,2,28)})",
    f"=DAYS({D(2024,2,29)},{D(2024,2,29)})",
    f"=DAYS({D(2024,2,28)},{D(2024,3,1)})",
    f"=DAYS({D(2023,3,1)},{D(2023,2,28)})",
    f"=DAYS({D(1900,3,1)},{D(1900,2,28)})",
    f"=DAYS({D(9999,12,31)},{D(1900,1,1)})",
    f"=DAYS({D(2024,3,1)}+0.9,{D(2024,2,28)}+0.1)",
    '=DAYS("45292","45291")',
    "=DAYS(TRUE,FALSE)",
    ("=DAYS(A1,A2)", "A1=blank;A2=n:1"),
    '=DAYS("2024-03-01",DATE(2024,2,28))',
    ("=DAYS(A1,A2)", "A1=e:#N/A;A2=n:1"),
    ("=DAYS(A1,A2)", f"A1=f:={D(2024,3,1)};A2=f2:={D(2024,2,28)}"),
    "=DAYS(2958465,0)",
    "=DAYS(-1,0)",
    '=DAYS("1","0")',
    "=DAYS(1.9,0.1)",
)

add(
    "DAYS360",
    f"=DAYS360({D(2008,1,30)},{D(2008,2,1)})",
    f"=DAYS360({D(2008,1,30)},{D(2008,2,1)},FALSE)",
    f"=DAYS360({D(2008,1,30)},{D(2008,2,1)},TRUE)",
    f"=DAYS360({D(2008,1,31)},{D(2008,3,31)})",
    f"=DAYS360({D(2008,1,31)},{D(2008,3,31)},TRUE)",
    f"=DAYS360({D(2008,1,1)},{D(2008,2,29)})",
    f"=DAYS360({D(2008,2,29)},{D(2008,3,31)})",
    f"=DAYS360({D(2008,3,31)},{D(2008,1,1)})",
    f"=DAYS360({D(2008,2,29)},{D(2008,2,29)})",
    f"=DAYS360({D(2008,1,31)}+0.9,{D(2008,3,31)}+0.1,1.9)",
    '=DAYS360("39448","39479")',
    '=DAYS360("2008-01-31",DATE(2008,3,31),TRUE)',
    "=DAYS360(TRUE,FALSE,FALSE)",
    ("=DAYS360(A1,A2)", "A1=blank;A2=n:1"),
    ("=DAYS360(A1,A2)", "A1=e:#N/A;A2=n:1"),
    ("=DAYS360(A1,A2,A3)", f"A1=f:={D(2008,1,31)};A2=f2:={D(2008,3,31)};A3=b:1"),
    f"=DAYS360({D(1900,2,28)},{D(1900,3,1)},FALSE)",
)

add(
    "DB",
    "=DB(24000,3000,10,1,12)",
    "=DB(24000,3000,10,2,12)",
    "=DB(24000,3000,10,10,12)",
    "=DB(24000,3000,10,1,1)",
    "=DB(24000,3000,10,1,6)",
    "=DB(24000,3000,10,1,0)",
    "=DB(24000,3000,18,5,12)",
    "=DB(24000,3000,10.9,5.9,12.9)",
    "=DB(3000,3000,10,1,12)",
    "=DB(24000,0,10,1,12)",
    "=DB(0,0,10,1,12)",
    "=DB(-24000,3000,10,1,12)",
    "=DB(24000,3000,0,1,12)",
    "=DB(24000,3000,10,0,12)",
    "=DB(24000,3000,10,11,12)",
    '=DB("24000",3000,10,1,"12")',
    ("=DB(A1,A2,A3,A4,A5)", "A1=f:=24000;A2=f2:=3000;A3=e:#N/A;A4=n:1;A5=n:12"),
)

add(
    "DDB",
    "=DDB(24000,3000,10,1)",
    "=DDB(24000,3000,10,2)",
    "=DDB(24000,3000,10,10)",
    "=DDB(24000,3000,10,1,2)",
    "=DDB(24000,3000,10,2,1.5)",
    "=DDB(24000,3000,10,5,3)",
    "=DDB(24000,3000,120,1,2)",
    "=DDB(24000,3000,10.9,5.9,1.5)",
    "=DDB(3000,3000,10,1)",
    "=DDB(24000,0,10,1)",
    "=DDB(0,0,10,1)",
    "=DDB(24000,3000,0,1)",
    "=DDB(24000,3000,10,0)",
    "=DDB(24000,3000,10,11)",
    '=DDB("24000","3000","10","1","2")',
    "=DDB(24000,3000,TRUE,1)",
    ("=DDB(A1,A2,A3,A4,A5)", "A1=f:=24000;A2=f2:=3000;A3=e:#N/A;A4=n:1;A5=n:2"),
)


def discounted_security_probes(name: str, third: str) -> None:
    s, m = D(2011,1,25), D(2011,11,15)
    add(
        name,
        f"={name}({s},{m},{third},100)",
        f"={name}({s},{m},{third},100,0)",
        f"={name}({s},{m},{third},100,1)",
        f"={name}({s},{m},{third},100,2)",
        f"={name}({s},{m},{third},100,3)",
        f"={name}({s},{m},{third},100,4)",
        f"={name}({s},{m},100,100,1)",
        f"={name}({s},{m},105,100,1)",
        f"={name}({s},{m},0,100,1)",
        f"={name}({s},{m},{third},0,1)",
        f'={name}({s},{m},"{third}",100,1)',
        f'={name}("2011-01-25",{m},{third},100,1)',
        f"={name}({s}+0.75,{m}+0.25,{third},100,1.9)",
        f"={name}({s},{m},{third},100,-1)",
        f"={name}({s},{m},{third},100,5)",
        f"={name}({m},{m},{third},100,1)",
        (f"={name}(A1,A2,A3,A4,1)", f"A1=f:={s};A2=f2:={m};A3=e:#N/A;A4=n:100"),
    )


discounted_security_probes("DISC", "97.5")
discounted_security_probes("INTRATE", "100000")
discounted_security_probes("PRICEDISC", "0.05")
discounted_security_probes("RECEIVED", "0.05")
discounted_security_probes("YIELDDISC", "97.5")


def dollar_price_probes(name: str) -> None:
    base = "1.02" if name == "DOLLARDE" else "1.125"
    add(
        name,
        f"={name}({base},2)",
        f"={name}({base},8)",
        f"={name}({base},16)",
        f"={name}({base},32)",
        f"={name}({base},1)",
        f"={name}({base},2.9)",
        f"={name}(-{base},8)",
        f"={name}(0,8)",
        f"={name}(1,8)",
        f"={name}(1000000.125,32)",
        f'={name}("{base}","8")',
        f"={name}(TRUE,8)",
        f"={name}({base},0)",
        f"={name}({base},-1)",
        f"={name}({base},0.9)",
        (f"={name}(A1,A2)", "A1=f:=1.125;A2=f2:=8"),
        (f"={name}(A1,A2)", "A1=e:#N/A;A2=n:8"),
    )


dollar_price_probes("DOLLARDE")
dollar_price_probes("DOLLARFR")


def duration_probes(name: str) -> None:
    s, m = D(2018,7,1), D(2048,1,1)
    add(
        name,
        f"={name}({s},{m},0.05,0.06,2)",
        f"={name}({s},{m},0.05,0.06,2,0)",
        f"={name}({s},{m},0.05,0.06,2,1)",
        f"={name}({s},{m},0.05,0.06,2,2)",
        f"={name}({s},{m},0.05,0.06,2,3)",
        f"={name}({s},{m},0.05,0.06,2,4)",
        f"={name}({s},{m},0.05,0.06,1,1)",
        f"={name}({s},{m},0.05,0.06,4,1)",
        f"={name}({s},{m},0,0.06,2,1)",
        f"={name}({s},{m},0.05,0,2,1)",
        f"={name}({D(2024,2,29)},{D(2029,2,28)},0.04,0.05,4,1)",
        f"={name}({s}+0.75,{m}+0.25,0.05,0.06,2.9,1.9)",
        f'={name}({s},{m},"0.05",0.06,2,1)',
        f'={name}({s},{m},0.05,0.06,"2",1)',
        f"={name}({s},{m},0.05,0.06,3,1)",
        f"={name}({s},{m},0.05,0.06,2,5)",
        (f"={name}(A1,A2,A3,A4,A5,A6)", f"A1=f:={s};A2=f2:={m};A3=e:#N/A;A4=n:0.05;A5=n:0.06;A6=n:2"),
    )


duration_probes("DURATION")
duration_probes("MDURATION")

add(
    "EDATE",
    f"=EDATE({D(2024,1,31)},1)",
    f"=EDATE({D(2024,1,31)},-1)",
    f"=EDATE({D(2024,3,31)},-1)",
    f"=EDATE({D(2024,2,29)},12)",
    f"=EDATE({D(2024,2,29)},48)",
    f"=EDATE({D(2024,2,29)},0)",
    f"=EDATE({D(2024,1,31)},1.9)",
    f"=EDATE({D(2024,1,31)},-1.9)",
    '=EDATE(DATE(2024,1,31),"1")',
    "=EDATE(DATE(2024,1,31),TRUE)",
    '=EDATE("2024-01-31",1)',
    f"=EDATE({D(2024,1,31)}+0.9,1)",
    f"=EDATE({D(9999,12,31)},1)",
    f"=EDATE({D(1900,1,1)},-1)",
    ("=EDATE(A1,A2)", "A1=e:#N/A;A2=n:1"),
    ("=EDATE(A1,A2)", f"A1=f:={D(2024,1,31)};A2=f2:=1"),
    ("=EDATE(A1,A2)", "A1=f:=DATE(2024,1,31);A2=blank"),
)


def interest_rate_probes(name: str) -> None:
    add(
        name,
        f"={name}(0.1,12)",
        f"={name}(0,12)",
        f"={name}(-0.1,12)",
        f"={name}(0.1,1)",
        f"={name}(0.1,2)",
        f"={name}(0.1,4)",
        f"={name}(0.1,365)",
        f"={name}(1,12)",
        f"={name}(0.1,12.9)",
        f"={name}(0.1,0.9)",
        f"={name}(0.1,0)",
        f"={name}(0.1,-1)",
        f'={name}("0.1","12")',
        f"={name}(TRUE,12)",
        f"={name}(0.1,1000000)",
        (f"={name}(A1,A2)", "A1=f:=0.1;A2=f2:=12"),
        (f"={name}(A1,A2)", "A1=e:#N/A;A2=n:12"),
    )


interest_rate_probes("EFFECT")
interest_rate_probes("NOMINAL")

add(
    "FV",
    "=FV(0.05/12,360,-200000)",
    "=FV(0.05/12,360,-200000,0,0)",
    "=FV(0.05/12,360,-200000,0,1)",
    "=FV(0,10,-100,0,0)",
    "=FV(0.05,10,100,0,0)",
    "=FV(-0.01,10,-100,0,0)",
    "=FV(0.05,0,-100,0,0)",
    "=FV(0.05,10,0,-1000,0)",
    "=FV(0.05,10,-100,-1000,0)",
    "=FV(0.05,10.9,-100,0,0)",
    '=FV("0.05","10","-100","0","0")',
    "=FV(TRUE,10,-100)",
    "=FV(0.05,10,-100,0,2)",
    "=FV(0.05,10,,0,0)",
    ("=FV(A1,A2,A3,A4,A5)", "A1=f:=0.05;A2=f2:=10;A3=e:#N/A;A4=n:0;A5=n:0"),
    ("=FV(A1,A2,A3)", "A1=f:=0.05;A2=f2:=10;A3=n:-100"),
    "=FV(1,1000,-1)",
)

add(
    "FVSCHEDULE",
    "=FVSCHEDULE(1000,{0.01;0.02;0.03})",
    ("=FVSCHEDULE(1000,A1:A3)", "A1=n:0.01;A2=n:0.02;A3=n:0.03"),
    "=FVSCHEDULE(1000,{0;0;0})",
    "=FVSCHEDULE(1000,{-0.01;-0.02;-0.03})",
    ("=FVSCHEDULE(1000,A1:A3)", "A1=n:0.01;A2=blank;A3=n:0.03"),
    ("=FVSCHEDULE(1000,A1:A3)", "A1=n:0.01;A2=t:abc;A3=n:0.03"),
    ("=FVSCHEDULE(1000,A1:A3)", "A1=n:0.01;A2=b:1;A3=n:0.03"),
    ("=FVSCHEDULE(1000,A1:A3)", "A1=n:0.01;A2=e:#N/A;A3=n:0.03"),
    "=FVSCHEDULE(0,{0.1;0.2})",
    "=FVSCHEDULE(-1000,{0.1;0.2})",
    '=FVSCHEDULE(1000,"0.1")',
    '=FVSCHEDULE("1000",{0.1;0.2})',
    ("=FVSCHEDULE(1000,A1:A2)", "A1=f:=0.1;A2=f2:=0.2"),
    "=FVSCHEDULE(1000,{1;1;1})",
    ("=FVSCHEDULE(1000,A1:A8)", "A1=n:0.001;A2=n:0.002;A3=n:0.003;A4=n:0.004;A5=n:0.005;A6=n:0.006;A7=n:0.007;A8=n:0.008"),
    "=FVSCHEDULE(1000,0.1)",
    ("=FVSCHEDULE(A1,{0.1})", "A1=e:#N/A"),
)


def time_component_probes(name: str) -> None:
    if name == "HOUR":
        near = "TIME(13,45,30)-1/86400"
        fraction = "TIME(13,45,30)+0.999/86400"
    elif name == "MINUTE":
        near = "TIME(13,45,30)-1/86400"
        fraction = "TIME(13,45,30)+0.999/86400"
    else:
        near = "TIME(13,45,59)+0.5/86400"
        fraction = "TIME(13,45,59)+0.999/86400"
    add(
        name,
        f"={name}(0)",
        f"={name}(0.5)",
        f"={name}(TIME(13,45,30))",
        f"={name}({D(2024,2,29)}+TIME(23,59,59))",
        f"={name}({near})",
        f"={name}({fraction})",
        f"={name}(-0.5)",
        f'={name}("0.5")',
        f'={name}("13:45:30")',
        f"={name}(TRUE)",
        (f"={name}(A1)", "A1=blank"),
        (f"={name}(A1)", "A1=e:#N/A"),
        f"={name}(2958465)",
        f"={name}({D(2024,2,29)}+0.99999)",
        (f"={name}(A1)", "A1=f:=TIME(7,8,9)"),
        (f"={name}(A1)", "A1=f2:=TIME(17,18,19)"),
        (f"={name}(A1+A2)", "A1=f:=DATE(2024,2,29);A2=f2:=TIME(6,7,8)"),
    )


time_component_probes("HOUR")
time_component_probes("MINUTE")
time_component_probes("SECOND")

add(
    "IPMT",
    "=IPMT(0.05/12,360,200000,1)",
    "=IPMT(0.05/12,360,200000,12)",
    "=IPMT(0.05/12,360,200000,24,0,0)",
    "=IPMT(0.05/12,360,200000,1,0,1)",
    "=IPMT(0,360,200000,1)",
    "=IPMT(-0.01,360,200000,1)",
    "=IPMT(0.05/12,360,200000,0)",
    "=IPMT(0.05/12,360,200000,361)",
    "=IPMT(0.05/12,360,200000,1,-10000,0)",
    "=IPMT(0.05/12,360.9,200000,12.9)",
    '=IPMT("0.05",360,200000,"12")',
    "=IPMT(0.05/12,360,TRUE,1)",
    "=IPMT(0.05/12,360,200000,1,0,2)",
    "=IPMT(0.05/12,360,,1)",
    ("=IPMT(A1,A2,A3,A4,A5,A6)", "A1=f:=0.05/12;A2=f2:=360;A3=e:#N/A;A4=n:1;A5=n:0;A6=n:0"),
    ("=IPMT(A1,A2,A3,A4)", "A1=f:=0.05/12;A2=f2:=360;A3=n:200000;A4=n:1"),
    "=IPMT(0.05/12,1,100,1)",
)

add(
    "IRR",
    ("=IRR(A1:A5)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    ("=IRR(A1:A5,0)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    ("=IRR(A1:A5,0.5)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    "=IRR({-1000,300,400,500,600})",
    "=IRR({-100,110})",
    "=IRR({-100,0,120})",
    ("=IRR(A1:A4)", "A1=n:-100;A2=blank;A3=n:50;A4=n:60"),
    ("=IRR(A1:A4)", "A1=n:-100;A2=t:abc;A3=n:50;A4=n:60"),
    ("=IRR(A1:A4)", "A1=n:-100;A2=b:1;A3=n:50;A4=n:60"),
    "=IRR({1,2,3})",
    "=IRR({-1,-2,-3})",
    "=IRR({-1,0,1})",
    "=IRR({-100})",
    "=IRR({-100,230,-132},0.1)",
    "=IRR({-100,230,-132},-0.1)",
    ("=IRR(A1:A3)", "A1=n:-100;A2=e:#N/A;A3=n:120"),
    ("=IRR(A1:A3)", "A1=f:=-100;A2=f2:=50;A3=f:=70"),
    '=IRR("100")',
)

add(
    "ISOWEEKNUM",
    f"=ISOWEEKNUM({D(2021,1,1)})",
    f"=ISOWEEKNUM({D(2021,1,4)})",
    f"=ISOWEEKNUM({D(2023,1,1)})",
    f"=ISOWEEKNUM({D(2024,12,30)})",
    f"=ISOWEEKNUM({D(2025,1,5)})",
    f"=ISOWEEKNUM({D(2024,2,29)})",
    f"=ISOWEEKNUM({D(2000,1,1)})",
    f"=ISOWEEKNUM({D(1900,1,1)})",
    f"=ISOWEEKNUM({D(9999,12,31)})",
    f"=ISOWEEKNUM({D(2024,2,29)}+0.9)",
    "=ISOWEEKNUM(45292)",
    '=ISOWEEKNUM("45292")',
    '=ISOWEEKNUM("2024-02-29")',
    "=ISOWEEKNUM(TRUE)",
    ("=ISOWEEKNUM(A1)", "A1=blank"),
    ("=ISOWEEKNUM(A1)", "A1=e:#N/A"),
    ("=ISOWEEKNUM(A1)", f"A1=f:={D(2024,12,30)};A2=f2:={D(2025,1,5)}"),
)

add(
    "ISPMT",
    "=ISPMT(0.05,4,20000,1)",
    "=ISPMT(0.05,4,20000,2)",
    "=ISPMT(0.05,4,20000,4)",
    "=ISPMT(0,4,20000,1)",
    "=ISPMT(-0.05,4,20000,1)",
    "=ISPMT(0.05,4.9,20000,1.9)",
    "=ISPMT(0.05,4,20000,0)",
    "=ISPMT(0.05,4,20000,5)",
    "=ISPMT(0.05,4,-20000,1)",
    '=ISPMT("0.05","4","20000","1")',
    "=ISPMT(TRUE,4,20000,1)",
    "=ISPMT(0.05,4,,1)",
    "=ISPMT(0.05,0,20000,1)",
    ("=ISPMT(A1,A2,A3,A4)", "A1=f:=0.05;A2=f2:=4;A3=e:#N/A;A4=n:1"),
    ("=ISPMT(A1,A2,A3,A4)", "A1=f:=0.05;A2=f2:=4;A3=n:20000;A4=n:1"),
    "=ISPMT(1,1000,1,1)",
    "=ISPMT(0.05,4,20000,-1)",
)

add(
    "MIRR",
    ("=MIRR(A1:A5,0.05,0.08)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    ("=MIRR(A1:A5,0,0)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    ("=MIRR(A1:A5,-0.05,0.08)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    ("=MIRR(A1:A5,0.08,-0.05)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"),
    "=MIRR({-1000,300,400,500,600},0.05,0.08)",
    ("=MIRR(A1:A4,0.05,0.08)", "A1=n:-100;A2=blank;A3=n:50;A4=n:60"),
    ("=MIRR(A1:A4,0.05,0.08)", "A1=n:-100;A2=t:abc;A3=n:50;A4=n:60"),
    ("=MIRR(A1:A4,0.05,0.08)", "A1=n:-100;A2=b:1;A3=n:50;A4=n:60"),
    "=MIRR({1,2,3},0.05,0.08)",
    "=MIRR({-1,-2,-3},0.05,0.08)",
    "=MIRR({-100,0,120},0.05,0.08)",
    "=MIRR({0,0,0},0.05,0.08)",
    ("=MIRR(A1:A3,0.05,0.08)", "A1=n:-100;A2=e:#N/A;A3=n:120"),
    ("=MIRR(A1:A3,A4,A5)", "A1=f:=-100;A2=f2:=50;A3=f:=70;A4=n:0.05;A5=n:0.08"),
    '=MIRR("100",0.05,0.08)',
    "=MIRR({-100,110},TRUE,FALSE)",
    "=MIRR({-100,110},0.05,-1)",
    "=MIRR({-100,110},0,0.08)",
)

add(
    "NETWORKDAYS",
    f"=NETWORKDAYS({D(2024,1,1)},{D(2024,1,31)})",
    f"=NETWORKDAYS({D(2024,1,1)},{D(2024,1,1)})",
    f"=NETWORKDAYS({D(2024,1,31)},{D(2024,1,1)})",
    f"=NETWORKDAYS({D(2024,1,1)},{D(2024,1,7)})",
    f"=NETWORKDAYS({D(2024,1,6)},{D(2024,1,7)})",
    ("=NETWORKDAYS(A1,A2,A3:A4)", f"A1=f:={D(2024,1,1)};A2=f2:={D(2024,1,31)};A3=n:45292;A4=n:45296"),
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),A1:A2)", "A1=f:=DATE(2024,1,2);A2=f2:=DATE(2024,1,3)"),
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),A1:A2)", "A1=n:45292;A2=n:45292"),
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),A1)", "A1=n:1"),
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),A1:A2)", "A1=n:45292;A2=blank"),
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),A1:A2)", "A1=n:45292;A2=t:holiday"),
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),{45292,45293})", ""),
    '=NETWORKDAYS("2024-01-01",DATE(2024,1,10))',
    ("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),A1)", "A1=e:#N/A"),
    f"=NETWORKDAYS({D(2024,1,1)}+0.9,{D(2024,1,10)}+0.1)",
    f"=NETWORKDAYS({D(1900,1,1)},{D(1900,1,10)})",
    ("=NETWORKDAYS(A1,A2)", f"A1=f:={D(2024,1,1)};A2=f2:={D(2024,1,10)}"),
)

add(
    "NETWORKDAYS.INTL",
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)})",
    f"=NETWORKDAYS.INTL({D(2024,1,31)},{D(2024,1,1)})",
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,1)})",
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},2)",
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},7)",
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},11)",
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},17)",
    f'=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},"0000011")',
    f'=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},"0010001")',
    f'=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},"1111111")',
    ("=NETWORKDAYS.INTL(A1,A2,1,A3:A4)", f"A1=f:={D(2024,1,1)};A2=f2:={D(2024,1,31)};A3=n:45292;A4=n:45296"),
    ("=NETWORKDAYS.INTL(DATE(2024,1,1),DATE(2024,1,10),1,{45292,45293})", ""),
    f'=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},"000001")',
    f'=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},"00000x1")',
    f"=NETWORKDAYS.INTL({D(2024,1,1)},{D(2024,1,31)},0)",
    ("=NETWORKDAYS.INTL(DATE(2024,1,1),DATE(2024,1,10),1,A1)", "A1=e:#N/A"),
    ("=NETWORKDAYS.INTL(A1,A2,1)", f"A1=f:={D(2024,1,1)}+0.9;A2=f2:={D(2024,1,10)}+0.1"),
)

add(
    "NPER",
    "=NPER(0.05/12,-200000,2000000)",
    "=NPER(0.05/12,-200000,2000000,0,0)",
    "=NPER(0.05/12,-200000,2000000,0,1)",
    "=NPER(0,-200000,2000000)",
    "=NPER(0.05/12,-200000,2000000,-500000,0)",
    "=NPER(0.05/12,0,2000000)",
    "=NPER(0.05/12,-200000,0,-2000000)",
    "=NPER(-0.01,-100,1000)",
    '=NPER("0.05","-200000","2000000")',
    "=NPER(0.05/12,-200000,TRUE)",
    "=NPER(0.05/12.9,-200000.9,2000000.9)",
    "=NPER(0.05/12,-200000,2000000,0,2)",
    "=NPER(-1,-100,1000)",
    "=NPER(0.05/12,-200000,2000000,,)",
    ("=NPER(A1,A2,A3,A4,A5)", "A1=f:=0.05/12;A2=f2:=-200000;A3=e:#N/A;A4=n:0;A5=n:0"),
    ("=NPER(A1,A2,A3)", "A1=f:=0.05/12;A2=f2:=-200000;A3=n:2000000"),
    "=NPER(1,-1,1)",
)

add(
    "NPV",
    "=NPV(0.1,100,200,300)",
    ("=NPV(0.1,A1:A3)", "A1=n:100;A2=n:200;A3=n:300"),
    ("=NPV(0.1,A1:A4)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500"),
    "=NPV(0,100,200,300)",
    "=NPV(-0.1,100,200,300)",
    ("=NPV(0.1,A1:A4)", "A1=n:100;A2=blank;A3=n:300;A4=n:400"),
    ("=NPV(0.1,A1:A4)", "A1=n:100;A2=t:abc;A3=n:300;A4=n:400"),
    ("=NPV(0.1,A1:A4)", "A1=n:100;A2=b:1;A3=n:300;A4=n:400"),
    "=NPV(0.1,{100,200,300})",
    "=NPV(0.1,0,0,0)",
    ("=NPV(0.1,A1:A3)", "A1=n:100;A2=e:#N/A;A3=n:300"),
    ("=NPV(A1,A2:A4)", "A1=f:=0.1;A2=f2:=100;A3=f:=200;A4=f:=300"),
    '=NPV("0.1",100,200)',
    "=NPV(TRUE,100,200)",
    "=NPV(0.1,100.9,200.1)",
    ("=NPV(A1,A2:A4)", "A1=n:0.1;A2=n:100;A3=n:200;A4=blank"),
    '=NPV(0.1,"100",200)',
)


def odd_first_probes(name: str) -> bool:
    """Return True for ODDFPRICE, False for ODDFYIELD."""
    is_price = name == "ODDFPRICE"
    s, m, issue, first = D(2020,3,15), D(2023,10,15), D(2020,1,15), D(2020,10,15)
    valuation = "0.06" if is_price else "99.5"
    redemption = "100"
    def call(s=s, m=m, issue=issue, first=first, rate="0.05", val=valuation,
             red=redemption, freq="2", basis=None) -> str:
        args = [s, m, issue, first, rate, val, red, freq]
        if basis is not None:
            args.append(str(basis))
        return f"={name}({','.join(args)})"
    add(
        name,
        call(basis=1),
        call(),
        call(basis=0),
        call(basis=2),
        call(basis=3),
        call(basis=4),
        call(s=D(2020,6,15), m=D(2024,10,15), first=D(2021,10,15), freq="1", basis=1),
        call(s=D(2020,3,15), m=D(2024,1,15), first=D(2021,1,15), freq="4", basis=1),
        call(rate="0", basis=1),
        call(val="0" if is_price else "100", basis=1),
        call(rate="-0.05", basis=1),
        call(val="-0.06" if is_price else "0", basis=1),
        call(s=s+"+0.75", m=m+"+0.25", first=first+"+0.5", freq="2.9", basis="1.9"),
        call(rate='"0.05"', basis=1),
        call(val='"0.06"' if is_price else '"99.5"', basis=1),
        call(freq="3", basis=1),
        call(basis=5),
        (f"={name}(A1,A2,A3,A4,A5,A6,A7,A8,A9)" if not is_price else f"={name}(A1,A2,A3,A4,A5,A6,A7,A8)",
         f"A1=f:={s};A2=f2:={m};A3=e:#N/A;A4=n:1;A5=n:0.05;A6=n:{valuation};A7=n:100;A8=n:2;A9=n:1"),
    )
    return is_price


odd_first_probes("ODDFPRICE")
odd_first_probes("ODDFYIELD")


def odd_last_probes(name: str) -> None:
    is_price = name == "ODDLPRICE"
    s, m, last = D(2008,2,7), D(2008,6,15), D(2007,10,15)
    val = "0.0405" if is_price else "998.75"
    def call(s=s, m=m, last=last, rate="0.0375", val=val, red="100", freq="2", basis=None) -> str:
        args = [s, m, last, rate, val, red, freq]
        if basis is not None:
            args.append(str(basis))
        return f"={name}({','.join(args)})"
    add(
        name,
        call(basis=1),
        call(),
        call(basis=0),
        call(basis=2),
        call(basis=3),
        call(basis=4),
        call(s=D(2008,7,7), m=D(2009,6,15), last=D(2008,6,15), freq="1", basis=1),
        call(s=D(2008,2,7), m=D(2008,7,15), last=D(2008,1,15), freq="4", basis=1),
        call(rate="0", basis=1),
        call(val="0" if is_price else "100", basis=1),
        call(rate="-0.0375", basis=1),
        call(val="-0.0405" if is_price else "0", basis=1),
        call(s=s+"+0.75", m=m+"+0.25", last=last+"+0.5", freq="2.9", basis="1.9"),
        call(rate='"0.0375"', basis=1),
        call(val='"0.0405"' if is_price else '"998.75"', basis=1),
        call(freq="3", basis=1),
        call(basis=5),
        (f"={name}(A1,A2,A3,A4,A5,A6,A7,A8)" if not is_price else f"={name}(A1,A2,A3,A4,A5,A6,A7)",
         f"A1=f:={s};A2=f2:={m};A3=e:#N/A;A4=n:0.0375;A5=n:{val};A6=n:100;A7=n:2;A8=n:1"),
    )


odd_last_probes("ODDLPRICE")
odd_last_probes("ODDLYIELD")

add(
    "PDURATION",
    "=PDURATION(0.05,1000,2000)",
    "=PDURATION(0,1000,2000)",
    "=PDURATION(-0.05,1000,500)",
    "=PDURATION(0.05,1000,1000)",
    "=PDURATION(0.05,0,2000)",
    "=PDURATION(0.05,1000,0)",
    "=PDURATION(-1,1000,2000)",
    '=PDURATION("0.05","1000","2000")',
    "=PDURATION(TRUE,1000,2000)",
    "=PDURATION(0.05,1000.9,2000.1)",
    "=PDURATION(1,1,2)",
    "=PDURATION(0.000001,1000,2000)",
    "=PDURATION(0.05,-1000,-2000)",
    "=PDURATION(0.05,1000,-2000)",
    ("=PDURATION(A1,A2,A3)", "A1=f:=0.05;A2=f2:=1000;A3=e:#N/A"),
    ("=PDURATION(A1,A2,A3)", "A1=f:=0.05;A2=f2:=1000;A3=n:2000"),
    "=PDURATION(0.05,,2000)",
)

add(
    "PMT",
    "=PMT(0.05/12,360,200000)",
    "=PMT(0.05/12,360,200000,0,0)",
    "=PMT(0.05/12,360,200000,0,1)",
    "=PMT(0,10,1000)",
    "=PMT(0.05,10,-1000)",
    "=PMT(-0.05,10,1000)",
    "=PMT(0.05,0,1000)",
    "=PMT(0.05,10,0,1000)",
    "=PMT(0.05,10,1000,-500)",
    "=PMT(0.05,10.9,1000)",
    '=PMT("0.05","10","1000","0","0")',
    "=PMT(TRUE,10,1000)",
    "=PMT(0.05,10,1000,0,2)",
    "=PMT(0.05,10,,0,0)",
    ("=PMT(A1,A2,A3,A4,A5)", "A1=f:=0.05/12;A2=f2:=360;A3=e:#N/A;A4=n:0;A5=n:0"),
    ("=PMT(A1,A2,A3)", "A1=f:=0.05/12;A2=f2:=360;A3=n:200000"),
    "=PMT(1,1000,1)",
)

add(
    "PPMT",
    "=PPMT(0.05/12,360,200000,1)",
    "=PPMT(0.05/12,360,200000,12)",
    "=PPMT(0.05/12,360,200000,360)",
    "=PPMT(0.05/12,360,200000,1,0,1)",
    "=PPMT(0,360,200000,1)",
    "=PPMT(-0.05/12,360,200000,1)",
    "=PPMT(0.05/12,360,200000,0)",
    "=PPMT(0.05/12,360,200000,361)",
    "=PPMT(0.05/12,360,200000,1,-10000,0)",
    "=PPMT(0.05/12,360.9,200000,12.9)",
    '=PPMT("0.05",360,200000,"12")',
    "=PPMT(0.05/12,360,TRUE,1)",
    "=PPMT(0.05/12,360,200000,1,0,2)",
    "=PPMT(0.05/12,360,,1)",
    ("=PPMT(A1,A2,A3,A4,A5,A6)", "A1=f:=0.05/12;A2=f2:=360;A3=e:#N/A;A4=n:1;A5=n:0;A6=n:0"),
    ("=PPMT(A1,A2,A3,A4)", "A1=f:=0.05/12;A2=f2:=360;A3=n:200000;A4=n:1"),
    "=PPMT(0.05/12,1,100,1)",
)


def regular_bond_probes(name: str) -> None:
    is_yield = name == "YIELD"
    s, m = D(2018,7,1), D(2028,1,1)
    val = "95" if is_yield else "0.06"
    def call(s=s, m=m, rate="0.05", val=val, red="100", freq="2", basis=None) -> str:
        args = [s, m, rate, val, red, freq]
        if basis is not None:
            args.append(str(basis))
        return f"={name}({','.join(args)})"
    add(
        name,
        call(basis=1),
        call(),
        call(basis=0),
        call(basis=2),
        call(basis=3),
        call(basis=4),
        call(freq="1", basis=1),
        call(freq="4", basis=1),
        call(s=D(2018,1,1)+"+0.75", basis=1),
        call(rate="0", basis=1),
        call(val="100" if is_yield else "0", basis=1),
        call(rate="-0.05", basis=1),
        call(val="0" if is_yield else "-0.06", basis=1),
        call(freq="3", basis=1),
        call(basis=5),
        call(s=m, basis=1),
        (f"={name}(A1,A2,A3,A4,A5,A6,A7)" if not is_yield else f"={name}(A1,A2,A3,A4,A5,A6)",
         f"A1=f:={s};A2=f2:={m};A3=e:#N/A;A4=n:{val};A5=n:100;A6=n:2;A7=n:1"),
    )


regular_bond_probes("PRICE")
regular_bond_probes("YIELD")

add(
    "PRICEMAT",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,0)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,2)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,3)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,4)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2011,1,25)},0.05,0.06,1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0,0.06,1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0,1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},-0.05,0.06,1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,-0.06,1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,-1)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,5)",
    f"=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2011,2,1)},0.05,0.06,1)",
    f"=PRICEMAT({D(2011,11,15)},{D(2011,11,15)},{D(2010,11,15)},0.05,0.06,1)",
    f'=PRICEMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},"0.05","0.06",1)',
    f"=PRICEMAT({D(2011,1,25)}+0.9,{D(2011,11,15)}+0.1,{D(2010,11,15)}+0.5,0.05,0.06,1.9)",
    ("=PRICEMAT(A1,A2,A3,A4,A5,A6)", f"A1=f:={D(2011,1,25)};A2=f2:={D(2011,11,15)};A3=e:#N/A;A4=n:0.05;A5=n:0.06;A6=n:1"),
)

add(
    "PV",
    "=PV(0.05/12,360,-200000)",
    "=PV(0.05/12,360,-200000,0,0)",
    "=PV(0.05/12,360,-200000,0,1)",
    "=PV(0,10,-1000)",
    "=PV(0.05,10,1000)",
    "=PV(-0.05,10,-1000)",
    "=PV(0.05,0,-1000)",
    "=PV(0.05,10,0,-1000)",
    "=PV(0.05,10,-1000,-500)",
    "=PV(0.05,10.9,-1000)",
    '=PV("0.05","10","-1000","0","0")',
    "=PV(TRUE,10,-1000)",
    "=PV(0.05,10,-1000,0,2)",
    "=PV(0.05,10,,-1000,0)",
    ("=PV(A1,A2,A3,A4,A5)", "A1=f:=0.05/12;A2=f2:=360;A3=e:#N/A;A4=n:0;A5=n:0"),
    ("=PV(A1,A2,A3)", "A1=f:=0.05/12;A2=f2:=360;A3=n:-200000"),
    "=PV(1,1000,-1)",
)

add(
    "RATE",
    "=RATE(360,-200000,2000000)",
    "=RATE(360,-200000,2000000,0,0,0.1)",
    "=RATE(360,-200000,2000000,0,1,0.1)",
    "=RATE(10,-100,1000,0,0,0)",
    "=RATE(10,-100,1000,0,0,0.5)",
    "=RATE(10,-100,1000,0,0,-0.5)",
    "=RATE(10,0,0,1000)",
    "=RATE(10,-10,0,1000)",
    "=RATE(10,-100,1000,-500)",
    "=RATE(-0.01,-100,1000)",
    '=RATE("10","-100","1000","0","0","0.1")',
    "=RATE(10,-100,TRUE)",
    "=RATE(10.9,-100.9,1000.9)",
    "=RATE(10,-100,1000,0,2)",
    "=RATE(1,0,100,0)",
    ("=RATE(A1,A2,A3,A4,A5,A6)", "A1=f:=10;A2=f2:=-100;A3=e:#N/A;A4=n:0;A5=n:0;A6=n:0.1"),
    ("=RATE(A1,A2,A3)", "A1=f:=10;A2=f2:=-100;A3=n:1000"),
)

add(
    "RRI",
    "=RRI(10,1000,2000)",
    "=RRI(1,1000,2000)",
    "=RRI(0,1000,2000)",
    "=RRI(10,1000,1000)",
    "=RRI(10,1000,500)",
    "=RRI(10.9,1000.9,2000.1)",
    '=RRI("10","1000","2000")',
    "=RRI(TRUE,1000,2000)",
    "=RRI(10,0,2000)",
    "=RRI(10,1000,0)",
    "=RRI(-1,1000,2000)",
    "=RRI(10,-1000,-2000)",
    "=RRI(1000000,1,2)",
    ("=RRI(A1,A2,A3)", "A1=f:=10;A2=f2:=1000;A3=e:#N/A"),
    ("=RRI(A1,A2,A3)", "A1=f:=10;A2=f2:=1000;A3=n:2000"),
    "=RRI(10,,2000)",
    "=RRI(10,1000,-2000)",
)

add(
    "SLN",
    "=SLN(24000,3000,10)",
    "=SLN(24000,0,10)",
    "=SLN(3000,3000,10)",
    "=SLN(0,0,10)",
    "=SLN(24000,3000,1)",
    "=SLN(24000,3000,10.9)",
    '=SLN("24000","3000","10")',
    "=SLN(TRUE,3000,10)",
    "=SLN(24000,TRUE,10)",
    "=SLN(24000,3000,0)",
    "=SLN(24000,3000,-1)",
    "=SLN(-24000,3000,10)",
    "=SLN(24000,-3000,10)",
    "=SLN(1000000000,1,3)",
    ("=SLN(A1,A2,A3)", "A1=f:=24000;A2=f2:=3000;A3=e:#N/A"),
    ("=SLN(A1,A2,A3)", "A1=f:=24000;A2=f2:=3000;A3=n:10"),
    "=SLN(24000,,10)",
)

add(
    "SYD",
    "=SYD(24000,3000,10,1)",
    "=SYD(24000,3000,10,2)",
    "=SYD(24000,3000,10,10)",
    "=SYD(24000,3000,1,1)",
    "=SYD(24000,0,10,5)",
    "=SYD(3000,3000,10,1)",
    "=SYD(24000,3000,10.9,5.9)",
    '=SYD("24000","3000","10","1")',
    "=SYD(TRUE,3000,10,1)",
    "=SYD(24000,3000,0,1)",
    "=SYD(24000,3000,10,0)",
    "=SYD(24000,3000,10,11)",
    "=SYD(-24000,3000,10,1)",
    ("=SYD(A1,A2,A3,A4)", "A1=f:=24000;A2=f2:=3000;A3=e:#N/A;A4=n:1"),
    ("=SYD(A1,A2,A3,A4)", "A1=f:=24000;A2=f2:=3000;A3=n:10;A4=n:1"),
    "=SYD(1000000000,1,3,2)",
    "=SYD(24000,,10,1)",
)


def tbill_probes(name: str) -> None:
    is_yield = name == "TBILLYIELD"
    s, m = D(2008,3,31), D(2008,6,1)
    val = "98.45" if is_yield else "0.0914"
    def call(s=s, m=m, val=val) -> str:
        return f"={name}({s},{m},{val})"
    add(
        name,
        call(),
        call(D(2024,1,2),D(2024,1,3),"99.9" if is_yield else "0.05"),
        call(D(2024,1,1),D(2024,1,31),"99" if is_yield else "0.05"),
        call(D(2024,1,1),D(2024,3,31),"98" if is_yield else "0.06"),
        call(D(2024,1,1),D(2024,12,31),"97" if is_yield else "0.07"),
        call(D(2023,1,1),D(2024,1,1),"96" if is_yield else "0.08"),
        call(D(2023,1,1),D(2024,1,2),"95" if is_yield else "0.09"),
        call(m,s),
        call(s,s),
        call(val="0"),
        call(val="-0.1" if is_yield else "-0.05"),
        call(val="1"),
        call(val="100" if is_yield else "0.1"),
        call(val="101" if is_yield else "0.2"),
        call(val=f'"{val}"'),
        f'={name}("{s}",{m},{val})',
        call(s=s+"+0.75",m=m+"+0.25"),
        (f"={name}(A1,A2,A3)", f"A1=f:={s};A2=f2:={m};A3=e:#N/A"),
    )


tbill_probes("TBILLEQ")
tbill_probes("TBILLPRICE")
tbill_probes("TBILLYIELD")

add(
    "TIME",
    "=TIME(0,0,0)",
    "=TIME(12,0,0)",
    "=TIME(23,59,59)",
    "=TIME(24,0,0)",
    "=TIME(0,60,0)",
    "=TIME(0,0,60)",
    "=TIME(-1,0,0)",
    "=TIME(0,-1,0)",
    "=TIME(0,0,-1)",
    "=TIME(12,30,30.9)",
    '=TIME("12","30","30")',
    "=TIME(TRUE,FALSE,TRUE)",
    "=TIME(,,)",
    "=TIME(1000000000,0,0)",
    ("=TIME(A1,A2,A3)", "A1=f:=12;A2=f2:=30;A3=e:#N/A"),
    ("=TIME(A1,A2,A3)", "A1=f:=12;A2=f2:=30;A3=n:30"),
    "=TIME(23,59,59.999999)",
)

add(
    "TIMEVALUE",
    '=TIMEVALUE("12:00:00")',
    '=TIMEVALUE("12:00 PM")',
    '=TIMEVALUE("12:00 AM")',
    '=TIMEVALUE("0:00")',
    '=TIMEVALUE("23:59:59")',
    '=TIMEVALUE("13:45:30.9")',
    '=TIMEVALUE("  13:45:30  ")',
    "=TIMEVALUE(0.5)",
    '=TIMEVALUE("0.5")',
    '=TIMEVALUE("24:00:00")',
    '=TIMEVALUE("not a time")',
    '=TIMEVALUE("2024-02-29 13:45:30")',
    "=TIMEVALUE(TRUE)",
    ("=TIMEVALUE(A1)", "A1=blank"),
    ("=TIMEVALUE(A1)", "A1=e:#N/A"),
    ("=TIMEVALUE(A1)", "A1=f:=TIME(13,45,30)"),
    ("=TIMEVALUE(A1)", 'A1=f2:=TEXT(TIME(13,45,30),"hh:mm:ss")'),
)

add(
    "VDB",
    "=VDB(24000,3000,10,1,2)",
    "=VDB(24000,3000,10,1,10)",
    "=VDB(24000,3000,10,1.5,2.5)",
    "=VDB(24000,3000,10,1,5,1.5)",
    "=VDB(24000,3000,10,1,5,2,FALSE)",
    "=VDB(24000,3000,10,1,5,2,TRUE)",
    "=VDB(24000,3000,10.9,1,5.9)",
    "=VDB(24000,0,10,1,5)",
    "=VDB(3000,3000,10,1,5)",
    "=VDB(0,0,10,1,5)",
    "=VDB(24000,3000,0,1,5)",
    "=VDB(24000,3000,10,0,5)",
    "=VDB(24000,3000,10,5,1)",
    '=VDB("24000","3000","10","1","5","2",FALSE)',
    "=VDB(24000,3000,10,1,5,0)",
    ("=VDB(A1,A2,A3,A4,A5,A6,A7)", "A1=f:=24000;A2=f2:=3000;A3=e:#N/A;A4=n:1;A5=n:5;A6=n:2;A7=b:0"),
    ("=VDB(A1,A2,A3,A4,A5)", "A1=f:=24000;A2=f2:=3000;A3=n:10;A4=n:1;A5=n:5"),
)

add(
    "WEEKDAY",
    f"=WEEKDAY({D(2024,1,7)})",
    f"=WEEKDAY({D(2024,1,7)},1)",
    f"=WEEKDAY({D(2024,1,7)},2)",
    f"=WEEKDAY({D(2024,1,7)},3)",
    f"=WEEKDAY({D(2024,1,7)},11)",
    f"=WEEKDAY({D(2024,1,7)},12)",
    f"=WEEKDAY({D(2024,1,7)},13)",
    f"=WEEKDAY({D(2024,1,7)},14)",
    f"=WEEKDAY({D(2024,1,7)},15)",
    f"=WEEKDAY({D(2024,1,7)},16)",
    f"=WEEKDAY({D(2024,1,7)},17)",
    f"=WEEKDAY({D(2024,2,29)},2)",
    f"=WEEKDAY({D(1900,1,1)},2)",
    f"=WEEKDAY({D(2024,1,7)}+0.9,2.9)",
    "=WEEKDAY(45292,2)",
    '=WEEKDAY("45292",2)',
    '=WEEKDAY("2024-01-07",2)',
    "=WEEKDAY(TRUE,2)",
    ("=WEEKDAY(A1,A2)", "A1=e:#N/A;A2=n:2"),
    f"=WEEKDAY({D(2024,1,7)},0)",
)

add(
    "WEEKNUM",
    f"=WEEKNUM({D(2024,1,1)})",
    f"=WEEKNUM({D(2024,1,1)},1)",
    f"=WEEKNUM({D(2024,1,1)},2)",
    f"=WEEKNUM({D(2023,1,1)},11)",
    f"=WEEKNUM({D(2023,1,1)},12)",
    f"=WEEKNUM({D(2023,1,1)},13)",
    f"=WEEKNUM({D(2023,1,1)},14)",
    f"=WEEKNUM({D(2023,1,1)},15)",
    f"=WEEKNUM({D(2023,1,1)},16)",
    f"=WEEKNUM({D(2023,1,1)},17)",
    f"=WEEKNUM({D(2023,1,1)},21)",
    f"=WEEKNUM({D(2024,12,30)},21)",
    f"=WEEKNUM({D(2024,2,29)},2)",
    f"=WEEKNUM({D(1900,1,1)},1)",
    f"=WEEKNUM({D(2024,1,1)}+0.9,1.9)",
    "=WEEKNUM(45292,2)",
    '=WEEKNUM("45292",2)',
    ("=WEEKNUM(A1,A2)", "A1=e:#N/A;A2=n:2"),
    f"=WEEKNUM({D(2024,1,1)},0)",
)

add(
    "WORKDAY",
    f"=WORKDAY({D(2024,1,1)},5)",
    f"=WORKDAY({D(2024,1,1)},-5)",
    f"=WORKDAY({D(2024,1,6)},1)",
    f"=WORKDAY({D(2024,1,1)},0)",
    f"=WORKDAY({D(2024,1,1)},5.9)",
    '=WORKDAY(DATE(2024,1,1),"5")',
    ("=WORKDAY(A1,A2,A3:A4)", f"A1=f:={D(2024,1,1)};A2=f2:=5;A3=n:45292;A4=n:45293"),
    ("=WORKDAY(DATE(2024,1,1),5,{45292,45293})", ""),
    ("=WORKDAY(DATE(2024,1,1),5,A1:A2)", "A1=n:45292;A2=n:45292"),
    ("=WORKDAY(DATE(2024,1,1),5,A1)", "A1=n:1"),
    ("=WORKDAY(DATE(2024,1,1),5,A1:A2)", "A1=n:45292;A2=blank"),
    ("=WORKDAY(DATE(2024,1,1),5,A1)", "A1=e:#N/A"),
    '=WORKDAY("2024-01-01",5)',
    f"=WORKDAY({D(1900,1,1)},1)",
    f"=WORKDAY({D(9999,12,31)},1)",
    ("=WORKDAY(A1,A2)", f"A1=f:={D(2024,1,1)}+0.9;A2=f2:=5.9"),
    ("=WORKDAY(A1,A2)", "A1=e:#N/A;A2=n:5"),
)

add(
    "WORKDAY.INTL",
    f"=WORKDAY.INTL({D(2024,1,1)},5)",
    f"=WORKDAY.INTL({D(2024,1,1)},-5)",
    f"=WORKDAY.INTL({D(2024,1,6)},1)",
    f"=WORKDAY.INTL({D(2024,1,1)},0)",
    f"=WORKDAY.INTL({D(2024,1,1)},5.9)",
    f"=WORKDAY.INTL({D(2024,1,1)},5,2)",
    f"=WORKDAY.INTL({D(2024,1,1)},5,7)",
    f"=WORKDAY.INTL({D(2024,1,1)},5,11)",
    f"=WORKDAY.INTL({D(2024,1,1)},5,17)",
    f'=WORKDAY.INTL({D(2024,1,1)},5,"0000011")',
    f'=WORKDAY.INTL({D(2024,1,1)},5,"0010001")',
    ("=WORKDAY.INTL(A1,A2,1,A3:A4)", f"A1=f:={D(2024,1,1)};A2=f2:=5;A3=n:45292;A4=n:45293"),
    ("=WORKDAY.INTL(DATE(2024,1,1),5,1,{45292,45293})", ""),
    f'=WORKDAY.INTL({D(2024,1,1)},5,"000001")',
    f'=WORKDAY.INTL({D(2024,1,1)},5,"00000x1")',
    f"=WORKDAY.INTL({D(2024,1,1)},5,0)",
    ("=WORKDAY.INTL(A1,A2,1)", f"A1=f:={D(2024,1,1)}+0.9;A2=f2:=5.9"),
)

CF_SETUP = "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600"
DATE_SETUP = f"B1=f:={D(2020,1,1)};B2=f2:={D(2021,1,1)};B3=f:={D(2021,7,1)};B4=f2:={D(2022,1,1)};B5=f:={D(2022,7,1)}"
XCF_SETUP = CF_SETUP + ";" + DATE_SETUP

add(
    "XIRR",
    ("=XIRR(A1:A5,B1:B5)", XCF_SETUP),
    ("=XIRR(A1:A5,B1:B5,0)", XCF_SETUP),
    ("=XIRR(A1:A5,B1:B5,0.5)", XCF_SETUP),
    ("=XIRR(A1:A5,B1:B5,-0.5)", XCF_SETUP),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=f:=DATE(2020,1,1);B2=f2:=DATE(2021,1,1);B3=f:=DATE(2022,1,1)"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:43831;B2=n:44562;B3=n:44197"),
    ("=XIRR(A1:A3,B1:B4)", XCF_SETUP),
    ("=XIRR(A1:A5,B1:B5)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600;B1=n:43831;B2=n:43830;B3=n:44197;B4=n:44562;B5=n:44927"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=t:2020-01-01;B2=t:2021-01-01;B3=t:2022-01-01"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=t:abc;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:100;A2=n:50;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:-50;A3=n:-60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=e:#N/A;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:0;B2=n:44197;B3=n:44562"),
    ("=XIRR(A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:43831;B2=n:43831;B3=n:43831"),
    ("=XIRR(A1:A3,B1:B3)", "A1=f:=-100;A2=f2:=50;A3=f:=60;B1=f:=DATE(2020,1,1);B2=f2:=DATE(2021,1,1);B3=f:=DATE(2022,1,1)"),
)

add(
    "XNPV",
    ("=XNPV(0.1,A1:A5,B1:B5)", XCF_SETUP),
    ("=XNPV(0,A1:A5,B1:B5)", XCF_SETUP),
    ("=XNPV(-0.1,A1:A5,B1:B5)", XCF_SETUP),
    ("=XNPV(A1,A2:A4,B2:B4)", "A1=f:=0.1;A2=f2:=-100;A3=f:=50;A4=f:=60;B2=f2:=DATE(2020,1,1);B3=f:=DATE(2021,1,1);B4=f:=DATE(2022,1,1)"),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:43831;B2=n:44562;B3=n:44197"),
    ("=XNPV(0.1,A1:A3,B1:B4)", XCF_SETUP),
    ("=XNPV(0.1,A1:A5,B1:B5)", "A1=n:-1000;A2=n:300;A3=n:400;A4=n:500;A5=n:600;B1=n:43831;B2=n:43830;B3=n:44197;B4=n:44562;B5=n:44927"),
    ("=XNPV(0.1,A1:A4,B1:B4)", "A1=n:-100;A2=t:abc;A3=n:50;A4=n:60;B1=n:43831;B2=n:44197;B3=n:44228;B4=n:44562"),
    ("=XNPV(0.1,A1:A4,B1:B4)", "A1=n:-100;A2=blank;A3=n:50;A4=n:60;B1=n:43831;B2=n:44197;B3=n:44228;B4=n:44562"),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:-100;A2=e:#N/A;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:0;B2=n:44197;B3=n:44562"),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:-100;A2=n:50;A3=n:60;B1=n:43831.9;B2=n:44197.1;B3=n:44562.9"),
    ('=XNPV("0.1",A1:A3,B1:B3)', XCF_SETUP),
    ("=XNPV(TRUE,A1:A3,B1:B3)", XCF_SETUP),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:0;A2=n:0;A3=n:0;B1=n:43831;B2=n:44197;B3=n:44562"),
    ("=XNPV(0.1,A1:A3,B1:B3)", "A1=n:100;A2=n:50;A3=n:60;B1=n:43831;B2=n:44197;B3=n:44562"),
)

add(
    "YEARFRAC",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)})",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},0)",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},1)",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},2)",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},3)",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},4)",
    f"=YEARFRAC({D(2024,2,29)},{D(2024,2,29)},1)",
    f"=YEARFRAC({D(2024,3,1)},{D(2024,2,29)},1)",
    f"=YEARFRAC({D(2020,1,1)},{D(2024,1,1)},1)",
    f"=YEARFRAC({D(2024,2,29)},{D(2024,3,31)},0)",
    f"=YEARFRAC({D(2024,2,29)},{D(2024,3,31)},4)",
    f"=YEARFRAC({D(2024,1,31)},{D(2024,3,31)},0)",
    f"=YEARFRAC({D(2012,1,1)}+0.9,{D(2012,7,30)}+0.1,1.9)",
    f'=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},"1")',
    '=YEARFRAC("2012-01-01",DATE(2012,7,30),1)',
    "=YEARFRAC(TRUE,FALSE,1)",
    ("=YEARFRAC(A1,A2,A3)", f"A1=f:={D(2012,1,1)};A2=f2:={D(2012,7,30)};A3=e:#N/A"),
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},-1)",
    f"=YEARFRAC({D(2012,1,1)},{D(2012,7,30)},5)",
    f"=YEARFRAC({D(1900,1,1)},{D(9999,12,31)},3)",
)

add(
    "YIELDMAT",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,0)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,2)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,3)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,4)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2011,1,25)},0.05,99.5,1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0,99.5,1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,100,1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},-0.05,99.5,1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,0,1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,-1)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,5)",
    f"=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2011,2,1)},0.05,99.5,1)",
    f"=YIELDMAT({D(2011,11,15)},{D(2011,11,15)},{D(2010,11,15)},0.05,99.5,1)",
    f'=YIELDMAT({D(2011,1,25)},{D(2011,11,15)},{D(2010,11,15)},"0.05","99.5",1)',
    f"=YIELDMAT({D(2011,1,25)}+0.9,{D(2011,11,15)}+0.1,{D(2010,11,15)}+0.5,0.05,99.5,1.9)",
    ("=YIELDMAT(A1,A2,A3,A4,A5,A6)", f"A1=f:={D(2011,1,25)};A2=f2:={D(2011,11,15)};A3=e:#N/A;A4=n:0.05;A5=n:99.5;A6=n:1"),
)


# Official argument counts (minimum, maximum); NPV alone is variadic.
SIGNATURES: dict[str, tuple[int, int]] = {
    "ACCRINT": (6, 8), "ACCRINTM": (4, 5),
    "AMORDEGRC": (6, 7), "AMORLINC": (6, 7),
    "COUPDAYBS": (3, 4), "COUPDAYS": (3, 4), "COUPDAYSNC": (3, 4),
    "COUPNCD": (3, 4), "COUPNUM": (3, 4), "COUPPCD": (3, 4),
    "CUMIPMT": (6, 6), "CUMPRINC": (6, 6),
    "DATEDIF": (3, 3), "DATEVALUE": (1, 1), "DAYS": (2, 2), "DAYS360": (2, 3),
    "DB": (4, 5), "DDB": (4, 5),
    "DISC": (4, 5), "DOLLARDE": (2, 2), "DOLLARFR": (2, 2),
    "DURATION": (5, 6), "EDATE": (2, 2), "EFFECT": (2, 2),
    "FV": (3, 5), "FVSCHEDULE": (2, 2), "HOUR": (1, 1),
    "INTRATE": (4, 5), "IPMT": (4, 6), "IRR": (1, 2),
    "ISOWEEKNUM": (1, 1), "ISPMT": (4, 4), "MDURATION": (5, 6),
    "MINUTE": (1, 1), "MIRR": (3, 3),
    "NETWORKDAYS": (2, 3), "NETWORKDAYS.INTL": (2, 4),
    "NOMINAL": (2, 2), "NPER": (3, 5), "NPV": (2, 254),
    "ODDFPRICE": (8, 9), "ODDFYIELD": (8, 9),
    "ODDLPRICE": (7, 8), "ODDLYIELD": (7, 8),
    "PDURATION": (3, 3), "PMT": (3, 5), "PPMT": (4, 6),
    "PRICE": (6, 7), "PRICEDISC": (4, 5), "PRICEMAT": (5, 6),
    "PV": (3, 5), "RATE": (3, 6), "RECEIVED": (4, 5), "RRI": (3, 3),
    "SECOND": (1, 1), "SLN": (3, 3), "SYD": (4, 4),
    "TBILLEQ": (3, 3), "TBILLPRICE": (3, 3), "TBILLYIELD": (3, 3),
    "TIME": (3, 3), "TIMEVALUE": (1, 1), "VDB": (5, 7),
    "WEEKDAY": (1, 2), "WEEKNUM": (1, 2), "WORKDAY": (2, 3),
    "WORKDAY.INTL": (2, 4), "XIRR": (2, 3), "XNPV": (3, 3),
    "YEARFRAC": (2, 3), "YIELD": (6, 7), "YIELDDISC": (4, 5),
    "YIELDMAT": (5, 6),
}

BANNED = {"NOW", "TODAY", "RAND", "RANDBETWEEN", "WEBSERVICE", "RTD", "HYPERLINK"}
CELL_RE = re.compile(r"(?<![A-Z0-9_])\$?([A-Z]{1,3})\$?([1-9][0-9]*)(?![A-Z0-9_])", re.I)
SETUP_RE = re.compile(r"^([A-H](?:[1-9]|1[0-9]|20))=(n:[^;]+|t:[^;]*|b:[01]|e:#(?:N/A|VALUE!|NUM!|DIV/0!|REF!|NAME\?|NULL!)|f:==?[^;]+|f2:==?[^;]+|blank)$")


def split_args(text: str) -> list[str]:
    """Split an argument list at top-level commas, respecting strings/arrays."""
    out, buf, depth, quoted, i = [], [], 0, False, 0
    while i < len(text):
        ch = text[i]
        if ch == '"':
            if quoted and i + 1 < len(text) and text[i + 1] == '"':
                buf.extend(['"', '"'])
                i += 2
                continue
            quoted = not quoted
        elif not quoted:
            if ch in "({":
                depth += 1
            elif ch in ")}":
                depth -= 1
                assert depth >= 0, text
            elif ch == "," and depth == 0:
                out.append("".join(buf).strip())
                buf = []
                i += 1
                continue
        buf.append(ch)
        i += 1
    assert not quoted and depth == 0, text
    out.append("".join(buf).strip())
    return out


def formula_parts(formula: str, name: str) -> list[str]:
    prefix = "=" + name + "("
    assert formula.startswith(prefix), (name, formula)
    assert formula.endswith(")"), (name, formula)
    return split_args(formula[len(prefix):-1])


def validate_setup(setup: str) -> set[str]:
    cells: set[str] = set()
    if not setup:
        return cells
    for item in setup.split(";"):
        assert SETUP_RE.fullmatch(item), item
        cell, spec = item.split("=", 1)
        assert cell not in cells, ("duplicate setup cell", cell)
        cells.add(cell)
        if spec.startswith(("f:", "f2:")):
            value = spec.split(":", 1)[1]
            assert value.startswith("="), item
            assert not re.search(r"(?<![A-Z0-9_])(NOW|TODAY|RAND|RANDBETWEEN)\s*\(", value, re.I), item
    return cells


def validate() -> tuple[list[str], Counter, Counter]:
    with CATALOG.open(encoding="utf-8-sig", newline="") as f:
        selected = [r["name"] for r in csv.DictReader(f, delimiter="\t")
                    if r["official_status"] == "registered"
                    and r["implemented"] == "no" and r["wave"] == "W4"]
    assert len(selected) == 73, len(selected)
    assert len(set(selected)) == 73
    assert set(PROBES) == set(selected), (set(selected) - set(PROBES), set(PROBES) - set(selected))
    assert set(SIGNATURES) == set(selected), (set(selected) - set(SIGNATURES), set(SIGNATURES) - set(selected))

    ids: set[str] = set()
    counts: Counter = Counter()
    spec_kinds: Counter = Counter()
    for name in selected:
        rows = PROBES[name]
        assert len(rows) >= 15, (name, len(rows))
        counts[len(rows)] += 1
        seen_cases: set[tuple[str, str]] = set()
        for idx, (formula, setup) in enumerate(rows, 1):
            pid = f"w4-{name.lower()}-{idx:03d}"
            assert pid not in ids, pid
            ids.add(pid)
            assert formula.startswith("=") and formula == formula.strip(), (pid, formula)
            assert (formula, setup) not in seen_cases, (pid, "duplicate case")
            seen_cases.add((formula, setup))
            assert "\t" not in formula and "\n" not in formula and "\r" not in formula
            assert "\t" not in setup and "\n" not in setup and "\r" not in setup
            args = formula_parts(formula, name)
            lo, hi = SIGNATURES[name]
            assert lo <= len(args) <= hi, (pid, len(args), (lo, hi))
            # Empty top-level arguments are intentional omitted-argument probes
            # (for example TIME(,,) and PMT(rate,nper,pv,,)).
            for called in re.findall(r"(?<![A-Z0-9_.])([A-Z][A-Z0-9_.]*)\s*\(", formula, re.I):
                assert called.upper() not in BANNED, (pid, called)
            assert "!" not in formula and "[" not in formula and "]" not in formula, pid
            cells = validate_setup(setup)
            for col, row in CELL_RE.findall(formula):
                addr = col.upper() + row
                assert 1 <= int(row) <= 20 and col.upper() in "ABCDEFGH", (pid, addr)
                assert addr in cells, (pid, "reference not set up", addr)
                assert addr != "F1", (pid, "anchor collision")
            for spec in setup.split(";"):
                if spec:
                    spec_kinds[spec.split("=", 1)[1].split(":", 1)[0]] += 1
    return selected, counts, spec_kinds


def main() -> None:
    selected, counts, spec_kinds = validate()
    header = (
        "# W4 real-Excel probe specification; Excel 2024 / 2611 target.\n"
        "# Columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json\n"
        "# setup: A1:H20 only; n:/t:/b:/e:/f:/f2:/blank. Options are usually {}.\n"
    )
    with OUT.open("w", encoding="utf-8", newline="") as f:
        f.write(header)
        for name in selected:
            for idx, (formula, setup) in enumerate(PROBES[name], 1):
                fields = [f"w4-{name.lower()}-{idx:03d}", "F1", "normal", "1", "1",
                          formula, setup, "{}"]
                # v5 is a raw TSV, not CSV: embedded Excel string quotes must
                # remain literal because run_probes3.ps1 splits on tabs only.
                f.write("\t".join(fields) + "\n")
    # Re-read the actual artifact: every data row must have exactly 8 fields.
    with OUT.open(encoding="utf-8", newline="") as f:
        data = [line.rstrip("\n").split("\t") for line in f
                if line.strip() and not line.startswith("#")]
    assert len(data) == sum(len(PROBES[n]) for n in selected)
    assert all(len(row) == 8 for row in data)
    assert all(json.loads(row[7]) == {} for row in data)
    print(f"wrote {OUT}")
    print(f"functions={len(selected)} probes={len(data)} per_function={dict(counts)}")
    print(f"setup_specs={dict(spec_kinds)}")


if __name__ == "__main__":
    main()
