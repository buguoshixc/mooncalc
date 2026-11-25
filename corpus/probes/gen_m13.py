#!/usr/bin/env python3
"""Generate M13 date-system, zh-CN locale, and non-BMP case probes."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "corpus/probes"
HEADER = "# Columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json"


def write(name, cases):
    lines = [f"# {name} against Excel 2024 / 2611.", HEADER]
    for pid, formula, setup, options in cases:
        lines.append("\t".join((pid, "J1", "normal", "1", "1", formula, setup,
                                json.dumps(options, ensure_ascii=False, separators=(",", ":")))))
    (OUT / f"{name}.tsv").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{name}: {len(cases)} probes")


dates = []
date_cases = [
    ("=DATE(1904,1,1)", ""), ("=DATE(1904,1,2)", ""), ("=DATE(1904,2,29)", ""),
    ("=DATE(1904,3,1)", ""), ("=DATE(2024,1,1)", ""), ("=DATE(2024,2,29)", ""),
    ("=YEAR(0)", ""), ("=MONTH(0)", ""), ("=DAY(0)", ""),
    ("=YEAR(1)", ""), ("=MONTH(1)", ""), ("=DAY(1)", ""),
    ("=YEAR(1462)", ""), ("=MONTH(1462)", ""), ("=DAY(1462)", ""),
    ("=WEEKDAY(0,1)", ""), ("=WEEKDAY(0,2)", ""), ("=ISOWEEKNUM(0)", ""),
    ("=TEXT(0,\"yyyy-mm-dd\")", ""), ("=TEXT(1,\"yyyy-mm-dd\")", ""),
    ("=TEXT(1462,\"yyyy-mm-dd\")", ""), ("=TEXT(45000,\"yyyy-mm-dd\")", ""),
    ("=DATEVALUE(\"1904-01-01\")", ""), ("=DATEVALUE(\"2024-02-29\")", ""),
    ("=EOMONTH(0,0)", ""), ("=EOMONTH(59,0)", ""),
    ("=YEARFRAC(DATE(1904,1,1),DATE(1904,1,2),1)", ""),
    ("=DAYS(DATE(1904,1,1),DATE(1904,1,2))", ""),
    ("=NETWORKDAYS(DATE(1904,1,1),DATE(1904,1,7))", ""),
    ("=WORKDAY(DATE(1904,1,1),1)", ""),
    ("=EDATE(DATE(1904,2,29),12)", ""),
    ("=DATEDIF(DATE(1904,1,1),DATE(1904,1,2),\"d\")", ""),
    ("=DATE(1900,2,29)", ""), ("=DATE(1900,3,1)", ""),
    ("=YEAR(DATE(1900,3,1))", ""),
]
for i, (formula, setup) in enumerate(date_cases, 1):
    dates.append((f"d1904-{i:03d}", formula, setup, {"date1904": True}))
write("date1904", dates)

locale = []
locale_cases = [
    ('=TEXT(1234.5,"¥#,##0.00")', ""), ('=TEXT(-1234.5,"¥#,##0.00")', ""),
    ('=TEXT(0.125,"0.0%")', ""), ('=TEXT(45000,"yyyy年m月d日")', ""),
    ('=TEXT(45000,"yyyy-mm-dd")', ""), ('=TEXT(1.5,"[h]:mm:ss")', ""),
    ('=TEXT(-1.5,"[h]:mm:ss")', ""), ('=TEXT(0.5,"h:mm AM/PM")', ""),
    ('=NUMBERVALUE("1.234,56",",",".")', ""),
    ('=NUMBERVALUE("1,234.56",".",",")', ""),
    ('=NUMBERVALUE("12,34",",",".")', ""),
    ('=NUMBERVALUE("1 234,56",",",".")', ""),
    ('=NUMBERVALUE("¥1,234.50",".",",")', ""),
    ('=NUMBERVALUE("1.2.3,4",",",".")', ""),
    ('=DATEVALUE("2024年2月29日")', ""), ('=DATEVALUE("2024-02-29")', ""),
    ('=DATEVALUE("2024/02/29")', ""), ('=DATEVALUE("二月 29, 2024")', ""),
    ('=DATEVALUE("29-Feb-2024")', ""), ('=VALUE("1,234.50")', ""),
    ('=VALUE("¥1,234.50")', ""), ('=TEXT(1234.5,"#,##0.00_);[Red](#,##0.00)")', ""),
    ('=TEXT(0.000001,"0.00E+00")', ""), ('=TEXT(1234.5,"00000.00")', ""),
    ('=NUMBERVALUE("1,234,567.89",".",",")', ""),
    ('=NUMBERVALUE("1 234,56",",",".")', ""),
    ('=DATEVALUE("2024年2月30日")', ""), ('=DATEVALUE("2024-02-29 12:34:56")', ""),
    ('=TEXT(45000.5,"yyyy-mm-dd hh:mm:ss")', ""),
]
for i, (formula, setup) in enumerate(locale_cases, 1):
    locale.append((f"loc-{i:03d}", formula, setup, {}))
write("locale_zhcn", locale)

casefold = []
case_cases = [
    '=UPPER("𐐨")', '=LOWER("𐐀")', '=PROPER("𐐨𐐲𐐯")',
    '=UPPER("😀")', '=LOWER("😀")', '=PROPER("😀abc")',
    '=UPPER("a😀b")', '=LOWER("A😀B")', '=LEN("😀")',
    '=UPPER("ß")', '=LOWER("İ")', '=PROPER("ßeta")',
    '=UPPER("ﬃ")', '=LOWER("K")', '=UPPER("ǰ")',
    '=UPPER("𐐨😀𐐀")', '=LOWER("𐐀😀𐐨")',
    '=EXACT(UPPER("𐐨"),"𐐀")', '=EXACT(LOWER("𐐀"),"𐐨")',
    '=CODE("😀")', '=UNICODE("😀")',
]
for i, formula in enumerate(case_cases, 1):
    casefold.append((f"case-{i:03d}", formula, "", {}))
write("nonbmp_case", casefold)
