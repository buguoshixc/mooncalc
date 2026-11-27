#!/usr/bin/env python3
"""Build corpus/cases/arrays.json from real-Excel probe results.

The expected values are copied verbatim from arrays.results.json (produced by
run_probes.ps1 against desktop Excel); this script never computes an expected value.
Usage: python3 corpus/probes/arrays_to_corpus.py
"""
import json, os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
# (result file, record-id prefix, extra tags)
SOURCES = [
    (os.path.join(ROOT, "corpus/probes/arrays.results.json"), "probe-", []),
    (os.path.join(ROOT, "corpus/probes/spill_ref.results.json"), "spill-", ["spillref"]),
]
OUT = os.path.join(ROOT, "corpus/cases/arrays.json")

# Entry-level rejects (Excel 1004) and two probes outside the authoritative batch:
# p014/p015: Excel treats `SUM (` as #NAME?; the engine intentionally accepts it
#           as a function call (user requirement), documented as a divergence.
# p126: dynamic INDEX(A1:C3,0,0) written into C3 overwrites the anchor; Excel's
#       cached value is a circular 0, while the probe is not a stable semantic.
EXCLUDED = {
    "p014": "documented-divergence: Excel treats SUM ( as #NAME?; documented in PROVENANCE.md",
    "p015": "documented-divergence: Excel treats SUM  ( as #NAME?; documented in PROVENANCE.md",
    "p126": "non-stationary: dynamic INDEX overwrites its anchor; PROVENANCE.md",
    "s12": "covered-elsewhere: ROWS(D4#) is covered by dynamic.json ro002/ro014; PROVENANCE.md",
    "s21": "covered-elsewhere: ROWS(D4#) is covered by dynamic.json ro002/ro014; PROVENANCE.md",
}
# SEQUENCE 已实现，其答案键由 sequence_to_corpus.py 独立生成（arrays.json 冻结）。
UNSUPPORTED = re.compile(r"\b(OFFSET|INDIRECT)\s*\(", re.I)
SETUP_SPLIT = re.compile(r";(?=[A-Z]+\d+(?::[A-Z]+\d+)?=)")
ADDR_RE = re.compile(r"^([A-Z]+)(\d+)(?::([A-Z]+)(\d+))?$")

def col_num(letters):
    n = 0
    for ch in letters:
        n = n * 26 + (ord(ch) - ord("A") + 1)
    return n

def range_shape(addr):
    """`D4:D6` -> ("D4", 3, 1); `D4` -> ("D4", 1, 1)."""
    m = ADDR_RE.match(addr)
    if not m:
        raise ValueError("bad range address: " + addr)
    r1, c1 = int(m.group(2)), col_num(m.group(1))
    r2 = int(m.group(4)) if m.group(3) else r1
    c2 = col_num(m.group(3)) if m.group(3) else c1
    return addr.split(":")[0], r2 - r1 + 1, c2 - c1 + 1

def parse_setup_item(addr, spec, spill):
    """spill batches express array-anchor setup (`cse:` / `f2:`)."""
    if spill and spec.startswith("cse:"):
        anchor, rows, cols = range_shape(addr)
        return None, {"kind": "cse", "anchor": anchor, "formula": spec[4:],
                      "rows": rows, "cols": cols}
    if spill and spec.startswith("f2:"):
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
    if spec.startswith("f2:"):
        return {"formula": spec[3:]}
    if spec.startswith("f:"):
        return {"formula": spec[2:]}
    raise ValueError("bad cell spec: " + spec)

def conv_val(v):
    t, x = v.get("t"), v.get("v")
    if t == "number": return {"type": "number", "value": x}
    if t == "text": return {"type": "text", "value": x}
    if t == "bool": return {"type": "bool", "value": bool(x)}
    if t == "error": return {"type": "error", "value": x}
    if t == "blank": return {"type": "blank", "value": None}
    raise ValueError("bad value: %r" % (v,))

def main():
    records, seen, skipped = [], set(), []
    for path, prefix, extra_tags in SOURCES:
        spill = "spill_ref" in path
        with open(path, encoding="utf-8-sig") as f:
            data = json.load(f)
        for r in data:
            rid = r["id"]
            if rid in EXCLUDED:
                skipped.append((rid, EXCLUDED[rid]))
                continue
            if "value" not in r or r.get("entered") is None:
                skipped.append((rid, "excel-rejected: " + r.get("error", "no value")))
                continue
            if UNSUPPORTED.search(r["formula"]):
                skipped.append((rid, "documented-divergence: OFFSET/INDIRECT public gap; arrays.results.json and PROVENANCE.md"))
                continue
            grid, setup_arrays, ok = {}, [], True
            for part in SETUP_SPLIT.split(r.get("setup", "")):
                if not part:
                    continue
                if "=" not in part:
                    ok = False
                    break
                addr, spec = part.split("=", 1)
                try:
                    val, sarr = parse_setup_item(addr, spec, spill)
                except ValueError:
                    ok = False
                    break
                if sarr is not None:
                    setup_arrays.append(sarr)
                    continue
                if isinstance(val, dict) and "formula" in val and UNSUPPORTED.search(val["formula"]):
                    ok = False
                    break
                if val is not None:
                    grid[addr] = val
            if not ok:
                raise ValueError("bad setup in " + rid)
            val = r["value"]
            rec = {
                "id": prefix + rid,
                "formula": r["formula"],
                "grid": grid,
                "expected": conv_val(val) if val.get("t") != "array" else None,
                "tags": ["probe", r["mode"]] + extra_tags,
                "source": "excel-desktop",
                "notes": "real Excel probe %s; anchor %s" % (rid, r["anchor"]),
            }
            if setup_arrays:
                rec["setupArrays"] = setup_arrays
            if val.get("t") == "array":
                rows, cols = val["rows"], val["cols"]
                rec["expected"] = {
                    "type": "range", "rows": rows, "cols": cols,
                    "values": [conv_val(c) for row in val["v"] for c in row],
                }
                rec["array"] = {
                    "kind": "cse" if r["mode"] == "cse" else "dynamic",
                    "anchor": r["anchor"], "rows": rows, "cols": cols,
                }
                rec["tags"].append("array")
            elif r["mode"] != "normal":
                rec["array"] = {"kind": r["mode"], "anchor": r["anchor"], "rows": 1, "cols": 1}
            else:
                rec["anchor"] = r["anchor"]
            if r["mode"] in ("cse", "dynamic"):
                rec["tags"].append("array")
            if " B" in r["formula"] and " " in r["formula"]:
                rec["tags"].append("intersection")
            if r["formula"].startswith("=SUM(") and "(" in r["formula"]:
                rec["tags"].append("aggregate")
            if rid not in seen:
                seen.add(rid)
                records.append(rec)
            else:
                skipped.append((rid, "duplicate-id: repeated probe id; first record retained"))
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"schema": "mooncalc-corpus/1", "records": records}, f, ensure_ascii=False, separators=(",", ":"))
    skipped_out = OUT.removesuffix(".json") + ".skipped.txt"
    with open(skipped_out, "w", encoding="utf-8") as f:
        f.write("".join(f"{pid}\t{reason}\n" for pid, reason in skipped))
    print("wrote", OUT, "records", len(records), "skipped", len(skipped))

if __name__ == "__main__":
    main()
