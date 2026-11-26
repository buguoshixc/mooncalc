#!/usr/bin/env python3
"""Convert M34 real-Excel LAMBDA-family probes to corpus records verbatim."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROBES = ROOT / "corpus/probes"
CASES = ROOT / "corpus/cases"
EXCLUDED = {
    "m34-075": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing",
    "m34-review-007": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing",
    "m34-review-008": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing",
    "m34-review-009": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing",
    "m34-review-010": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing",
    "m34-review-011": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing",
    **{
        f"m34-map-{i:03d}": "Excel 2611 MAP mixed 2-D/column vectorization uses shape-dependent flattened indexing"
        for i in [8, 9, 10, 11, 12, 13, 18, 19, 20, 21, 22, 23, 30, 31, 32]
    },
    **{
        f"m34-map-{i:03d}": "recursion exceeds the engine's 512-call native stack guard; Excel result retained in probe evidence"
        for i in [1, 2, 3, 4, 5]
    },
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


def split_setup(text):
    parts, buf, depth = [], [], 0
    for ch in text:
        if ch == "{":
            depth += 1
        elif ch == "}" and depth:
            depth -= 1
        if ch == ";" and depth == 0:
            parts.append("".join(buf))
            buf = []
        else:
            buf.append(ch)
    parts.append("".join(buf))
    return parts


def col_num(letters):
    n = 0
    for ch in letters:
        n = n * 26 + ord(ch) - ord("A") + 1
    return n


def range_shape(addr):
    sheet, sep, cells = addr.rpartition("!")
    if not sep:
        sheet, cells = "", addr
    m = re.fullmatch(r"([A-Z]+)(\d+)(?::([A-Z]+)(\d+))?", cells.upper())
    if not m:
        raise ValueError("bad range address: " + addr)
    r1, c1 = int(m.group(2)), col_num(m.group(1))
    r2 = int(m.group(4)) if m.group(3) else r1
    c2 = col_num(m.group(3)) if m.group(3) else c1
    anchor = (sheet + "!" if sheet else "") + m.group(1) + m.group(2)
    return norm_addr(anchor), r2 - r1 + 1, c2 - c1 + 1


def col_letters(n):
    out = ""
    while n:
        n, r = divmod(n - 1, 26)
        out = chr(ord("A") + r) + out
    return out


def clear_cse_target(grid, anchor, rows, cols):
    sheet, sep, cell = anchor.rpartition("!")
    if not sep:
        sheet, cell = "", anchor
    m = re.fullmatch(r"([A-Z]+)(\d+)", cell.upper())
    if not m:
        raise ValueError("bad CSE anchor: " + anchor)
    c0, r0 = col_num(m.group(1)), int(m.group(2))
    for dr in range(rows):
        for dc in range(cols):
            key = (sheet + "!" if sheet else "") + col_letters(c0 + dc) + str(r0 + dr)
            grid.pop(key, None)


def parse_setup_item(addr, spec):
    if spec.startswith("cse:"):
        anchor, rows, cols = range_shape(addr)
        return None, {"kind": "cse", "anchor": anchor, "formula": spec[4:],
                      "rows": rows, "cols": cols}
    if spec.startswith("f2:"):
        if ":" in addr:
            raise ValueError("dynamic setup anchor must be one cell: " + addr)
        return None, {"kind": "dynamic", "anchor": norm_addr(addr),
                      "formula": spec[3:], "rows": 0, "cols": 0}
    return parse_cell(spec), None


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
        if pid in EXCLUDED:
            skipped.append((pid, EXCLUDED[pid]))
            continue
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        grid, setup_arrays = {}, []
        for item in filter(None, split_setup(probe.get("setup", ""))):
            addr, spec = item.split("=", 1)
            value, setup_array = parse_setup_item(addr, spec)
            if setup_array is not None:
                setup_arrays.append(setup_array)
            elif value is not None:
                grid[norm_addr(addr)] = value
        opts = probe.get("options") or {}
        names = {}
        for entry in opts.get("names", []):
            key = ascii_upper(entry["name"])
            if entry["scope"] != "*":
                key = ascii_upper(entry["scope"]) + "!" + key
            names[key] = entry["ref"]
        if names:
            grid["names"] = names
        if opts.get("sheets"):
            grid["sheetOrder"] = [ascii_upper(s) for s in opts["sheets"]]
        if opts.get("date1904"):
            grid["date1904"] = True
        if opts.get("r1c1"):
            grid["referenceStyle"] = "r1c1"
        value = probe["value"]
        tags = ["probe", probe["mode"], "m34", "lambda"]
        record = {
            "id": name + "-" + pid,
            "formula": probe["formula"],
            "grid": grid,
            "expected": conv_value(value) if value.get("t") != "array" else {"type": "blank", "value": None},
            "tags": tags,
            "source": "excel-desktop",
            "notes": "real Excel 2611 M34 probe %s" % pid,
            "anchor": norm_addr(probe["anchor"]),
        }
        if value.get("t") == "array":
            record["expected"] = {
                "type": "range", "rows": value["rows"], "cols": value["cols"],
                "values": [conv_value(c) for row in value["v"] for c in row],
            }
        if probe["mode"] in ("cse", "dynamic"):
            rows = value.get("rows", 1) if value.get("t") == "array" else 1
            cols = value.get("cols", 1) if value.get("t") == "array" else 1
            record["array"] = {
                "kind": probe["mode"], "anchor": norm_addr(probe["anchor"]),
                "rows": rows, "cols": cols,
            }
            tags.append("array")
            if probe["mode"] == "cse":
                clear_cse_target(grid, norm_addr(probe["anchor"]), rows, cols)
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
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
    convert("m34_lambda_diff")
    convert("m34_lambda_review")
    convert("m34_map_shapes")


if __name__ == "__main__":
    main()
