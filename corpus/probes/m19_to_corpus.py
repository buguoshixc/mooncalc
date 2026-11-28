#!/usr/bin/env python3
"""Convert M19 real-Excel advanced-format probes to corpus records verbatim."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROBES = ROOT / "corpus/probes"
CASES = ROOT / "_build" / "converted"
CASES.mkdir(parents=True, exist_ok=True)


def ascii_upper(s):
    return "".join(chr(ord(c) - 32) if "a" <= c <= "z" else c for c in s)


def norm_addr(addr):
    if "!" not in addr:
        return ascii_upper(addr)
    sheet, cell = addr.rsplit("!", 1)
    if sheet.startswith("'") and sheet.endswith("'"):
        sheet = sheet[1:-1].replace("''", "'")
    return ascii_upper(sheet) + "!" + ascii_upper(cell)


def parse_cell(spec):
    if spec == "blank":
        return None
    if spec.startswith("n:"):
        return float(spec[2:])
    if spec.startswith("t:"):
        return spec[2:]
    if spec.startswith("b:"):
        return bool(int(spec[2:]))
    if spec.startswith("e:"):
        return {"error": spec[2:]}
    if spec.startswith("f:"):
        return {"formula": spec[2:]}
    raise ValueError(spec)


def conv_value(v):
    kind, raw = v["t"], v.get("v")
    if kind == "number":
        return {"type": "number", "value": raw}
    if kind == "text":
        return {"type": "text", "value": raw}
    if kind == "bool":
        return {"type": "bool", "value": bool(raw)}
    if kind == "error":
        return {"type": "error", "value": raw}
    if kind == "blank":
        return {"type": "blank", "value": None}
    raise ValueError(v)


def convert(name):
    records, skipped = [], []
    data = json.loads((PROBES / f"{name}.results.json").read_text(encoding="utf-8-sig"))
    for probe in data:
        pid = probe["id"]
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        grid = {}
        for item in filter(None, probe.get("setup", "").split(";")):
            addr, spec = item.split("=", 1)
            grid[norm_addr(addr)] = parse_cell(spec)
        opts = probe.get("options") or {}
        if opts.get("sheets"):
            grid["sheetOrder"] = [ascii_upper(s) for s in opts["sheets"]]
        if opts.get("date1904"):
            grid["date1904"] = True
        if opts.get("r1c1"):
            grid["referenceStyle"] = "r1c1"
        records.append({
            "id": name + "-" + pid,
            "formula": probe["formula"],
            "grid": grid,
            "expected": conv_value(probe["value"]),
            "tags": ["probe", probe["mode"], "m19"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 M19 probe %s" % pid,
            "anchor": norm_addr(probe["anchor"]),
        })
    (CASES / f"{name}.json").write_text(
        json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                   ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    (CASES / f"{name}.skipped.txt").write_text(
        "".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8",
    )
    print(f"{name}: {len(records)} records, {len(skipped)} skipped")


def main():
    convert("m19_advanced_formats")
    convert("m19_zeros")
    convert("m19_review")
    convert("m19_review2")


if __name__ == "__main__":
    main()
