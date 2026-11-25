#!/usr/bin/env python3
"""Generate targeted W3 clarification probes; Excel supplies all answers."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "corpus/probes/w3_clarify.tsv"

CASES = []
for fn in ("BESSELI", "BESSELJ", "BESSELY", "BESSELK"):
    for i, (x, order) in enumerate((
        (1.9, 2), (0.5, 0), (-1, 2), (5, 3), (1, 0), (2.5, 1.9),
        (1.5, 2), (10, 0), (-2.5, 3), (1, 1.9), (0.1, 0), (100, 0),
    ), 1):
        CASES.append((f"w3c-{fn.lower()}-{i:03d}", f"={fn}({x},{order})", ""))

CASES.extend([
    ("w3c-mround-001", "=MROUND(6.05,0.1)", ""),
    ("w3c-mround-002", "=MROUND(6.15,0.1)", ""),
    ("w3c-mround-003", "=MROUND(-6.05,0.1)", ""),
    ("w3c-mround-004", "=MROUND(6.05,-0.1)", ""),
    ("w3c-mround-005", "=MROUND(TRUE,1)", ""),
    ("w3c-mround-006", '=MROUND("6.05","0.1")', ""),
    ("w3c-aggregate-001", "=AGGREGATE(14,6,A1:A8,2)", "A1=n:1;A2=n:2;A3=n:2;A4=n:4;A5=blank;A6=t:x;A7=e:#N/A;A8=f:=5+1"),
    ("w3c-aggregate-002", "=AGGREGATE(16,6,A1:A8,2)", "A1=n:1;A2=n:2;A3=n:2;A4=n:4;A5=blank;A6=t:x;A7=e:#N/A;A8=f:=5+1"),
    ("w3c-aggregate-003", "=AGGREGATE(9,4,A1:A5)", "A1=n:1;A2=e:#DIV/0!;A3=n:3;A4=n:4;A5=n:5"),
    ("w3c-aggregate-004", "=AGGREGATE(16,6,A1:A5,0.5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("w3c-aggregate-005", "=AGGREGATE(14,6,(A1:A5)/(A1:A5>2),1)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("w3c-aggregate-006", "=AGGREGATE(16,6,(A1:A5)/(A1:A5>0),0.5)", "A1=n:1;A2=n:2;A3=n:3;A4=n:4;A5=n:5"),
    ("w3c-aggregate-007", "=AGGREGATE(9,0,A1:A4)", "A1=n:1;A2=f:=SUBTOTAL(9,A3:A4);A3=n:3;A4=n:4"),
    ("w3c-aggregate-008", "=AGGREGATE(9,5,A1:A4)", "A1=n:1;A2=f:=SUBTOTAL(9,A3:A4);A3=n:3;A4=n:4"),
    ("w3c-aggregate-009", "=AGGREGATE(9,6,{1,2,3})", ""),
    ("w3c-sqrtpi-001", "=SQRTPI(TRUE)", ""),
    ("w3c-sumifs-001", '=SUMIFS(B1:B3,A1:A3,">1")', "A1=t:1;A2=t:2;A3=t:3;B1=n:10;B2=n:20;B3=n:30"),
    ("w3c-sumx2my2-001", "=SUMX2MY2(A1:A3,B1:B3)", "A1=n:1;A2=t:2;A3=b:1;B1=n:4;B2=n:5;B3=n:6"),
    ("w3c-imsub-001", '=IMSUB("3-4i","1-2j")', ""),
    ("w3c-imdiv-001", '=IMDIV("3-4i","1-2j")', ""),
    ("w3c-imsum-001", '=IMSUM("3-4i","1-2j")', ""),
    ("w3c-improduct-001", '=IMPRODUCT("3-4i","1-2j")', ""),
    ("w3c-seriesum-001", "=SERIESSUM(A1:B2,1,1,1)", "A1=n:1;B1=n:2;A2=n:3;B2=n:4"),
])

lines = [
    "# Targeted W3 clarification probes against Excel 2024 / 2611.",
    "# Columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json",
]
for pid, formula, setup in CASES:
    lines.append("\t".join((pid, "J1", "normal", "1", "1", formula, setup, "{}")))
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print(f"wrote {OUT.relative_to(ROOT)}: {len(CASES)} probes")
