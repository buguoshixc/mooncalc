#!/usr/bin/env python3
"""Generate the W6 Excel probe specifications without invoking Excel.

The catalog selects registered, unimplemented W6 functions.  Each pure-compute
function gets 15 probes and each degradation candidate gets 3 focused probes.
Expected values are deliberately absent: a later desktop-Excel v5 run supplies
the authoritative answer key.  All setup cells stay inside A1:H20.
"""
from __future__ import annotations

import csv
import hashlib
import json
import re
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CATALOG = ROOT / "corpus/spec/catalog.tsv"
OUT = ROOT / "corpus/probes/w6.tsv"
DEGRADATION_OUT = ROOT / "corpus/probes/w6_degradation.tsv"

PAIR5 = "A1=n:1;B1=n:10;A2=n:2;B2=n:20;A3=n:3;B3=n:30;A4=n:4;B4=n:40;A5=n:5;B5=n:50"
SERIES5 = "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"
SERIES8 = "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;A6=n:6;A7=n:7;A8=n:8"
DB = (
    "A1=t:Region;B1=t:Product;C1=t:Sales;D1=t:Active;"
    "A2=t:East;B2=t:Apple;C2=n:10;D2=b:1;"
    "A3=t:East;B3=t:Pear;C3=n:20;D3=b:0;"
    "A4=t:West;B4=t:Apple;C4=n:30;D4=b:1;"
    "A5=t:West;B5=t:Pear;C5=n:40;D5=b:0;"
    "A6=t:North;B6=t:Apple;C6=n:50;D6=b:1;"
    "A7=t:South;B7=t:Fig;C7=t:Pending;D7=b:1"
)


def c(formula: str, setup: str = "") -> tuple[str, str]:
    return formula, setup


def crit(field: str, value: str) -> str:
    return f"E1=t:{field};E2=t:{value}"


def crit2(field1: str, value1: str, field2: str, value2: str) -> str:
    return f"E1=t:{field1};F1=t:{field2};E2=t:{value1};F2=t:{value2}"


