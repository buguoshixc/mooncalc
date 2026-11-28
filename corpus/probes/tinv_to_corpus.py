#!/usr/bin/env python3
"""Copy real-Excel TINV probe answers into mooncalc-corpus/1."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "corpus/probes/tinv.results.json"
CLARIFY = ROOT / "corpus/probes/tinv_clarify.results.json"
OUT = ROOT / "_build/converted/tinv.json"
SKIPPED = ROOT / "_build/converted/tinv.skipped.txt"
OUT.parent.mkdir(parents=True, exist_ok=True)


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


def main():
    probes = json.loads(SOURCE.read_text(encoding="utf-8-sig"))
    probes += json.loads(CLARIFY.read_text(encoding="utf-8-sig"))
    records, skipped = [], []
    for probe in probes:
        pid = probe["id"]
        if "value" not in probe or probe.get("entered") is None:
            skipped.append((pid, "excel-rejected: " + probe.get("error", "no value")))
            continue
        grid = {}
        for item in filter(None, probe.get("setup", "").split(";")):
            addr, spec = item.split("=", 1)
            if spec == "blank":
                grid[addr.upper()] = None
            elif spec.startswith("n:"):
                grid[addr.upper()] = float(spec[2:])
            elif spec.startswith("t:"):
                grid[addr.upper()] = spec[2:]
            elif spec.startswith("b:"):
                grid[addr.upper()] = bool(int(spec[2:]))
            elif spec.startswith("e:"):
                grid[addr.upper()] = {"error": spec[2:]}
            else:
                raise ValueError(f"bad setup cell: {spec!r}")
        records.append({
            "id": pid,
            "formula": probe["formula"],
            "grid": grid,
            "expected": conv_val(probe["value"]),
            "tags": ["probe", probe["mode"], "tinv"],
            "source": "excel-desktop",
            "notes": "real Excel 2611 two-argument TINV audit; anchor " + probe["anchor"],
            "anchor": probe["anchor"].upper(),
        })
    OUT.write_text(json.dumps({"schema": "mooncalc-corpus/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n",
                   encoding="utf-8")
    SKIPPED.write_text("".join(f"{pid}\t{reason}\n" for pid, reason in skipped), encoding="utf-8")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(records)} records, {len(skipped)} skipped")


if __name__ == "__main__":
    main()
