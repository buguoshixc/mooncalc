#!/usr/bin/env python3
"""Account for historical M15 research probes that are not answer-key batches."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ["m15_text_reference.results.json"] + [f"m15_text_reference{number}.results.json" for number in range(2, 7)]


def main():
    records = []
    for source in SOURCES:
        data = json.loads((ROOT / "corpus/probes" / source).read_text(encoding="utf-8-sig"))
        if isinstance(data, dict) and "id" in data:
            data = [data]
        for probe in data:
            if probe.get("entered") is not None:
                records.append({
                    "id": probe["id"], "source": source, "category": "clarification",
                    "reason": "M15 TEXT/颜色码研究探针；权威普通单元格键已在 m15_cell_text.json / m15_review.json",
                    "evidence": [source],
                })
    source = "probes.results.json"
    for probe in json.loads((ROOT / "corpus/probes" / source).read_text(encoding="utf-8-sig")):
        if probe.get("id") == "p072" and probe.get("entered") is not None:
            records.append({
                "id": "p072", "source": source, "category": "clarification",
                "reason": "M9 历史原始 #ERRCODE 记录；权威规范化键已在 arrays.json",
                "evidence": [source],
            })
    out = ROOT / "corpus/dispositions/research-probes.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-probe-dispositions/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"research-probes.json: {len(records)} dispositions")


if __name__ == "__main__":
    main()
