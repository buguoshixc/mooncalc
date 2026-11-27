#!/usr/bin/env python3
"""Build explicit dispositions for historical clarification and research probes."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
REASONS = {
    "w3_clarify.results.json": "W3 边界澄清探针；权威键已在 w3.json / w3-random-reclaimed.json",
    "f1_finance_clarify.results.json": "财务语义澄清探针；权威键已在 w4.json",
    "f1_bond_components.results.json": "债券分量澄清探针；权威键已在 w4.json",
    "catalog.results.json": "目录/宿主注入澄清探针；权威键已在 host-offline.json / webservice.json / getpivotdata.json",
    "host_evaluate.results.json": "Application.Evaluate 宿主 API 研究；普通单元格契约已在 host-offline.json / webservice.json / getpivotdata.json",
    "f1_solver_clarify.results.json": "求解器澄清探针；权威键已在 w4.json",
    "w6_clarify.results.json": "W6 澄清探针；权威键已在 w6.json / w6_reclaimed.json",
    "probes.results.json": "M9 数组/交集研究探针；权威语义已在 arrays.json / sequence.json",
    "probes2.results.json": "M9.1 spill 研究探针；权威语义已在 arrays.json / sequence.json",
    "transpose_normal.results.json": "普通模式 TRANSPOSE 澄清探针；权威键已在 dynamic.json / m33_array_diff.json",
}


def main():
    case_ids = set()
    for path in (ROOT / "corpus/cases").glob("*.json"):
        if path.name.endswith(".disposition.json"):
            continue
        case_ids.update(record["id"] for record in json.loads(path.read_text(encoding="utf-8-sig"))["records"])
    skipped_ids = set()
    for path in (ROOT / "corpus/cases").glob("*.skipped.txt"):
        skipped_ids.update(line.split("\t", 1)[0] for line in path.read_text(encoding="utf-8-sig").splitlines() if line)
    records = []
    for source, reason in REASONS.items():
        data = json.loads((ROOT / "corpus/probes" / source).read_text(encoding="utf-8-sig"))
        if isinstance(data, dict) and "id" in data:
            data = [data]
        for probe in data:
            if probe.get("entered") is None:
                continue
            pid = probe["id"]
            accounted = any(case_id.endswith("-" + pid) for case_id in case_ids)
            accounted = accounted or any(skip_id == pid or skip_id.endswith("-" + pid) for skip_id in skipped_ids)
            if not accounted:
                records.append({"id": pid, "source": source, "category": "clarification",
                                "reason": reason, "evidence": [source]})
    if len(records) != 216:
        raise ValueError(f"expected 216 historical clarification dispositions, got {len(records)}")
    out = ROOT / "corpus/dispositions/probe-dispositions.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps({"schema": "mooncalc-probe-dispositions/1", "records": records},
                              ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{out.name}: {len(records)} dispositions")


if __name__ == "__main__":
    main()
