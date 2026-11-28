#!/usr/bin/env python3
"""Replace unstable W3 random samples with ADR 0011 property assertions."""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
PATH = os.path.join(ROOT, "_build/converted/w3.json")
SKIPPED = os.path.join(ROOT, "_build/converted/w3.skipped.txt")
os.makedirs(os.path.dirname(PATH), exist_ok=True)

RAND = {
    1: (0.0, 1.0, False, False),
    6: (0.0, 99.0, True, False),
    7: (0.0, 1.0, False, False),
    8: (0.0, 2.0, False, False),
    9: (-1.0, 1.0, False, False),
    14: (0.0, 1.0, False, False),
    16: (0.0, 1.0, False, False),
    17: (-5.0, 5.0, False, False),
}
RANDBETWEEN = {
    1: (1.0, 10.0, True, True),
    3: (-5.0, 5.0, True, True),
    4: (0.0, 0.0, True, True),
    5: (1.0, 5.0, True, True),
    6: (-5.0, -1.0, True, True),
    7: (1.0, 10.0, True, True),
    10: (2.0, 20.0, True, True),
    11: (0.0, 3.0, True, True),
    17: (-3.0, 7.0, True, True),
    18: (1.0, 10.0, True, True),
    20: (0.0, 10.0, True, True),
}
EXCLUDED = {
    "w3-rand-013": "non-stationary: random IF branch sample is not stable; see w3.results.json, w3b.results.json, s5_r28_volatile_repeat.results.json and ADR 0011; range predicates are covered by other RAND properties",
    "w3-randbetween-022": "non-stationary: original blank-endpoint explanation was a bookkeeping error; re-probed as ADR 0011 integer [2,10] property in w3-random-reclaimed.json (w3.results.json, w3b.results.json, w3_random_reclaim.results.json, s5_r28_volatile_repeat.results.json)",
}


def main():
    with open(PATH, encoding="utf-8") as f:
        data = json.load(f)
    out, skipped = [], []
    for rec in data["records"]:
        probe = rec["id"]
        if probe in EXCLUDED:
            skipped.append((probe, EXCLUDED[probe]))
            continue
        family = rec["tags"][3]
        if family in {"rand", "randbetween"}:
            number = int(probe.rsplit("-", 1)[1])
            table = RAND if family == "rand" else RANDBETWEEN
            if number in table:
                lo, hi, inclusive, integer = table[number]
                rec["expected"] = {"type": "blank", "value": None}
                rec["property"] = {
                    "kind": "random-range", "min": lo, "max": hi,
                    "max_inclusive": inclusive, "integer": integer,
                    "mean_min": None, "mean_max": None, "min_unique": 0,
                }
                if "random-property" not in rec["tags"]:
                    rec["tags"].append("random-property")
        out.append(rec)
    data["records"] = out
    with open(PATH, "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    with open(SKIPPED, "a", encoding="utf-8") as f:
        for probe, reason in skipped:
            f.write(probe + "\t" + reason + "\n")
    print("records", len(out), "properties", sum("property" in r for r in out), "excluded", len(skipped))


if __name__ == "__main__":
    main()