PURE: dict[str, list[tuple[str, str]]] = {
    "BETADIST": [
        c("=BETADIST(0.25,2,5)"),
        c("=BETADIST(0.25,2,5,0,1)"),
        c("=BETADIST(0.5,1,1)"),
        c("=BETADIST(0.2,0.5,0.5)"),
        c("=BETADIST(0.75,3,2)"),
        c("=BETADIST(0.5,2,3,0,2)"),
        c("=BETADIST(3,2,3,0,4)"),
        c("=BETADIST(1.5,2,4,1,2)"),
        c("=BETADIST(2,2,4,1,2)"),
        c("=BETADIST(1,2,4,1,2)"),
        c("=BETADIST(A1,A2,A3,A4,A5)", "A1=n:0.4;A2=n:2;A3=n:5;A4=n:0;A5=n:1"),
        c('=BETADIST("0.3","2","3")'),
        c("=BETADIST(TRUE,2,3)"),
        c("=BETADIST(-0.01,2,3)"),
        c("=BETADIST(1.01,2,3)"),
    ],
    "BETAINV": [
        c("=BETAINV(0.5,2,2)"),
        c("=BETAINV(0.25,2,5)"),
        c("=BETAINV(0.75,3,2)"),
        c("=BETAINV(0.5,1,1)"),
        c("=BETAINV(0.5,2,3,0,2)"),
        c("=BETAINV(0.75,2,3,0,4)"),
        c("=BETAINV(0.5,2,4,1,2)"),
        c("=BETAINV(1,2,4,1,2)"),
        c("=BETAINV(0,2,4,1,2)"),
        c("=BETAINV(A1,A2,A3,A4,A5)", "A1=n:0.4;A2=n:2;A3=n:5;A4=n:0;A5=n:1"),
        c('=BETAINV("0.4","2","3")'),
        c("=BETAINV(TRUE,2,3)"),
        c("=BETAINV(-0.1,2,3)"),
        c("=BETAINV(0.5,0,3)"),
        c("=BETAINV(0.5,2,3,1,1)"),
    ],
    "BINOMDIST": [
        c("=BINOMDIST(2,10,0.25,TRUE)"),
        c("=BINOMDIST(2,10,0.25,FALSE)"),
        c("=BINOMDIST(0,10,0.25,TRUE)"),
        c("=BINOMDIST(10,10,0.25,TRUE)"),
        c("=BINOMDIST(3,6,0.5,FALSE)"),
        c("=BINOMDIST(5,5,1,TRUE)"),
        c("=BINOMDIST(0,5,0,FALSE)"),
        c("=BINOMDIST(0,0,0.3,TRUE)"),
        c("=BINOMDIST(A1,A2,A3,TRUE)", "A1=n:4;A2=n:12;A3=n:0.2"),
        c('=BINOMDIST("2","10","0.25",FALSE)'),
        c("=BINOMDIST(2.9,10,0.25,FALSE)"),
        c("=BINOMDIST(2,10.9,0.25,FALSE)"),
        c("=BINOMDIST(-1,10,0.25,TRUE)"),
        c("=BINOMDIST(11,10,0.25,TRUE)"),
        c("=BINOMDIST(2,10,1.1,TRUE)"),
    ],
    "CHIDIST": [
        c("=CHIDIST(3.84,2)"),
        c("=CHIDIST(0,5)"),
        c("=CHIDIST(18.307,9)"),
        c("=CHIDIST(1,1)"),
        c("=CHIDIST(A1,A2)", "A1=n:5.991;A2=n:2"),
        c('=CHIDIST("3.84","2")'),
        c("=CHIDIST(2.5,2.9)"),
        c("=CHIDIST(10,100)"),
        c("=CHIDIST(-1,2)"),
        c("=CHIDIST(1,0)"),
        c('=CHIDIST("abc",2)'),
        c("=CHIDIST(TRUE,2)"),
        c("=CHIDIST(3,TRUE)"),
        c("=CHIDIST(3.84,2.5)"),
        c("=CHIDIST(100000,10)"),
    ],
    "CHIINV": [
        c("=CHIINV(0.95,2)"),
        c("=CHIINV(0.05,1)"),
        c("=CHIINV(0.5,2)"),
        c("=CHIINV(0.01,10)"),
        c("=CHIINV(A1,A2)", "A1=n:0.975;A2=n:5"),
        c('=CHIINV("0.95","2")'),
        c("=CHIINV(0.95,2.9)"),
        c("=CHIINV(-0.1,2)"),
        c("=CHIINV(1.1,2)"),
        c("=CHIINV(0.95,0)"),
        c("=CHIINV(0.95,-1)"),
        c('=CHIINV("abc",2)'),
        c("=CHIINV(TRUE,2)"),
        c("=CHIINV(0.95,TRUE)"),
        c("=CHIINV(0.999999,1000)"),
    ],
    "CHITEST": [
        c("=CHITEST(A1:B2,C1:D2)", "A1=n:10;B1=n:20;A2=n:30;B2=n:40;C1=n:10;D1=n:20;C2=n:30;D2=n:40"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=n:12;B1=n:18;A2=n:27;B2=n:43;C1=n:10;D1=n:20;C2=n:30;D2=n:40"),
        c("=CHITEST(A1:C2,C1:E2)", "A1=n:5;B1=n:8;C1=n:7;A2=n:9;B2=n:4;C2=n:6;D1=n:6;E1=n:5;D2=n:3;E2=n:7"),
        c("=CHITEST(A1:C1,E1:G1)", "A1=n:1;B1=n:2;C1=n:3;E1=n:2;F1=n:2;G1=n:2"),
        c("=CHITEST(A1:A3,E1:E3)", "A1=n:1;A2=n:2;A3=n:3;E1=n:3;E2=n:2;E3=n:1"),
        c("=CHITEST(C1:D2,A1:B2)", "A1=n:12;B1=n:18;A2=n:27;B2=n:43;C1=n:10;D1=n:20;C2=n:30;D2=n:40"),
        c("=CHITEST({1,2;3,4},{2,2;2,2})"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;C1=n:0;D1=n:3;C2=n:3;D2=n:0"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;C1=n:0;D1=n:1;C2=n:2;D2=n:3"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;C1=n:-1;D1=n:2;C2=n:3;D2=n:4"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=t:x;B1=n:2;A2=n:3;B2=n:4;C1=n:1;D1=n:2;C2=n:3;D2=n:4"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;C1=t:x;D1=n:2;C2=n:3;D2=n:4"),
        c("=CHITEST(A1:B3,C1:D2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4;A3=n:5;B3=n:6;C1=n:1;D1=n:2;C2=n:3;D2=n:4"),
        c("=CHITEST(A1:B2,C1:D2)", "A1=e:#N/A;B1=n:2;A2=n:3;B2=n:4;C1=n:1;D1=n:2;C2=n:3;D2=n:4"),
        c("=CHITEST(A1:B1,C1:D1)", "A1=n:0;B1=n:0;C1=n:1;D1=n:1"),
    ],
    "CONFIDENCE": [
        c("=CONFIDENCE(0.05,10,100)"),
        c("=CONFIDENCE(0.01,10,100)"),
        c("=CONFIDENCE(0.5,10,100)"),
        c("=CONFIDENCE(0.95,10,100)"),
        c("=CONFIDENCE(0.05,1,2)"),
        c("=CONFIDENCE(A1,A2,A3)", "A1=n:0.05;A2=n:2.5;A3=n:30"),
        c('=CONFIDENCE("0.05","10","100")'),
        c("=CONFIDENCE(0.05,10,100.9)"),
        c("=CONFIDENCE(0.05,10,1)"),
        c("=CONFIDENCE(0,10,100)"),
        c("=CONFIDENCE(1,10,100)"),
        c("=CONFIDENCE(0.05,0,100)"),
        c("=CONFIDENCE(0.05,-10,100)"),
        c("=CONFIDENCE(0.05,10,0)"),
        c('=CONFIDENCE("alpha",10,100)'),
    ],
    "COVAR": [
        c("=COVAR(A1:A5,B1:B5)", PAIR5),
        c("=COVAR(A1:A5,C1:C5)", PAIR5 + ";C1=n:5;C2=n:4;C3=n:3;C4=n:2;C5=n:1"),
        c("=COVAR(A1:A5,C1:C5)", PAIR5 + ";C1=n:2;C2=n:2;C3=n:2;C4=n:2;C5=n:2"),
        c("=COVAR(A1,B1)", "A1=n:2;B1=n:7"),
        c("=COVAR(A1:A5,B1:B5)", PAIR5 + ";A3=n:30;A4=n:40;A5=n:50"),
        c("=COVAR(A1:A5,A1:A5)", SERIES5),
        c("=COVAR(B1:B5,{1,2,3,4,5})", PAIR5),
        c("=COVAR(A1:D1,E1:H1)", "A1=n:1;B1=n:2;C1=n:3;D1=n:4;E1=n:5;F1=n:6;G1=n:7;H1=n:8"),
        c("=COVAR(A1:A3,B1:B3)", "A1=n:1;A2=t:x;A3=n:3;B1=n:10;B2=n:20;B3=n:30"),
        c("=COVAR(A1:A3,B1:B3)", "A1=b:1;A2=b:0;A3=n:3;B1=n:10;B2=n:20;B3=n:30"),
        c("=COVAR(A1:A3,B1:B3)", "A1=n:1;A3=n:3;B1=n:10;B2=n:20;B3=n:30"),
        c("=COVAR(A1:A3,B1:B2)", "A1=n:1;A2=n:2;A3=n:3;B1=n:4;B2=n:5"),
        c("=COVAR(A1:A2,B1:B2)", "A1=n:1;A2=e:#N/A;B1=n:4;B2=n:5"),
        c('=COVAR("x",A1)', "A1=n:1"),
        c("=COVAR({1,2,3},{4,5,6})"),
    ],
    "CRITBINOM": [
        c("=CRITBINOM(100,0.5,0.5)"),
        c("=CRITBINOM(10,0.25,0.95)"),
        c("=CRITBINOM(10,0.5,0.05)"),
        c("=CRITBINOM(1,0.5,0.5)"),
        c("=CRITBINOM(20,0.8,0.9)"),
        c("=CRITBINOM(1000,0.01,0.99)"),
        c("=CRITBINOM(A1,A2,A3)", "A1=n:40;A2=n:0.2;A3=n:0.75"),
        c('=CRITBINOM("40","0.2","0.75")'),
        c("=CRITBINOM(10.9,0.5,0.5)"),
        c("=CRITBINOM(20,0.999,0.5)"),
        c("=CRITBINOM(20,0.001,0.5)"),
        c("=CRITBINOM(0,0.5,0.5)"),
        c("=CRITBINOM(10,-0.1,0.5)"),
        c("=CRITBINOM(-1,0.5,0.5)"),
        c("=CRITBINOM(10,0.5,1.1)"),
    ],
    "EXPONDIST": [
        c("=EXPONDIST(0.5,2,TRUE)"),
        c("=EXPONDIST(0.5,2,FALSE)"),
        c("=EXPONDIST(0,2,TRUE)"),
        c("=EXPONDIST(20,2,TRUE)"),
        c("=EXPONDIST(0,2,FALSE)"),
        c("=EXPONDIST(2.5,1.5,TRUE)"),
        c("=EXPONDIST(A1,A2,TRUE)", "A1=n:1.5;A2=n:0.75"),
        c('=EXPONDIST("1.5","0.75",FALSE)'),
        c("=EXPONDIST(-1,2,TRUE)"),
        c("=EXPONDIST(1,0,TRUE)"),
        c("=EXPONDIST(1,-2,TRUE)"),
        c('=EXPONDIST("x",2,TRUE)'),
        c('=EXPONDIST(1,"lambda",TRUE)'),
        c("=EXPONDIST(TRUE,TRUE,TRUE)"),
        c("=EXPONDIST(1,2,0)"),
    ],
    "FDIST": [
        c("=FDIST(4.96,2,10)"),
        c("=FDIST(0,5,5)"),
        c("=FDIST(1,2,10)"),
        c("=FDIST(19,1,1)"),
        c("=FDIST(3,10,5)"),
        c("=FDIST(A1,A2,A3)", "A1=n:2.5;A2=n:4;A3=n:8"),
        c('=FDIST("2.5","4","8")'),
        c("=FDIST(2.5,4.9,8.9)"),
        c("=FDIST(TRUE,TRUE,2)"),
        c("=FDIST(1000,2,2)"),
        c("=FDIST(-1,2,2)"),
        c("=FDIST(1,0,2)"),
        c("=FDIST(1,2,0)"),
        c('=FDIST("x",2,2)'),
        c("=FDIST(2,0.5,0.5)"),
    ],
    "FINV": [
        c("=FINV(0.05,2,10)"),
        c("=FINV(0.5,5,5)"),
        c("=FINV(0.95,1,2)"),
        c("=FINV(0.01,10,10)"),
        c("=FINV(A1,A2,A3)", "A1=n:0.1;A2=n:3;A3=n:12"),
        c('=FINV("0.1","3","12")'),
        c("=FINV(0.1,3.9,12.9)"),
        c("=FINV(TRUE,2,2)"),
        c("=FINV(0.05,TRUE,2)"),
        c("=FINV(0.001,100,100)"),
        c("=FINV(0,2,2)"),
        c("=FINV(1.1,2,2)"),
        c("=FINV(-0.1,2,2)"),
        c("=FINV(0.05,0,2)"),
        c("=FINV(0.05,2,-1)"),
    ],
    "FTEST": [
        c("=FTEST(A1:A5,B1:B5)", PAIR5),
        c("=FTEST(A1:A5,B1:B5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:1;B2=n:2;B3=n:3;B4=n:4;B5=n:5"),
        c("=FTEST(A1:A5,B1:B5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:10;B2=n:20;B3=n:30;B4=n:40;B5=n:50"),
        c("=FTEST(B1:B5,A1:A5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:10;B2=n:20;B3=n:30;B4=n:40;B5=n:50"),
        c("=FTEST(A1:A5,B1:B5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:101;B2=n:102;B3=n:103;B4=n:104;B5=n:105"),
        c("=FTEST(A1:D1,E1:H1)", "A1=n:1;B1=n:2;C1=n:3;D1=n:4;E1=n:2;F1=n:4;G1=n:6;H1=n:8"),
        c("=FTEST({1,2,3,4},{2,4,6,8})"),
        c("=FTEST(A1:A4,B1:B4)", "A1=n:1;A2=t:x;A3=n:3;A4=n:5;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=FTEST(A1:A4,B1:B4)", "A1=b:1;A2=b:0;A3=n:3;A4=n:5;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=FTEST(A1:A4,B1:B4)", "A1=n:1;A3=n:3;A4=n:5;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=FTEST(A1:A5,B1:B4)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=FTEST(A1:A4,B1:B4)", "A1=e:#N/A;A2=n:2;A3=n:3;A4=n:4;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=FTEST(A1:A4,B1:B4)", "A1=n:1;A2=n:1;A3=n:1;A4=n:1;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=FTEST(A1:A4,B1:B4)", "A1=n:1;A2=n:1;A3=n:1;A4=n:1;B1=n:1;B2=n:1;B3=n:1;B4=n:1"),
        c("=FTEST({1,2,3},{1,2})"),
    ],
    "GAMMADIST": [
        c("=GAMMADIST(2,2,1,TRUE)"),
        c("=GAMMADIST(2,2,1,FALSE)"),
        c("=GAMMADIST(0,2,1,TRUE)"),
        c("=GAMMADIST(0,1,1,FALSE)"),
        c("=GAMMADIST(5,5,2,TRUE)"),
        c("=GAMMADIST(1,2,0.5,TRUE)"),
        c("=GAMMADIST(A1,A2,A3,TRUE)", "A1=n:2.5;A2=n:3;A3=n:1.5"),
        c('=GAMMADIST("2.5","3","1.5",FALSE)'),
        c("=GAMMADIST(2.5,3.9,1.5,TRUE)"),
        c("=GAMMADIST(1,2,TRUE,TRUE)"),
        c("=GAMMADIST(-1,2,1,TRUE)"),
        c("=GAMMADIST(1,0,1,TRUE)"),
        c("=GAMMADIST(1,2,0,TRUE)"),
        c('=GAMMADIST("x",2,1,TRUE)'),
        c("=GAMMADIST(1,2,3,0)"),
    ],
    "GAMMAINV": [
        c("=GAMMAINV(0.5,2,1)"),
        c("=GAMMAINV(0.9,2,3)"),
        c("=GAMMAINV(0.1,1,0.5)"),
        c("=GAMMAINV(0.99,5,2)"),
        c("=GAMMAINV(A1,A2,A3)", "A1=n:0.25;A2=n:3;A3=n:1.5"),
        c('=GAMMAINV("0.25","3","1.5")'),
        c("=GAMMAINV(0.25,3.9,1.5)"),
        c("=GAMMAINV(TRUE,2,1)"),
        c("=GAMMAINV(0.5,TRUE,1)"),
        c("=GAMMAINV(0.5,2,TRUE)"),
        c("=GAMMAINV(0,2,1)"),
        c("=GAMMAINV(1,2,1)"),
        c("=GAMMAINV(1.1,2,1)"),
        c("=GAMMAINV(0.5,0,1)"),
        c("=GAMMAINV(0.5,2,0)"),
    ],
    "HYPGEOMDIST": [
        c("=HYPGEOMDIST(1,4,10,20)"),
        c("=HYPGEOMDIST(0,5,6,20)"),
        c("=HYPGEOMDIST(2,6,10,20)"),
        c("=HYPGEOMDIST(4,10,10,20)"),
        c("=HYPGEOMDIST(0,0,5,10)"),
        c("=HYPGEOMDIST(7,10,10,10)"),
        c("=HYPGEOMDIST(A1,A2,A3,A4)", "A1=n:3;A2=n:8;A3=n:12;A4=n:30"),
        c('=HYPGEOMDIST("3","8","12","30")'),
        c("=HYPGEOMDIST(1.9,8,12,30)"),
        c("=HYPGEOMDIST(3,8.9,12,30)"),
        c("=HYPGEOMDIST(3,8,12.9,30)"),
        c("=HYPGEOMDIST(3,8,12,30.9)"),
        c("=HYPGEOMDIST(9,8,12,30)"),
        c("=HYPGEOMDIST(3,31,12,30)"),
        c("=HYPGEOMDIST(3,8,31,30)"),
    ],
    "LOGINV": [
        c("=LOGINV(0.5,0,1)"),
        c("=LOGINV(0.9,0,1)"),
        c("=LOGINV(0.1,0,2)"),
        c("=LOGINV(0.99,2,0.5)"),
        c("=LOGINV(A1,A2,A3)", "A1=n:0.75;A2=n:1;A3=n:0.25"),
        c('=LOGINV("0.75","1","0.25")'),
        c("=LOGINV(0.5,TRUE,1)"),
        c("=LOGINV(0.5,0,TRUE)"),
        c("=LOGINV(TRUE,0,1)"),
        c("=LOGINV(0.000001,0,1)"),
        c("=LOGINV(0,0,1)"),
        c("=LOGINV(1,0,1)"),
        c("=LOGINV(1.1,0,1)"),
        c("=LOGINV(0.5,0,0)"),
        c("=LOGINV(0.5,0,-1)"),
    ],
    "LOGNORMDIST": [
        c("=LOGNORMDIST(1,0,1)"),
        c("=LOGNORMDIST(2,0,1)"),
        c("=LOGNORMDIST(0,0,1)"),
        c("=LOGNORMDIST(5,2,1)"),
        c("=LOGNORMDIST(3,0,0.5)"),
        c("=LOGNORMDIST(A1,A2,A3)", "A1=n:4;A2=n:1;A3=n:0.5"),
        c('=LOGNORMDIST("4","1","0.5")'),
        c("=LOGNORMDIST(TRUE,0,1)"),
        c("=LOGNORMDIST(2,TRUE,1)"),
        c("=LOGNORMDIST(2,0,TRUE)"),
        c("=LOGNORMDIST(-1,0,1)"),
        c("=LOGNORMDIST(1,0,0)"),
        c("=LOGNORMDIST(1,0,-1)"),
        c('=LOGNORMDIST("x",0,1)'),
        c("=LOGNORMDIST(1E+100,0,1)"),
    ],
    "MODE": [
        c("=MODE(1,2,2,3)"),
        c("=MODE(A1:A6)", "A1=n:1;A2=n:2;A3=n:2;A4=n:3;A5=n:3;A6=n:3"),
        c("=MODE(A1:A4)", "A1=n:1;A2=n:2;A3=n:1;A4=n:2"),
        c("=MODE(1,2,3,4)"),
        c("=MODE(2,2)"),
        c("=MODE(TRUE,TRUE,FALSE)"),
        c('=MODE("2","2","3")'),
        c("=MODE(A1:A4)", "A1=t:x;A2=t:y;A3=t:z;A4=t:x"),
        c("=MODE(A1:A3)", "A1=n:1;A2=e:#N/A;A3=n:1"),
        c("=MODE(A1:A4)", "A1=n:0;A2=n:0;A4=n:1"),
        c("=MODE(-3,-3,2,2)"),
        c("=MODE(1.25,1.25,2.5,2.5)"),
        c("=MODE(1,2,2,3,3,3,4,4)"),
        c("=MODE({4,4,7,7,7})"),
        c("=MODE(A1:A4)", "A1=b:1;A2=b:1;A3=b:0;A4=n:2"),
    ],
    "NEGBINOMDIST": [
        c("=NEGBINOMDIST(2,5,0.3)"),
        c("=NEGBINOMDIST(0,1,0.5)"),
        c("=NEGBINOMDIST(10,10,0.5)"),
        c("=NEGBINOMDIST(3,2,0.8)"),
        c("=NEGBINOMDIST(1,100,0.01)"),
        c("=NEGBINOMDIST(A1,A2,A3)", "A1=n:4;A2=n:8;A3=n:0.25"),
        c('=NEGBINOMDIST("4","8","0.25")'),
        c("=NEGBINOMDIST(3.9,8,0.25)"),
        c("=NEGBINOMDIST(4,8.9,0.25)"),
        c("=NEGBINOMDIST(2,10,0.999)"),
        c("=NEGBINOMDIST(2,10,0.001)"),
        c("=NEGBINOMDIST(-1,5,0.3)"),
        c("=NEGBINOMDIST(2,0,0.3)"),
        c("=NEGBINOMDIST(2,5,-0.1)"),
        c("=NEGBINOMDIST(2,5,1.1)"),
    ],
    "NORM.INV": [
        c("=NORM.INV(0.5,0,1)"),
        c("=NORM.INV(0.841344746,0,1)"),
        c("=NORM.INV(0.158655254,0,1)"),
        c("=NORM.INV(0.9,100,15)"),
        c("=NORM.INV(0.01,-5,2)"),
        c("=NORM.INV(A1,A2,A3)", "A1=n:0.975;A2=n:10;A3=n:2"),
        c('=NORM.INV("0.975","10","2")'),
        c("=NORM.INV(0.5,TRUE,1)"),
        c("=NORM.INV(0.5,0,TRUE)"),
        c("=NORM.INV(TRUE,0,1)"),
        c("=NORM.INV(0.000001,0,1)"),
        c("=NORM.INV(0,0,1)"),
        c("=NORM.INV(1.1,0,1)"),
        c("=NORM.INV(0.5,0,0)"),
        c("=NORM.INV(0.5,0,-1)"),
    ],
    "NORMDIST": [
        c("=NORMDIST(0,0,1,TRUE)"),
        c("=NORMDIST(0,0,1,FALSE)"),
        c("=NORMDIST(1,0,1,TRUE)"),
        c("=NORMDIST(-1,0,1,TRUE)"),
        c("=NORMDIST(110,100,15,TRUE)"),
        c("=NORMDIST(A1,A2,A3,TRUE)", "A1=n:3;A2=n:1;A3=n:2"),
        c('=NORMDIST("3","1","2",FALSE)'),
        c("=NORMDIST(TRUE,0,1,TRUE)"),
        c("=NORMDIST(2,TRUE,1,TRUE)"),
        c("=NORMDIST(1,0,TRUE,TRUE)"),
        c("=NORMDIST(1,0,0,TRUE)"),
        c("=NORMDIST(1,0,-1,TRUE)"),
        c('=NORMDIST("x",0,1,TRUE)'),
        c("=NORMDIST(1,0,1,1)"),
        c("=NORMDIST(1,0,1,0)"),
    ],
    "NORMSDIST": [
        c("=NORMSDIST(0)"),
        c("=NORMSDIST(1)"),
        c("=NORMSDIST(-1)"),
        c("=NORMSDIST(1.959963985)"),
        c("=NORMSDIST(-3)"),
        c("=NORMSDIST(5)"),
        c("=NORMSDIST(A1)", "A1=n:1.281551566"),
        c('=NORMSDIST("1.28")'),
        c("=NORMSDIST(TRUE)"),
        c("=NORMSDIST(FALSE)"),
        c("=NORMSDIST(2.9)"),
        c("=NORMSDIST(-1E+100)"),
        c("=NORMSDIST(1E+100)"),
        c('=NORMSDIST("abc")'),
        c("=NORMSDIST(A1)", "A1=e:#N/A"),
    ],
    "NORMSINV": [
        c("=NORMSINV(0.5)"),
        c("=NORMSINV(0.975)"),
        c("=NORMSINV(0.025)"),
        c("=NORMSINV(0.9)"),
        c("=NORMSINV(0.01)"),
        c("=NORMSINV(A1)", "A1=n:0.001"),
        c('=NORMSINV("0.75")'),
        c("=NORMSINV(TRUE)"),
        c("=NORMSINV(FALSE)"),
        c("=NORMSINV(0.999999)"),
        c("=NORMSINV(0.000001)"),
        c("=NORMSINV(0)"),
        c("=NORMSINV(1)"),
        c("=NORMSINV(1.1)"),
        c("=NORMSINV(-0.1)"),
    ],
    "PERCENTRANK": [
        c("=PERCENTRANK(A1:A5,3)", SERIES5),
        c("=PERCENTRANK(A1:A5,3.5)", SERIES5),
        c("=PERCENTRANK(A1:A5,0)", SERIES5),
        c("=PERCENTRANK(A1:A5,6)", SERIES5),
        c("=PERCENTRANK(A1:A5,3.5,6)", SERIES5),
        c("=PERCENTRANK(A1:A5,3)", "A1=n:3;A2=n:1;A3=n:5;A4=n:2;A5=n:4"),
        c("=PERCENTRANK(A1:A5,2)", "A1=n:1;A2=n:2;A3=n:2;A4=n:4;A5=n:5"),
        c("=PERCENTRANK(A1,2)", "A1=n:2"),
        c("=PERCENTRANK(A1:A3,2)", "A1=n:2;A2=n:2;A3=n:2"),
        c("=PERCENTRANK(A1:A5,B1)", SERIES5 + ";B1=n:3.5"),
        c('=PERCENTRANK(A1:A5,"3.5")', SERIES5),
        c("=PERCENTRANK(A1:A3,2)", "A1=n:1;A2=t:2;A3=n:3"),
        c("=PERCENTRANK(A1:A5,3,0)", SERIES5),
        c("=PERCENTRANK(A1:A5,3,-1)", SERIES5),
        c("=PERCENTRANK(A1:A3,2)", "A1=n:1;A2=e:#N/A;A3=n:3"),
    ],
    "POISSON": [
        c("=POISSON(2,5,TRUE)"),
        c("=POISSON(2,5,FALSE)"),
        c("=POISSON(0,0,TRUE)"),
        c("=POISSON(0,0,FALSE)"),
        c("=POISSON(10,2.5,TRUE)"),
        c("=POISSON(10,10,FALSE)"),
        c("=POISSON(A1,A2,TRUE)", "A1=n:3;A2=n:4.5"),
        c('=POISSON("3","4.5",FALSE)'),
        c("=POISSON(2.9,5,FALSE)"),
        c("=POISSON(2,5.9,FALSE)"),
        c("=POISSON(TRUE,TRUE,TRUE)"),
        c("=POISSON(-1,5,TRUE)"),
        c("=POISSON(2,-5,TRUE)"),
        c('=POISSON("x",5,TRUE)'),
        c('=POISSON(2,"mean",TRUE)'),
    ],
    "QUARTILE": [
        c("=QUARTILE(A1:A5,0)", SERIES5),
        c("=QUARTILE(A1:A5,1)", SERIES5),
        c("=QUARTILE(A1:A5,2)", SERIES5),
        c("=QUARTILE(A1:A5,3)", SERIES5),
        c("=QUARTILE(A1:A5,4)", SERIES5),
        c("=QUARTILE(A1:A8,1)", SERIES8),
        c("=QUARTILE(A1:A5,3)", "A1=n:4;A2=n:1;A3=n:5;A4=n:2;A5=n:3"),
        c("=QUARTILE(A1:A5,2)", "A1=n:1;A2=n:2;A3=n:2;A4=n:4;A5=n:5"),
        c("=QUARTILE(A1:A4,1)", "A1=n:1;A2=t:x;A3=n:3;A4=n:5"),
        c("=QUARTILE(A1:A4,1)", "A1=b:1;A2=b:0;A3=n:3;A4=n:5"),
        c("=QUARTILE(A1:A4,1)", "A1=n:1;A3=n:3;A4=n:5"),
        c("=QUARTILE(A1:A5,TRUE)", SERIES5),
        c("=QUARTILE(A1:A5,FALSE)", SERIES5),
        c("=QUARTILE(A1:A5,1.9)", SERIES5),
        c("=QUARTILE(A1:A5,5)", SERIES5),
    ],
    "RANK": [
        c("=RANK(3,A1:A5)", SERIES5),
        c("=RANK(3,A1:A5,0)", SERIES5),
        c("=RANK(2.5,{1,2,3,4,5})"),
        c("=RANK(6,{1,2,3,4,5})"),
        c("=RANK(0,{1,2,3,4,5})"),
        c("=RANK(3,A1:A5)", "A1=n:4;A2=n:1;A3=n:5;A4=n:2;A5=n:3"),
        c("=RANK(3,A1:A6)", "A1=n:5;A2=n:3;A3=n:3;A4=n:2;A5=n:1;A6=n:4"),
        c("=RANK(3,A1:A5)", "A1=n:5;A2=t:x;A3=n:3;A4=n:2;A5=n:1"),
        c('=RANK("3",A1:A5)', SERIES5),
        c("=RANK(TRUE,A1:B2)", "A1=n:0;B1=n:1;A2=n:2;B2=n:3"),
        c("=RANK(3,A1:A3)", "A1=n:1;A2=e:#N/A;A3=n:3"),
        c("=RANK(3,A1:A5)", "A1=n:5;A2=n:4;A4=n:2;A5=n:1"),
        c("=RANK(3,A1:A5,TRUE)", SERIES5),
        c('=RANK(3,A1:A5,"0")', SERIES5),
        c("=RANK(2,A1:A4)", "A1=n:2;A2=n:2;A3=n:2;A4=n:2"),
    ],
    "STDEVP": [
        c("=STDEVP(1,2,3)"),
        c("=STDEVP(A1:A5)", SERIES5),
        c("=STDEVP(A1:B2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
        c("=STDEVP(A1:A5,C1:C5)", SERIES5 + ";C1=n:10;C2=n:20;C3=n:30;C4=n:40;C5=n:50"),
        c("=STDEVP(-3,-1,1,3)"),
        c("=STDEVP(2,2,2)"),
        c("=STDEVP(7)"),
        c("=STDEVP(A1:A4)", "A1=n:1;A2=t:x;A3=n:3;A4=n:5"),
        c("=STDEVP(A1:A4)", "A1=b:1;A2=b:0;A3=n:3;A4=n:5"),
        c("=STDEVP(A1:A4)", "A1=n:1;A3=n:3;A4=n:5"),
        c('=STDEVP("1","2","3")'),
        c("=STDEVP(TRUE,TRUE,FALSE)"),
        c("=STDEVP(A1:A3)", "A1=n:1;A2=e:#N/A;A3=n:3"),
        c("=STDEVP({1,2,3,4})"),
        c('=STDEVP("x","y")'),
    ],
    "TDIST": [
        c("=TDIST(2,10,2)"),
        c("=TDIST(2,10,1)"),
        c("=TDIST(0,5,1)"),
        c("=TDIST(0,5,2)"),
        c("=TDIST(1,1,2)"),
        c("=TDIST(5,30,1)"),
        c("=TDIST(A1,A2,A3)", "A1=n:2.5;A2=n:8;A3=n:1"),
        c('=TDIST("2.5","8","1")'),
        c("=TDIST(2.5,8.9,1)"),
        c("=TDIST(TRUE,1,1)"),
        c("=TDIST(1,TRUE,1)"),
        c("=TDIST(-1,10,2)"),
        c("=TDIST(1,0,2)"),
        c("=TDIST(1,10,0)"),
        c("=TDIST(1,10,3)"),
    ],
    "TINV": [
        c("=TINV(0.05,10,2)"),
        c("=TINV(0.05,10,1)"),
        c("=TINV(0.5,5,2)"),
        c("=TINV(0.01,30,2)"),
        c("=TINV(0.95,2,2)"),
        c("=TINV(A1,A2,A3)", "A1=n:0.1;A2=n:12;A3=n:2"),
        c('=TINV("0.1","12","2")'),
        c("=TINV(0.1,12.9,2)"),
        c("=TINV(TRUE,10,2)"),
        c("=TINV(0.05,TRUE,1)"),
        c("=TINV(0,10,2)"),
        c("=TINV(1.1,10,2)"),
        c("=TINV(0.05,0,2)"),
        c("=TINV(0.05,10,0)"),
        c("=TINV(0.05,10,3)"),
    ],
    "TTEST": [
        c("=TTEST(A1:A5,B1:B5,2,1)", PAIR5),
        c("=TTEST(A1:A5,B1:B5,1,1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:1;B2=n:2;B3=n:3;B4=n:4;B5=n:5"),
        c("=TTEST(A1:A5,B1:B5,2,1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:6;B2=n:7;B3=n:8;B4=n:9;B5=n:10"),
        c("=TTEST(A1:A5,B1:B4,2,1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:6;B2=n:7;B3=n:8;B4=n:9"),
        c("=TTEST(A1:A5,B1:B5,2,2)", "A1=n:1;A2=n:2;A3=n:4;A4=n:8;A5=n:16;B1=n:2;B2=n:3;B3=n:5;B4=n:7;B5=n:11"),
        c("=TTEST(A1:A5,B1:B5,2,3)", "A1=n:1;A2=n:2;A3=n:4;A4=n:8;A5=n:16;B1=n:2;B2=n:3;B3=n:5;B4=n:7;B5=n:11"),
        c("=TTEST(A1:A5,B1:B5,1,1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5;B1=n:5;B2=n:3;B3=n:4;B4=n:1;B5=n:2"),
        c("=TTEST(A1:A5,B1:B5,1,2)", PAIR5),
        c("=TTEST(A1:A5,B1:B5,1,3)", PAIR5),
        c("=TTEST({1,2,3,4},{2,4,6,8},2,2)"),
        c("=TTEST(A1:A4,B1:B4,2,1)", "A1=n:1;A2=t:x;A3=n:3;A4=n:5;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=TTEST(A1:A4,B1:B4,2,2)", "A1=e:#N/A;A2=n:2;A3=n:3;A4=n:4;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=TTEST(A1:A4,B1:B4,2,2)", "A1=n:1;A2=n:1;A3=n:1;A4=n:1;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=TTEST(A1:A4,B1:B4,0,2)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
        c("=TTEST(A1:A4,B1:B4,2,0)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;B1=n:2;B2=n:4;B3=n:6;B4=n:8"),
    ],
    "VARP": [
        c("=VARP(1,2,3)"),
        c("=VARP(A1:A5)", SERIES5),
        c("=VARP(A1:B2)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
        c("=VARP(A1:A5,C1:C5)", SERIES5 + ";C1=n:10;C2=n:20;C3=n:30;C4=n:40;C5=n:50"),
        c("=VARP(-3,-1,1,3)"),
        c("=VARP(2,2,2)"),
        c("=VARP(7)"),
        c("=VARP(A1:A4)", "A1=n:1;A2=t:x;A3=n:3;A4=n:5"),
        c("=VARP(A1:A4)", "A1=b:1;A2=b:0;A3=n:3;A4=n:5"),
        c("=VARP(A1:A4)", "A1=n:1;A3=n:3;A4=n:5"),
        c('=VARP("1","2","3")'),
        c("=VARP(TRUE,TRUE,FALSE)"),
        c("=VARP(A1:A3)", "A1=n:1;A2=e:#N/A;A3=n:3"),
        c("=VARP({1,2,3,4})"),
        c('=VARP("x","y")'),
    ],
    "WEIBULL": [
        c("=WEIBULL(1,1,1,TRUE)"),
        c("=WEIBULL(1,1,1,FALSE)"),
        c("=WEIBULL(0,2,1,TRUE)"),
        c("=WEIBULL(0,1,1,FALSE)"),
        c("=WEIBULL(2,2,3,TRUE)"),
        c("=WEIBULL(A1,A2,A3,TRUE)", "A1=n:1.5;A2=n:2.5;A3=n:2"),
        c('=WEIBULL("1.5","2.5","2",FALSE)'),
        c("=WEIBULL(1.5,2.9,2,TRUE)"),
        c("=WEIBULL(TRUE,2,1,TRUE)"),
        c("=WEIBULL(1,TRUE,1,TRUE)"),
        c("=WEIBULL(-1,2,1,TRUE)"),
        c("=WEIBULL(1,0,1,TRUE)"),
        c("=WEIBULL(1,2,0,TRUE)"),
        c('=WEIBULL("x",2,1,TRUE)'),
        c("=WEIBULL(1,2,3,0)"),
    ],
    "ZTEST": [
        c("=ZTEST(A1:A5,3)", SERIES5),
        c("=ZTEST(A1:A5,2)", SERIES5),
        c("=ZTEST(A1:A5,4)", SERIES5),
        c("=ZTEST(A1:A5,3,1)", SERIES5),
        c("=ZTEST(A1:A5,3,2)", SERIES5),
        c("=ZTEST(A1:A5,B1)", SERIES5 + ";B1=n:3.5"),
        c('=ZTEST(A1:A5,"3")', SERIES5),
        c("=ZTEST({1,2,3,4,5},3)"),
        c("=ZTEST(A1:A4,3)", "A1=n:1;A2=t:x;A3=n:3;A4=n:5"),
        c("=ZTEST(A1:A4,3)", "A1=b:1;A2=b:0;A3=n:3;A4=n:5"),
        c("=ZTEST(A1:A4,3)", "A1=n:1;A3=n:3;A4=n:5"),
        c("=ZTEST(A1:A3,3)", "A1=n:1;A2=e:#N/A;A3=n:3"),
        c("=ZTEST(A1,3)", "A1=n:1"),
        c("=ZTEST(A1:A3,3)", "A1=n:1;A2=n:1;A3=n:1"),
        c('=ZTEST(A1:A5,"x")', SERIES5),
    ],
}


def common_database(function: str, index: int, formula: str, criteria: str, *, database: str = DB) -> tuple[str, str]:
    return c(formula, f"{database};{criteria}")


def database_cases(function: str) -> list[tuple[str, str]]:
    d = "A1:D7"
    if function == "DGET":
        return [
            common_database(function, 1, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "East", "Product", "Apple")),
            common_database(function, 2, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "West", "Product", "Apple")),
            common_database(function, 3, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "South", "Product", "Fig")),
            common_database(function, 4, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "East", "Product", "Pear")),
            common_database(function, 5, '=DGET(A1:D7,"Sales",E1:F2)', "E1=t:Sales;E2=t:>40"),
            common_database(function, 6, '=DGET(A1:D7,2,E1:F2)', crit2("Region", "West", "Product", "Pear")),
            common_database(function, 7, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "North", "Product", "A*")),
            common_database(function, 8, '=DGET(A1:D7,"Sales",E1:F2)', "E1=t:Active;E2=b:1;F1=t:Sales;F2=t:>=30"),
            common_database(function, 9, '=DGET(A1:D7,"Sales",E1:F2)', "E1=t:Region;F1=t:Product;E2=t:East;F2=t:Pear;E3=t:West"),
            common_database(function, 10, '=DGET(A1:D7,"Sales",E1:E2)', crit("Region", "Nowhere")),
            common_database(function, 11, '=DGET(A1:D8,"Sales",E1:F2)', crit2("Region", "East", "Product", "Apple"), database=DB + ";A8=t:East;B8=t:Apple;C8=n:99;D8=b:1"),
            common_database(function, 12, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "South", "Product", "Fig"), database=DB.replace("C7=t:Pending", "C7=blank")),
            common_database(function, 13, '=DGET(A1:D7,"NoSuchField",E1:E2)', crit("Region", "East")),
            common_database(function, 14, '=DGET(A1:D7,"Sales",E1:F2)', crit2("Region", "East", "Product", "Apple"), database=DB.replace("C2=n:10", "C2=e:#N/A")),
            common_database(function, 15, '=DGET(A1:D7,"Sales",E1:E2)', "E1=t:Region;E2=e:#N/A"),
        ]

    cases = [
        common_database(function, 1, f'={function}({d},"Sales",E1:E2)', crit("Region", "East")),
        common_database(function, 2, f'={function}({d},"Sales",E1:E2)', crit("Product", "Apple")),
        common_database(function, 3, f'={function}({d},"Sales",E1:E2)', crit("Sales", ">25")),
        common_database(function, 4, f'={function}({d},"Sales",E1:F2)', crit2("Region", "East", "Product", "Pear")),
        common_database(function, 5, f'={function}({d},"Sales",E1:E2)', "E1=t:Region;E2=t:East;E3=t:West"),
        common_database(function, 6, f'={function}({d},"Sales",E1:E3)', "E1=t:Sales;E2=t:>=30;E3=t:<=50"),
        common_database(function, 7, f'={function}({d},3,E1:E2)', crit("Sales", ">20")),
        common_database(function, 8, f'={function}({d},"Sales",E1:E2)', crit("Product", "A*")),
        common_database(function, 9, f'={function}({d},"Sales",E1:E2)', crit("Product", "<>Apple")),
        common_database(function, 10, f'={function}({d},"Sales",E1:E2)', "E1=t:Active;E2=b:1"),
        common_database(function, 11, f'={function}({d},"Sales",E1:E2)', crit("Region", "<>Never")),
        common_database(function, 12, f'={function}({d},"Sales",E1:E2)', crit("Region", "Nowhere")),
    ]
    if function == "DCOUNT":
        cases.append(common_database(function, 13, f'={function}({d},"Product",E1:E2)', crit("Region", "<>Never")))
    elif function == "DCOUNTA":
        cases.append(common_database(function, 13, f'={function}({d},"Product",E1:E2)', crit("Region", "<>Never")))
    elif function in {"DAVERAGE", "DMAX", "DMIN", "DSUM", "DPRODUCT"}:
        negative = DB.replace("C2=n:10", "C2=n:-10").replace("C3=n:20", "C3=n:-5")
        cases.append(common_database(function, 13, f'={function}({d},"Sales",E1:E2)', crit("Region", "East"), database=negative))
    elif function in {"DSTDEV", "DSTDEVP", "DVAR", "DVARP"}:
        cases.append(common_database(function, 13, f'={function}({d},"Sales",E1:E2)', crit("Region", "North")))
    else:
        raise AssertionError(function)
    cases.extend([
        common_database(function, 14, f'={function}({d},"NoSuchField",E1:E2)', crit("Region", "East")),
        common_database(function, 15, f'={function}({d},"Sales",E1:E2)', crit("Region", "East"), database=DB.replace("C2=n:10", "C2=e:#N/A")),
    ])
    return cases


