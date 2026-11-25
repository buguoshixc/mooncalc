#!/usr/bin/env python3
"""Generate R3/R4 host-offline and injectable-function probe specifications."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROBES = ROOT / "corpus/probes"
HEADER = "# Columns: id<TAB>anchor<TAB>mode<TAB>rows<TAB>cols<TAB>formula<TAB>setup<TAB>options-json"


def write(name, cases):
    lines = [f"# {name} against Excel 2024 / 2611.", HEADER]
    for pid, mode, formula, setup, options in cases:
        lines.append("\t".join((pid, "J1", mode, "1", "1", formula, setup, options)))
    (PROBES / f"{name}.tsv").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{name}: {len(cases)} probes")


evaluate = []
for i, formula in enumerate((
    '=CALL("MoonCalcMissingAddin","MissingProcedure",1)',
    '=CALL("x","y")',
    '=CALL("","MissingProcedure",1)',
    '=CALL("x","y",1/0)',
    '=CALL("x","y",TRUE)',
    '=REGISTER.ID("MoonCalc.MissingAddin")',
    '=REGISTER.ID("")',
    '=REGISTER.ID("Not.A.Registered.ProgID")',
    '=REGISTER.ID(1/0)',
    '=REGISTER.ID(1)',
    '=CUBEMEMBERPROPERTY(CUBEMEMBER("SalesModel","[Product].[Category].[All Products]"),"Name")',
    '=CUBEMEMBERPROPERTY(CUBEMEMBER("SalesModel","[Measures].[Revenue]"),"Caption")',
    '=CUBEMEMBERPROPERTY("member","Name")',
    '=CUBEMEMBERPROPERTY(#N/A,"Name")',
    '=CUBEMEMBERPROPERTY(CUBEMEMBER("SalesModel","[Product].[Category].[All Products]"),1/0)',
), 1):
    family = "call" if i <= 5 else "register" if i <= 10 else "cubeprop"
    evaluate.append((f"ho-{family}-{i:03d}", "evaluate", formula, "", "{}"))

normal = []
normal_cases = (
    ("cubekpi", '=CUBEKPIMEMBER("SalesModel","[Measures].[Revenue]","KPI Value")'),
    ("cubekpi", '=CUBEKPIMEMBER("","[Measures].[Revenue KPI]","KPI Value")'),
    ("cubemember", '=CUBEMEMBER("SalesModel","[Product].[Category].[All Products]")'),
    ("cubemember", '=CUBEMEMBER("","[Measures].[Revenue]")'),
    ("cuberanked", '=CUBERANKEDMEMBER("SalesModel","[Product].[Category].Members",1)'),
    ("cuberanked", '=CUBERANKEDMEMBER("SalesModel","[Product].[Category].Members",0)'),
    ("cubeset", '=CUBESET("SalesModel","[Product].[Category].Members")'),
    ("cubeset", '=CUBESET("SalesModel","{[Measures].[Revenue],[Measures].[Cost]}","Measures")'),
    ("cubesetcount", '=CUBESETCOUNT(CUBESET("SalesModel","[Product].[Category].Members"))'),
    ("cubesetcount", '=CUBESETCOUNT("Not a cube set")'),
    ("cubevalue", '=CUBEVALUE("SalesModel","[Measures].[Revenue]")'),
    ("cubevalue", '=CUBEVALUE("","[Measures].[Revenue]")'),
    ("rtd", '=RTD("MoonCalc.MissingRTD","Server1","Price")'),
    ("rtd", '=RTD("Not.A.Registered.ProgID","Server1","Price","USD")'),
    ("image", '=IMAGE("https://example.invalid/w6.png")'),
    ("image", '=IMAGE("https://example.invalid/w6.png","Offline image")'),
    ("image", '=IMAGE("","Missing image")'),
    ("stock", '=STOCKHISTORY("MSFT",DATE(2024,1,2),DATE(2024,1,5))'),
    ("stock", '=STOCKHISTORY("MSFT",DATE(2024,1,2),DATE(2024,1,5),0,1,"Date,Close,Volume")'),
    ("stock", '=STOCKHISTORY("MSFT",DATE(2024,1,2),DATE(2024,1,5),3)'),
)
counts = {}
for family, formula in normal_cases:
    counts[family] = counts.get(family, 0) + 1
    normal.append((f"ho-{family}-{counts[family]:03d}", "normal", formula, "", "{}"))
write("host_offline", evaluate + normal)

web = []
web_cases = (
    '=WEBSERVICE("https://example.invalid/w6.xml")',
    '=WEBSERVICE("not a url")',
    '=WEBSERVICE("")',
    '=WEBSERVICE(1)',
    '=WEBSERVICE(TRUE)',
    '=WEBSERVICE(A1)',
    '=WEBSERVICE(1/0)',
    '=WEBSERVICE("http://example.invalid/data")',
    '=WEBSERVICE("ftp://example.invalid/data")',
    '=WEBSERVICE("file:///C:/missing.xml")',
    '=WEBSERVICE("   ")',
    '=WEBSERVICE("https://example.invalid/月相.xml")',
    '=WEBSERVICE("#A1")',
    '=WEBSERVICE("https://example.invalid/data?q=1&x=2")',
    '=WEBSERVICE(A2)',
    '=WEBSERVICE("HTTPS://EXAMPLE.INVALID/DATA")',
    '=WEBSERVICE("https://example.invalid/data","extra")',
    '=WEBSERVICE()',
)
for i, formula in enumerate(web_cases, 1):
    setup = "A1=blank" if i == 6 else "A2=t:not a url" if i == 15 else ""
    web.append((f"ws-{i:03d}", "normal", formula, setup, "{}"))
write("webservice_offline", web)

pivot = []
pivot_cases = (
    ('=GETPIVOTDATA("Sales",$A$1)', ""),
    ('=GETPIVOTDATA("Sum of Sales",$A$3,"Region","East")', "A1=t:Region;A2=t:East;A3=t:Sum of Sales;B3=n:100"),
    ('=GETPIVOTDATA("Revenue",$A$1,"Year",2024,"Month","Jan")', "A1=t:Year;A2=n:2024"),
    ('=GETPIVOTDATA("Sales",A1)', "A1=n:1"),
    ('=GETPIVOTDATA("Sales",A1,"Region","East")', "A1=blank"),
    ('=GETPIVOTDATA("Sales",A1,"Missing","x")', "A1=n:1"),
    ('=GETPIVOTDATA(1,A1)', "A1=n:1"),
    ('=GETPIVOTDATA(TRUE,A1)', "A1=n:1"),
    ('=GETPIVOTDATA("",A1)', "A1=n:1"),
    ('=GETPIVOTDATA("Sales",1/0)', ""),
    ('=GETPIVOTDATA("Sales",$A$1,"Region",1/0)', "A1=n:1"),
    ('=GETPIVOTDATA("Sales",$A$1,"Region","EAST")', "A1=t:Region"),
    ('=GETPIVOTDATA("Sales",$A$1,"Region","East","Product","Apple")', "A1=t:Region"),
    ('=GETPIVOTDATA("Sum of Sales",$A$1,"Region","East","Product","Apple")', "A1=t:Sum of Sales"),
    ('=GETPIVOTDATA("Sales",$A$1,"Region")', "A1=t:Region"),
    ('=GETPIVOTDATA("Sales",$A$1,"Region","East","Product")', "A1=t:Region"),
    ('=GETPIVOTDATA("Sales",$A$1,"Region","East","Product","Apple","Extra",1)', "A1=t:Region"),
    ('=GETPIVOTDATA()', ""),
)
for i, (formula, setup) in enumerate(pivot_cases, 1):
    pivot.append((f"gp-{i:03d}", "normal", formula, setup, "{}"))
write("getpivotdata_offline", pivot)
