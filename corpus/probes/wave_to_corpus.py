#!/usr/bin/env python3
"""Convert a real-Excel M10 wave probe result file to mooncalc-corpus/1.

Usage: python3 corpus/probes/wave_to_corpus.py W1
Expected values are copied from w1.results.json; this script never computes them.
"""
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
EXCLUDED = {
    "w6-stockhistory-001": "non-stationary: environment-dependent #GETTING_DATA online result; w6_clarify.results.json and ADR 0012",
    "w6-image-001": "non-stationary: environment-dependent #BLOCKED! network image result; w6_clarify.results.json and ADR 0012",
    "w6-image-002": "non-stationary: environment-dependent IMAGE alt-text branch conflicts with R4 re-probe; host_offline1.results.json and ADR 0012",
}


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


def split_setup(setup):
    depth = 0
    buf = []
    for ch in setup:
        if ch == "{":
            depth += 1
        elif ch == "}" and depth > 0:
            depth -= 1
        if ch == ";" and depth == 0:
            yield "".join(buf)
            buf = []
        else:
            buf.append(ch)
    if buf:
        yield "".join(buf)


def parse_setup_item(addr, spec):
    if spec.startswith("cse:"):
        m = re.fullmatch(r"([A-Z]+)(\d+)(?::([A-Z]+)(\d+))?", addr)
        if not m:
            raise ValueError("bad cse address: " + addr)
        def col(s):
            n = 0
            for ch in s:
                n = n * 26 + ord(ch) - 64
            return n
        r1, c1 = int(m.group(2)), col(m.group(1))
        r2, c2 = (int(m.group(4)), col(m.group(3))) if m.group(3) else (r1, c1)
        return None, {"kind": "cse", "anchor": norm_addr(m.group(1) + m.group(2)),
                      "formula": spec[4:], "rows": r2 - r1 + 1, "cols": c2 - c1 + 1}
    if spec.startswith("f2:"):
        return None, {"kind": "dynamic", "anchor": norm_addr(addr), "formula": spec[3:],
                      "rows": 0, "cols": 0}
    return parse_cell(spec), None


def add_setup(grid, setup, setup_arrays):
    for part in split_setup(setup):
        if not part:
            continue
        if "=" not in part:
            raise ValueError("bad setup item: " + part)
        addr, spec = part.split("=", 1)
        value, sarr = parse_setup_item(addr, spec)
        if sarr is not None:
            setup_arrays.append(sarr)
        elif value is not None:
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
        x = {"#ERRCODE-2146826237!": "#BLOCKED!", "#ERRCODE-2146826241!": "#GETTING_DATA"}.get(x, x)
        return {"type": "error", "value": x}
    if t == "blank":
        return {"type": "blank", "value": None}
    raise ValueError("bad value: %r" % (v,))


def function_name(probe_id):
    m = re.match(r"^w\d-(.+)-(\d+)$", probe_id)
    if not m:
        raise ValueError("bad wave probe id: " + probe_id)
    return m.group(1).upper()


def main():
    wave = sys.argv[1].lower()
    source = os.path.join(ROOT, "corpus/probes", wave + ".results.json")
    out = os.path.join(ROOT, "corpus/cases", wave + ".json")
    skipped_path = os.path.join(ROOT, "corpus/cases", wave + ".skipped.txt")
    with open(source, encoding="utf-8-sig") as f:
        data = json.load(f)
    records, skipped = [], []
    for r in data:
        pid = r["id"]
        if function_name(pid) == "TINV":
            skipped.append((pid, "invalid historical TINV probe form; valid two-argument alias is collected in tinv.json"))
            continue
        if pid in EXCLUDED:
            skipped.append((pid, EXCLUDED[pid]))
            continue
        if "value" not in r or r.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + r.get("error", "no value")))
            continue
        opts = r.get("options") or {}
        grid = {}
        setup_arrays = []
        add_setup(grid, r.get("setup", ""), setup_arrays)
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
            ext_arrays = []
            add_setup(ext_grid, ext.get("setup", ""), ext_arrays)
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
        name = function_name(pid)
        rec = {
            "id": wave + "-" + pid,
            "formula": r["formula"],
            "grid": grid,
            "expected": {"type": "blank", "value": None},
            "tags": ["probe", r["mode"], wave.lower(), name.lower()],
            "source": "excel-desktop",
            "notes": "real Excel 2611 probe %s; anchor %s" % (pid, r["anchor"]),
            "anchor": norm_addr(r["anchor"]),
        }
        if setup_arrays:
            rec["setupArrays"] = setup_arrays
        val = r["value"]
        if val.get("t") == "array":
            rows, cols = val["rows"], val["cols"]
            rec["expected"] = {
                "type": "range", "rows": rows, "cols": cols,
                "values": [conv_val(c) for row in val["v"] for c in row],
            }
            rec["array"] = {
                "kind": "cse" if r["mode"] == "cse" else "dynamic",
                "anchor": norm_addr(r["anchor"]), "rows": rows, "cols": cols,
            }
            rec["tags"].append("array")
        else:
            rec["expected"] = conv_val(val)
            if r["mode"] != "normal":
                rec["array"] = {"kind": r["mode"], "anchor": norm_addr(r["anchor"]), "rows": 1, "cols": 1}
        records.append(rec)
    with open(out, "w", encoding="utf-8") as f:
        json.dump({"schema": "mooncalc-corpus/1", "records": records}, f,
                  ensure_ascii=False, separators=(",", ":"))
    with open(skipped_path, "w", encoding="utf-8") as f:
        for pid, reason in skipped:
            f.write(pid + "\t" + reason + "\n")
    print("wrote", out, "records", len(records), "skipped", len(skipped))


if __name__ == "__main__":
    main()