for _name in (
    "DAVERAGE", "DCOUNT", "DCOUNTA", "DGET", "DMAX", "DMIN", "DPRODUCT",
    "DSTDEV", "DSTDEVP", "DSUM", "DVAR", "DVARP",
):
    PURE[_name] = database_cases(_name)


DEGRADATION: dict[str, list[tuple[str, str]]] = {
    "CALL": [
        c('=CALL("MoonCalcMissingAddin","MissingProcedure",1)'),
        c('=CALL("mooncalc_missing.xla","MissingProcedure",1)'),
        c('=CALL("","MissingProcedure")'),
    ],
    "CUBEKPIMEMBER": [
        c('=CUBEKPIMEMBER("SalesModel","[Measures].[Revenue]","KPI Name")'),
        c('=CUBEKPIMEMBER("SalesModel","[Measures].[Revenue KPI]","KPI Value")'),
        c('=CUBEKPIMEMBER("","[Measures].[Revenue KPI]","KPI Value")'),
    ],
    "CUBEMEMBER": [
        c('=CUBEMEMBER("SalesModel","[Product].[Category].[All Products]")'),
        c('=CUBEMEMBER("SalesModel","[Measures].[Revenue]","Revenue caption")'),
        c('=CUBEMEMBER("","[Measures].[Revenue]")'),
    ],
    "CUBEMEMBERPROPERTY": [
        c('=CUBEMEMBERPROPERTY(CUBEMEMBER("SalesModel","[Product].[Category].[All Products]"),"Name")'),
        c('=CUBEMEMBERPROPERTY(CUBEMEMBER("SalesModel","[Measures].[Revenue]"),"Caption")'),
        c('=CUBEMEMBERPROPERTY(CUBEMEMBER("SalesModel","[Product].[Category].[Bikes]"),"Missing Property")'),
    ],
    "CUBERANKEDMEMBER": [
        c('=CUBERANKEDMEMBER("SalesModel","[Product].[Category].Members",1)'),
        c('=CUBERANKEDMEMBER("SalesModel","[Product].[Category].Members",2,"Second category")'),
        c('=CUBERANKEDMEMBER("SalesModel","[Product].[Category].Members",0)'),
    ],
    "CUBESET": [
        c('=CUBESET("SalesModel","[Product].[Category].Members")'),
        c('=CUBESET("SalesModel","{[Measures].[Revenue],[Measures].[Cost]}","Measures")'),
        c('=CUBESET("SalesModel","[Product].[Category].Members",,1,"[Measures].[Revenue]")'),
    ],
    "CUBESETCOUNT": [
        c('=CUBESETCOUNT(CUBESET("SalesModel","[Product].[Category].Members"))'),
        c('=CUBESETCOUNT(CUBESET("SalesModel","{[Measures].[Revenue],[Measures].[Cost]}"))'),
        c('=CUBESETCOUNT("Not a cube set")'),
    ],
    "CUBEVALUE": [
        c('=CUBEVALUE("SalesModel","[Measures].[Revenue]")'),
        c('=CUBEVALUE("SalesModel","[Measures].[Revenue]","[Product].[Category].[Bikes]")'),
        c('=CUBEVALUE("","[Measures].[Revenue]")'),
    ],
    "ENCODEURL": [
        c('=ENCODEURL("https://example.invalid/a b?q=月相&x=1")'),
        c('=ENCODEURL("folder/100% ready#part")'),
        c("=ENCODEURL(1/0)"),
    ],
    "FILTERXML": [
        c('=FILTERXML("<root><item>alpha</item><item>beta</item></root>","/root/item[2]")'),
        c('=FILTERXML("<root><item>月相</item></root>","/root/item")'),
        c('=FILTERXML("<root><item>broken</root>","/root/item")'),
    ],
    "GETPIVOTDATA": [
        c('=GETPIVOTDATA("Sales",$A$1)'),
        c('=GETPIVOTDATA("Sum of Sales",$A$3,"Region","East")'),
        c('=GETPIVOTDATA("Revenue",$A$1,"Year",2024,"Month","Jan")'),
    ],
    "HYPERLINK": [
        c('=HYPERLINK("https://example.invalid/report","Open report")'),
        c('=HYPERLINK("#A1","Jump to input")'),
        c('=HYPERLINK(1/0,"Broken target")'),
    ],
    "IMAGE": [
        c('=IMAGE("https://example.invalid/w6.png")'),
        c('=IMAGE("https://example.invalid/w6.png","Offline image")'),
        c('=IMAGE("","Missing image")'),
    ],
    "REGISTER.ID": [
        c('=REGISTER.ID("MoonCalc.MissingAddin")'),
        c('=REGISTER.ID("Not.A.Registered.ProgID")'),
        c('=REGISTER.ID("")'),
    ],
    "RTD": [
        c('=RTD("MoonCalc.MissingRTD","Server1","Price")'),
        c('=RTD("Not.A.Registered.ProgID","Server1","Price")'),
        c('=RTD("MoonCalc.MissingRTD","Server1","Price","USD")'),
    ],
    "STOCKHISTORY": [
        c('=STOCKHISTORY("MSFT",DATE(2024,1,2),DATE(2024,1,5))'),
        c('=STOCKHISTORY("MSFT",DATE(2024,1,2),DATE(2024,1,5),0,1,"Date,Close,Volume")'),
        c('=STOCKHISTORY("MSFT",DATE(2024,1,2),DATE(2024,1,5),3)'),
    ],
    "WEBSERVICE": [
        c('=WEBSERVICE("https://example.invalid/w6.xml")'),
        c('=WEBSERVICE("not a url")'),
        c('=WEBSERVICE("")'),
    ],
}

