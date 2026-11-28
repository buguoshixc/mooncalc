#!/usr/bin/env python3
"""Copy R3/R4 real-Excel host-offline answers into corpus schema."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROBES = ROOT / "corpus/probes"
CASES = ROOT / "_build" / "converted"
CASES.mkdir(parents=True, exist_ok=True)
EXCLUDED = {
    "ho-image-001": "non-stationary: environment-dependent #BLOCKED! network image result; host_offline1.results.json, host_offline2.results.json and ADR 0012; stable offline IMAGE keys retained",
    "ho-image-002": "non-stationary: alt-text network image branch conflicts with the frozen W6 sentinel; host_offline1.results.json, host_offline2.results.json and ADR 0012",
    "ho-stock-001": "non-stationary: environment-dependent #GETTING_DATA online market result; host_offline1.results.json, host_offline2.results.json and ADR 0012; stable offline STOCKHISTORY keys retained",
}
FAMILIES = {
    "call": "CALL", "register": "REGISTER.ID", "cubeprop": "CUBEMEMBERPROPERTY",
    "cubekpi": "CUBEKPIMEMBER", "cubemember": "CUBEMEMBER",
    "cuberanked": "CUBERANKEDMEMBER", "cubeset": "CUBESET",
    "cubesetcount": "CUBESETCOUNT", "cubevalue": "CUBEVALUE", "rtd": "RTD",
    "image": "IMAGE", "stock": "STOCKHISTORY", "ws": "WEBSERVICE", "gp": "GETPIVOTDATA",
}


def conv_val(value):
    kind = value["t"]
    raw = value.get("v")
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
    raise ValueError(f"bad value: {value!r}")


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
    raise ValueError(f"bad setup cell: {spec!r}")


def convert(source_name, out_name, tag, stability=False):
    records, skipped = [], []
    source = PROBES / f"{source_name}.results.json"
    for probe in json.loads(source.read_text(encoding="utf-8-sig")):
        pid = probe["id"]
        if pid in EXCLUDED:
            skipped.append((pid, EXCLUDED[pid]))
            continue
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        grid = {}
        for item in filter(None, probe.get("setup", "").split(";")):
            addr, spec = item.split("=", 1)
            grid[addr.upper()] = parse_cell(spec)
        parts = pid.split("-")
        family_key = parts[1] if parts[0] == "ho" else parts[0]
        family = FAMILIES[family_key].lower()
        note = f"real Excel 2611 {source_name}; anchor {probe['anchor']}"
        if stability:
            note += "; identical across three serial COM runs"
        records.append({
            "id": f"{tag}-{pid}",
            "formula": probe["formula"],
            "grid": grid,
            "expected": conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], tag, family],
            "source": "excel-desktop",
            "notes": note,
            "anchor": probe["anchor"].upper(),
        })
    out = CASES / f"{out_name}.json"
    out.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n",
                   encoding="utf-8")
    skipped_path = CASES / f"{out_name}.skipped.txt"
    skipped_path.write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"{out_name}: {len(records)} records, {len(skipped)} skipped")


def main():
    convert("host_offline1", "host-offline", "host", stability=True)
    convert("webservice_offline", "webservice", "webservice")
    convert("getpivotdata_offline", "getpivotdata", "getpivotdata")


if __name__ == "__main__":
    main()
