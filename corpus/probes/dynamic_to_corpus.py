#!/usr/bin/env python3
"""Convert real-Excel M12 probe results to mooncalc-corpus/1.

Exact values are copied from dynamic.results.json. RANDARRAY successes use
explicit property assertions instead of exact random values; this script never
computes an expected value.
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SOURCE = os.path.join(ROOT, "corpus/probes/dynamic.results.json")
OUT = os.path.join(ROOT, "corpus/cases/dynamic.json")
SKIPPED = os.path.join(ROOT, "corpus/cases/dynamic.skipped.txt")

SETUP_SPLIT = re.compile(r";(?=[A-Z]+\d+(?::[A-Z]+\d+)?=)")
ADDR_RE = re.compile(r"^([A-Z]+)(\d+)(?::([A-Z]+)(\d+))?$")
EXCLUDED = {
    "so009": "Formula2 inline array constant returned its input unchanged; non-stable COM probe artifact",
    "un007": "Formula2 inline array constant returned its input unchanged; non-stable COM probe artifact",
    "un008": "Formula2 inline array constant returned its input unchanged; non-stable COM probe artifact",
    "un011": "Formula2 inline array constant returned its input unchanged; non-stable COM probe artifact",
    "un013": "Formula2 inline array constant returned its input unchanged; non-stable COM probe artifact",
    "ro015": "TRANSPOSE normal-mode implicit intersection is deferred to M10 W5",
    "co014": "TRANSPOSE normal-mode implicit intersection is deferred to M10 W5",
}

# min/max are inclusive for whole-number RANDARRAY and min-inclusive/max-exclusive
# otherwise. mean/min_unique are additional distribution guards for the 100-cell probe.
RANDOM_PROPERTIES = {
    "ra001": (0.0, 1.0, False, False, None, None, 0),
    "ra002": (0.0, 1.0, False, False, None, None, 0),
    "ra003": (1.0, 10.0, True, True, None, None, 0),
    "ra004": (1.0, 9.0, True, True, None, None, 0),
    "ra008": (1.9, 5.9, False, False, None, None, 0),
    "ra009": (1.0, 10.0, False, False, None, None, 0),
    "ra010": (0.0, 1.0, False, False, 0.4, 0.6, 90),
    "ra011": (0.0, 1.0, False, False, None, None, 0),
    "ra013": (1.0, 1.0, True, True, None, None, 0),
    "ra017": (1.0, 10.0, True, True, None, None, 0),
    "ra019": (0.0, 1.0, False, False, None, None, 0),
    "ra020": (-5.0, -1.0, True, True, None, None, 0),
    "ra021": (0.0, 1.0, True, True, None, None, 0),
    "ra022": (-2.5, 2.5, False, False, None, None, 0),
}


def col_num(letters):
    n = 0
    for ch in letters:
        n = n * 26 + ord(ch) - ord("A") + 1
    return n


def range_shape(addr):
    m = ADDR_RE.match(addr)
    if not m:
        raise ValueError("bad range address: " + addr)
    r1, c1 = int(m.group(2)), col_num(m.group(1))
    r2 = int(m.group(4)) if m.group(3) else r1
    c2 = col_num(m.group(3)) if m.group(3) else c1
    return addr.split(":")[0], r2 - r1 + 1, c2 - c1 + 1


def parse_setup_item(addr, spec):
    if spec.startswith("cse:"):
        anchor, rows, cols = range_shape(addr)
        return None, {"kind": "cse", "anchor": anchor, "formula": spec[4:],
                      "rows": rows, "cols": cols}
    if spec.startswith("f2:"):
        return None, {"kind": "dynamic", "anchor": addr, "formula": spec[3:],
                      "rows": 0, "cols": 0}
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
    raise ValueError("bad cell spec: " + spec)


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


def family(probe_id):
    return {
        "fl": "filter", "so": "sort", "sb": "sortby", "un": "unique",
        "ra": "randarray", "ro": "rows", "co": "columns",
    }[probe_id[:2]]


def main():
    with open(SOURCE, encoding="utf-8-sig") as f:
        data = json.load(f)
    records, skipped = [], []
    for r in data:
        pid = r["id"]
        if pid in EXCLUDED:
            skipped.append((pid, EXCLUDED[pid]))
            continue
        if "value" not in r or r.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + r.get("error", "no value")))
            continue
        grid, setup_arrays = {}, []
        for part in SETUP_SPLIT.split(r.get("setup", "")):
            if not part:
                continue
            if "=" not in part:
                raise ValueError("bad setup in " + pid)
            addr, spec = part.split("=", 1)
            val, sarr = parse_setup_item(addr, spec)
            if sarr is not None:
                setup_arrays.append(sarr)
            elif val is not None:
                grid[addr] = val
        val = r["value"]
        prop = RANDOM_PROPERTIES.get(pid)
        rec = {
            "id": "dyn-" + pid,
            "formula": r["formula"],
            "grid": grid,
            "expected": {"type": "blank", "value": None},
            "tags": ["probe", r["mode"], family(pid)],
            "source": "excel-desktop",
            "notes": "real Excel 2611 probe %s; anchor %s" % (pid, r["anchor"]),
        }
        if prop:
            lo, hi, inclusive, integer, mean_lo, mean_hi, min_unique = prop
            rec["property"] = {
                "kind": "random-range", "min": lo, "max": hi,
                "max_inclusive": inclusive, "integer": integer,
                "mean_min": mean_lo, "mean_max": mean_hi,
                "min_unique": min_unique,
            }
            rec["tags"].append("random-property")
        if setup_arrays:
            rec["setupArrays"] = setup_arrays
        if val.get("t") == "array":
            rows, cols = val["rows"], val["cols"]
            if not prop:
                rec["expected"] = {
                    "type": "range", "rows": rows, "cols": cols,
                    "values": [conv_val(c) for row in val["v"] for c in row],
                }
            rec["array"] = {
                "kind": "cse" if r["mode"] == "cse" else "dynamic",
                "anchor": r["anchor"], "rows": rows, "cols": cols,
            }
            rec["tags"].append("array")
        else:
            if not prop:
                rec["expected"] = conv_val(val)
            if r["mode"] != "normal":
                rec["array"] = {"kind": r["mode"], "anchor": r["anchor"], "rows": 1, "cols": 1}
            else:
                rec["anchor"] = r["anchor"]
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