REASONS = {
    "CALL": "Calls an add-in or XLM procedure by module and procedure name; unavailable modules/procedures exercise host registration and #NAME?/#VALUE! failures.",
    "CUBEKPIMEMBER": "Reads a KPI property from a workbook Data Model connection; no SalesModel connection exists, so offline/host lookup failures are expected.",
    "CUBEMEMBER": "Resolves an OLAP member through a workbook Data Model connection; missing connection and member lookups expose host/model dependency.",
    "CUBEMEMBERPROPERTY": "Requests a property of a CUBEMEMBER resolved from a Data Model; dependency is compounded by missing connection or property names.",
    "CUBERANKEDMEMBER": "Ranks members of a Data Model set; missing connection, out-of-range rank, and optional-caption paths exercise host/model errors.",
    "CUBESET": "Builds an OLAP set from a Data Model connection; plain/captioned/sorted probes all lack the required host model connection.",
    "CUBESETCOUNT": "Counts a CUBESET result; nested model lookup and a non-set string exercise missing-connection and #VALUE! paths.",
    "CUBEVALUE": "Reads a measure from a workbook Data Model connection; plain/sliced/blank-connection probes expose offline model dependency.",
    "ENCODEURL": "Catalog marks this a degradation candidate, but encoding itself is local; probes cover Unicode/escaping and error propagation. Any degradation would be host/locale parity, not network access.",
    "FILTERXML": "Uses the host XML parser and XPath implementation rather than a workbook value; valid Unicode and malformed XML distinguish parser availability and errors.",
    "GETPIVOTDATA": "Requires a real PivotTable host object at the data_field/pivot_table location; the A1:H20 grid contains only plain values, so lookup failures are expected.",
    "HYPERLINK": "Creates a host hyperlink object; reserved example.invalid and an internal bookmark avoid network use, while a broken target checks error propagation.",
    "IMAGE": "Requires host in-cell-image support and normally retrieves an external image; reserved example.invalid and empty-source probes focus on unavailable host/network resources.",
    "REGISTER.ID": "Queries the host add-in/COM registration table by ProgID; nonexistent and blank ProgIDs exercise registry dependency and errors.",
    "RTD": "Requires a registered RealTimeData COM server and server/topics; missing ProgIDs and multiple topics exercise host-server dependency and failures.",
    "STOCKHISTORY": "Retrieves market data from an online service; normal/header-property/invalid-interval probes require network availability and deterministic timeout handling when collected.",
    "WEBSERVICE": "Performs an HTTP request for XML/text; reserved example.invalid and malformed/empty URLs exercise offline connection and validation errors.",
}


