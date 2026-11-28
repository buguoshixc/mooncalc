#!/usr/bin/env python3
"""Convert real-Excel M11 reference probe results to mooncalc-corpus/1.

Expected values are copied verbatim from m11.results.json. Options describe
host-side grid contracts (sheet order, scoped names, R1C1, external books).
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCE = os.path.join(ROOT, "corpus/probes/m11.results.json")
OUT = os.path.join(ROOT, "_build/converted/m11.json")
SKIPPED = os.path.join(ROOT, "_build/converted/m11.skipped.txt")
os.makedirs(os.path.dirname(OUT), exist_ok=True)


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
    raise ValueError("bad cell spec: " + spec)


def add_setup(grid, setup, include_blank=False):
    for part in setup.split(";"):
        if not part:
            continue
        if "=" not in part:
            raise ValueError("bad setup item: " + part)
        addr, spec = part.split("=", 1)
        value = parse_cell(spec)
        if value is not None or include_blank:
            grid[norm_addr(addr)] = value


def conv_val(v):
    t, x = v.get("t"), v.get("v")
    if t == "number":
        return {"type": "number", "value": x}
    if t == "text":
        return {"type": "text", "value": x}
    if t == "bool":
        return {"type": "bool", "value": bool(x)}
    if t == "error":
        return {"type": "error", "value": x}
    if t == "blank":
        return {"type": "blank", "value": None}
    raise ValueError("bad value: %r" % (v,))


def family(pid):
    return {"td": "3d", "sn": "scoped-name", "oa": "omitted-arg",
            "r1": "r1c1", "ex": "external"}[pid[:2]]


def main():
    with open(SOURCE, encoding="utf-8-sig") as f:
        data = json.load(f)
    records, skipped = [], []
    for r in data:
        pid = r["id"]
        if "value" not in r or r.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + r.get("error", "no value")))
            continue
        opts = r.get("options") or {}
        grid = {}
        add_setup(grid, r.get("setup", ""))
        names = {}
        for entry in opts.get("names", []):
            scope = entry["scope"]
            key = ascii_upper(entry["name"])
            if scope != "*":
                key = ascii_upper(scope) + "!" + key
            names[key] = entry["ref"]
        for ext in opts.get("external", []):
            prefix = "[" + ascii_upper(ext["file"]) + "]"
            ext_grid = {}
            add_setup(ext_grid, ext.get("setup", ""), include_blank=True)
            for addr, value in ext_grid.items():
                grid[prefix + "DATA!" + addr] = value
        if names:
            grid["names"] = names
        if opts.get("sheets"):
            grid["sheetOrder"] = [ascii_upper(s) for s in opts["sheets"]]
        if opts.get("date1904"):
            grid["date1904"] = True
        if opts.get("r1c1"):
            grid["referenceStyle"] = "r1c1"
        rec = {
            "id": "m11-" + pid,
            "formula": r["formula"],
            "grid": grid,
            "expected": conv_val(r["value"]),
            "tags": ["probe", r["mode"], family(pid)],
            "source": "excel-desktop",
            "notes": "real Excel 2611 probe %s; anchor %s" % (pid, r["anchor"]),
            "anchor": norm_addr(r["anchor"]),
        }
        records.append(rec)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"schema": "mooncalc-corpus/1", "records": records}, f,
                  ensure_ascii=False, separators=(",", ":"))
    with open(SKIPPED, "w", encoding="utf-8") as f:
        for pid, reason in skipped:
            f.write(pid + "\t" + reason + "\n")
    print("wrote", OUT, "records", len(records), "skipped", len(skipped))


if __name__ == "__main__":
    main()
