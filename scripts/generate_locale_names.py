#!/usr/bin/env python3
"""Generate MoonBit locale-name tables from authoritative M18 Excel probe results."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "corpus/probes/m18_locale_names.results.json"
OUTPUT = ROOT / "src/engine/locale_names.mbt"
LOCALES = {
    "es": 0x40A, "pt": 0x416, "nl": 0x413, "pl": 0x415,
    "sv": 0x41D, "da": 0x406, "no": 0x414, "fi": 0x40B,
    "cs": 0x405, "el": 0x408, "tr": 0x41F, "ar": 0x401,
    "he": 0x40D, "th": 0x41E, "id": 0x421, "uk": 0x422,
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
        "// Generated from corpus/probes/m18_locale_names.results.json (Excel 2611).",
        "struct LocaleNames {",
        "  month_abbr : Array[String]",
        "  month_full : Array[String]",
        "  day_abbr : Array[String]",
        "  day_full : Array[String]",
        "}",
        "",
        "fn extra_locale_names(lcid : Int) -> LocaleNames? {",
        "  match lcid {",
    ]
    for tag, lcid in LOCALES.items():
        month_abbr = [values[f"m18-{tag}-{m:02d}-mon-abbr"] for m in range(1, 13)]
        month_full = [values[f"m18-{tag}-{m:02d}-mon-full"] for m in range(1, 13)]
        day_abbr = [values[f"m18-{tag}-day{d}-day-abbr"] for d in range(1, 8)]
        day_full = [values[f"m18-{tag}-day{d}-day-full"] for d in range(1, 8)]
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