def catalog_selection() -> tuple[list[dict[str, str]], Counter]:
    with CATALOG.open(encoding="utf-8-sig", newline="") as f:
        rows = list(csv.DictReader(f, delimiter="\t"))
    selected = [r for r in rows if r["official_status"] == "registered" and r["implemented"] == "no" and r["wave"] == "W6"]
    return selected, Counter(r["classification"] for r in selected)


def validate() -> tuple[list[dict[str, str]], list[tuple[str, str, str]]]:
    selected, classes = catalog_selection()
    names = [r["name"] for r in selected]
    assert len(selected) == 64, len(selected)
    assert len(set(names)) == 64
    assert set(names) == set(PURE) | set(DEGRADATION)
    assert set(PURE).isdisjoint(DEGRADATION)
    assert set(REASONS) == set(DEGRADATION)
    assert classes == Counter({"pure-compute": 47, "degradation-candidate": 17}), classes

    records: list[tuple[str, str, str]] = []
    for row in selected:
        name = row["name"]
        cases = PURE[name] if row["classification"] == "pure-compute" else DEGRADATION[name]
        minimum = 15 if row["classification"] == "pure-compute" else 3
        assert len(cases) >= minimum, (name, len(cases), minimum)
        assert len(cases) == len(set(cases)), (name, "duplicate formula/setup pair")
        for i, (formula, setup) in enumerate(cases, 1):
            pid = f"w6-{name.lower()}-{i:03d}"
            assert re.fullmatch(r"w6-[a-z0-9.]+-\d{3}", pid), pid
            assert formula.startswith("="), (pid, formula)
            assert name.upper() in formula.upper(), (pid, name, formula)
            assert "\t" not in formula and "\n" not in formula
            assert "\t" not in setup and "\n" not in setup
            for item in filter(None, setup.split(";")):
                address = item.split("=", 1)[0]
                match = re.fullmatch(r"([A-Z]+)(\d+)", address)
                assert match, (pid, address)
                col, rownum = match.groups()
                colnum = 0
                for ch in col:
                    colnum = colnum * 26 + ord(ch) - 64
                assert 1 <= colnum <= 8 and 1 <= int(rownum) <= 20, (pid, address)
            records.append((pid, formula, setup))
    assert len(records) == len({r[0] for r in records})
    return selected, records


