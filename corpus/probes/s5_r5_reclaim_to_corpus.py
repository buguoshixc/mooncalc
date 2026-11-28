#!/usr/bin/env python3
"""Convert stable 20142 re-probes to answer keys without computing expectations."""
import importlib.util
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = importlib.util.spec_from_file_location("m34_to_corpus", Path(__file__).with_name("m34_to_corpus.py"))
M34 = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(M34)


def main():
    probes = json.loads((ROOT / "corpus/probes/s5_r5_reclaim.results.json").read_text(encoding="utf-8-sig"))
    by_id = {probe["id"]: probe for probe in probes}
    mapping = json.loads((ROOT / "corpus/probes/s5_r5_reclaim_map.json").read_text(encoding="utf-8"))
    records = []
    selected = []
    for item in mapping:
        if not item["clock"]:
            selected.append(item)
    for item in selected:
        probe = by_id[item["probe_id"]]
        if probe.get("entered") is None or "value" not in probe:
            raise ValueError(f"stable key missing: {item['original_id']}")
        grid, setup_arrays = {}, []
        for part in M34.split_setup(probe.get("setup", "")):
            if not part:
                continue
            addr, spec = part.split("=", 1)
            value, setup_array = M34.parse_setup_item(addr, spec)
            if setup_array is not None:
                setup_arrays.append(setup_array)
            elif value is not None:
                grid[M34.norm_addr(addr)] = value
        opts = probe.get("options") or {}
        names = {}
        for entry in opts.get("names", []):
            key = M34.ascii_upper(entry["name"])
            if entry["scope"] != "*":
                key = M34.ascii_upper(entry["scope"]) + "!" + key
            names[key] = entry["ref"]
        if names:
            grid["names"] = names
        if opts.get("sheets"):
            grid["sheetOrder"] = [M34.ascii_upper(sheet) for sheet in opts["sheets"]]
        if opts.get("date1904"):
            grid["date1904"] = True
        if opts.get("r1c1"):
            grid["referenceStyle"] = "r1c1"
        value = probe["value"]
        expected = ({"type": "range", "rows": value["rows"], "cols": value["cols"],
                     "values": [M34.conv_value(cell) for row in value["v"] for cell in row]}
                    if value.get("t") == "array" else M34.conv_value(value))
        case_id = probe["id"]
        tags = ["probe", probe["mode"], "s5", "r5-reclaimed"]
        root_call = re.match(r"^=([A-Za-z_][A-Za-z0-9_.]*)\s*\(", probe["formula"])
        if root_call and root_call.group(1).upper() in {
            "RATE", "IRR", "XIRR", "YIELD", "ODDFYIELD", "CUMIPMT", "CUMPRINC",
        }:
            tags.append(root_call.group(1).lower())
        record = {
            "id": case_id,
            "formula": probe["formula"],
            "grid": grid,
            "expected": expected,
            "tags": tags,
            "source": "excel-desktop",
            "notes": "real Excel 2611 Build 20625 16.0.20625.20142 re-probe " + item["original_id"],
            "anchor": M34.norm_addr(probe["anchor"]),
        }
        if probe["mode"] in {"cse", "dynamic"}:
            rows = value.get("rows", 1) if value.get("t") == "array" else 1
            cols = value.get("cols", 1) if value.get("t") == "array" else 1
            record["array"] = {"kind": probe["mode"], "anchor": M34.norm_addr(probe["anchor"]),
                               "rows": rows, "cols": cols}
            if probe["mode"] == "cse":
                M34.clear_cse_target(grid, M34.norm_addr(probe["anchor"]), rows, cols)
        if setup_arrays:
            record["setupArrays"] = setup_arrays
        records.append(record)
    if len(records) != 135:
        raise ValueError(f"expected 135 reclaimed records, got {len(records)}")
    out = ROOT / "_build/converted/s5_r5_reclaimed.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} reclaimed")


if __name__ == "__main__":
    main()
