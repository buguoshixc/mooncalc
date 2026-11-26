#!/usr/bin/env python3
"""Generate MoonBit locale-name tables from authoritative M18 Excel probe results."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "corpus/probes/m22_locale_names.results.json"
OUTPUT = ROOT / "src/engine/locale_names_extra.mbt"
LOCALES = {
    "ro": 0x418, "hu": 0x40E, "sk": 0x41B, "sl": 0x424,
    "hr": 0x41A, "bg": 0x402, "et": 0x425, "lv": 0x426,
    "lt": 0x427, "vi": 0x42A, "ms": 0x43E, "zh-tw": 0x404,
    "es-mx": 0x80A, "pt-pt": 0x417, "sr-cyrl": 0x0C1A, "ka": 0x437,
}


def mb_string(value):
    return json.dumps(value, ensure_ascii=False)


def main():
    probes = json.loads(SOURCE.read_text(encoding="utf-8-sig"))
    values = {}
    for probe in probes:
        value = probe.get("value", {})
        if value.get("t") != "text":
            raise ValueError(f"non-text probe: {probe['id']} {value}")
        values[probe["id"]] = value["v"]
    lines = [
        "// Generated from corpus/probes/m22_locale_names.results.json (Excel 2611).",
        "fn more_locale_names(lcid : Int) -> LocaleNames? {",
        "  match lcid {",
    ]
    for tag, lcid in LOCALES.items():
        month_abbr = [values[f"m22-{tag}-{m:02d}-mon-abbr"] for m in range(1, 13)]
        month_full = [values[f"m22-{tag}-{m:02d}-mon-full"] for m in range(1, 13)]
        day_abbr = [values[f"m22-{tag}-day{d}-day-abbr"] for d in range(1, 8)]
        day_full = [values[f"m22-{tag}-day{d}-day-full"] for d in range(1, 8)]
        lines.append(f"    0x{lcid:X} => Some({{")
        for field, items in (
            ("month_abbr", month_abbr), ("month_full", month_full),
            ("day_abbr", day_abbr), ("day_full", day_full),
        ):
            rendered = ", ".join(mb_string(v) for v in items)
            lines.append(f"      {field}: [{rendered}],")
        lines.append("    })")
    lines.extend(["    _ => None", "  }", "}", ""])
    OUTPUT.write_text("\n".join(lines), encoding="utf-8")
    print(f"wrote {OUTPUT} for {len(LOCALES)} locales")


if __name__ == "__main__":
    main()