def write_outputs(selected: list[dict[str, str]], records: list[tuple[str, str, str]]) -> None:
    lines = [
        "# W6 semantic probes against desktop Excel 2024 / 2611 (COM).",
        "# Columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json",
        "# Setup is restricted to A1:H20; J1 is the result anchor. Expected values come from a later Excel v5 run.",
    ]
    for pid, formula, setup in records:
        fields = [pid, "J1", "normal", "1", "1", formula, setup, "{}"]
        assert len(fields) == 8
        lines.append("\t".join(fields))
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")

    degradation_lines = [
        "# W6 degradation-candidate evidence plan.",
        "# Columns: function<TAB>reason",
        "function\treason",
    ]
    for row in selected:
        if row["classification"] == "degradation-candidate":
            name = row["name"]
            reason = REASONS[name]
            assert "\t" not in reason and "\n" not in reason
            degradation_lines.append(f"{name}\t{reason}")
    DEGRADATION_OUT.write_text("\n".join(degradation_lines) + "\n", encoding="utf-8")


def main() -> None:
    selected, records = validate()
    write_outputs(selected, records)
    per_function = Counter(pid.rsplit("-", 1)[0] for pid, _, _ in records)
    print(f"catalog: {len(selected)} functions (47 pure-compute, 17 degradation-candidate)")
    print(f"w6.tsv: {len(records)} probes; per-function min={min(per_function.values())}, max={max(per_function.values())}")
    print(f"w6_degradation.tsv: {len(REASONS)} functions/reasons")
    for path in (OUT, DEGRADATION_OUT):
        data = path.read_bytes()
        print(f"{path.relative_to(ROOT)}: {len(data)} bytes sha256={hashlib.sha256(data).hexdigest()}")


if __name__ == "__main__":
    main()
