#!/usr/bin/env python3
import argparse
import csv
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CATEGORIES = {
    "Logical": "逻辑",
    "Text": "文本",
    "Math and trigonometry": "数学与三角",
    "Statistical": "统计",
    "Lookup and reference": "查找与引用",
    "Look and reference": "查找与引用",
    "Date and time": "日期与时间",
    "Financial": "财务",
    "Engineering": "工程",
    "Database": "数据库",
    "Information": "信息",
    "Compatibility": "兼容",
    "Web": "Web",
    "Cube": "Cube",
    "Add-in and Automation": "加载项与自动化",
}

def divergence_key_count():
    """POLICY-SCOPES enumerated ids plus mode-scoped entries."""
    policy = json.loads((ROOT / "docs/adr/POLICY-SCOPES.json").read_text())
    total = 0
    for node in policy["adrs"].values():
        for scope in node.get("sources", {}).values():
            total += len(scope["ids"]) if "ids" in scope else 1
    return total


def baseline_test_count():
    lines = (ROOT / "scripts/baseline-tests.txt").read_text().splitlines()
    return sum(1 for line in lines if line.startswith("test\t"))


DEGRADED = {
    "CALL", "REGISTER.ID", "CUBEKPIMEMBER", "CUBEMEMBER",
    "CUBEMEMBERPROPERTY", "CUBERANKEDMEMBER", "CUBESET", "CUBESETCOUNT",
    "CUBEVALUE", "RTD", "IMAGE", "STOCKHISTORY",
}
SOLVER = {"RATE", "IRR", "XIRR", "YIELD", "ODDFYIELD", "CUMIPMT", "CUMPRINC"}
BESSEL = {"BESSELI", "BESSELJ", "BESSELK", "BESSELY"}
NOTES = {
    "DATE": "1900/1904 双纪元；1900 保留 Lotus 幻影日",
    "INDEX": "整轴完整网格边界；负索引 #VALUE!",
    "VLOOKUP": "精确匹配空白不命中空白或数值 0",
    "DATEVALUE": "ISO 与 zh-CN `YYYY年M月D日`；遵循 Grid.date1904",
    "TEXT": "1900/1904、分数、毫秒/日本 era、DBNum、会计格式、完整整数占位/舍入零、分段/缩放、40 种 locale；颜色码 #VALUE!",
    "TIME": "分量截断、负分量/超大总秒数 `#NUM!`",
    "TIMEVALUE": "保留 Excel serial 加减舍入尾差",
    "MROUND": "被乘数为 0 时先返回 0；异号非零 #NUM!",
    "LENB": "按 DBCS 宽度计数；ß/€/• 等窄字符为 1",
    "NUMBERVALUE": "百分号可与十进制分隔符角色互换；空分隔符拒绝百分号",
    "KURT": "样本标准差四次矩与 Excel 运算顺序一致",
    "TREND": "known_x 可为标量或区域",
    "BINOM.INV": "返回累积概率达到 alpha 的最小 k",
    "TIME": "每个分量上限 32767；按总秒数取模",
    "TIMEVALUE": "允许超限时分秒并按日取模",
    "HOUR": "按最近秒归一化后取小时",
    "MINUTE": "按最近秒归一化后取分钟",
    "SECOND": "按最近秒归一化；半秒并列向下",
    "SINGLE": "引用先隐式交叉；非引用动态数组取首值",
    "TAKE": "轴值先校验；正常模式拒绝第三参数",
    "DROP": "轴值先校验；正常模式拒绝第三参数",
    "LAMBDA": "显式续体栈；参数数+结构化 LET 深度代理量，1–6 参上限 8190/5459/4094/3275/2728/2338；LET 自引用 #NAME?（ADR 0016 S2/S5 修订）",
    "LET": "顺序绑定；省略值为 Omitted；定义名称按工作簿作用域解析",
    "MAP": "最大形状结果/最小形状有效区；结果行主序扁平索引，越界取输入末值；区域外 #N/A 短路",
    "REDUCE": "回调结果标量化；省略累加器仍校验 callable",
    "SCAN": "回调结果标量化；空白引用累加器保留引用语义",
    "MAKEARRAY": "维度须为正整数；支持文本数字与布尔，拒绝小数",
    "BYROW": "逐行回调；非标量结果 #CALC!",
    "BYCOL": "逐列回调；非标量结果 #CALC!",
    "ISOMITTED": "区分省略实参与空白引用；LET 省略值同属 omitted",
    "TINV": "44 条实机澄清键；与 T.INV.2T 尾部一致",
    "WEBSERVICE": "宿主 URL→文本注入；未命中按实机 `#VALUE!`",
    "GETPIVOTDATA": "宿主透视缓存注入；普通网格与活透视证据合并",
    "RAND": "成功求值按 ADR 0011 性质断言",
    "RANDBETWEEN": "成功求值按 ADR 0011 性质断言",
    "RANDARRAY": "默认 1×1 [0,1)；成功求值按 ADR 0011 性质断言",
    "T.TEST": "贴线复核；COM `_xlfn.T.TEST` 四参数键",
    "MIDB": "贴线复核；UTF-16 码元语义",
    "ERF.PRECISE": "贴线复核；含补键",
    "RANK": "贴线复核；兼容别名",
    "BESSELI": "公开公式净室重写（DLMF 10.25.2 全正幂级数）",
    "BESSELJ": "公开公式净室重写（DLMF 10.2.1 级数 / 10.17.3 渐近 / Miller 递推）",
    "BESSELK": "公开公式净室重写（DLMF 10.31.1 级数 / 10.40.2 渐近）",
    "BESSELY": "公开公式净室重写（DLMF 10.8.1 Neumann 级数 / 10.17.3 渐近）",
}


def registry_names():
    text = (ROOT / "src/engine/registry.mbt").read_text()
    return set(re.findall(r'^\s+"([A-Z0-9.]+)"\s*=>', text, re.M))


def corpus_counts():
    counts = Counter()
    names = registry_names()
    for path in sorted((ROOT / "corpus/cases").glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8-sig"))
        for rec in data["records"]:
            formula = re.sub(r'"(?:[^"]|"")*"', '""', rec.get("formula", "")).upper()
            formula = re.sub(r"(?<![A-Z0-9_])(?:_XLFN\.|_XLWS\.)", "", formula)
            for name in names:
                if re.search(rf"(?<![A-Z0-9_.]){re.escape(name)}\s*\(", formula):
                    counts[name] += 1
    return counts


def spec_counts():
    counts = Counter()
    names = registry_names()
    for path in sorted((ROOT / "corpus/spec").glob("*.tsv")):
        for line in path.read_text(encoding="utf-8-sig").splitlines():
            if not line or line.startswith("#") or line.startswith("id\t"):
                continue
            parts = line.split("\t")
            if len(parts) < 2:
                continue
            formula = parts[1].upper()
            for name in names:
                if re.search(
                    rf"(?<![A-Z0-9_.])(?:_XLFN\.)?{re.escape(name)}\s*\(",
                    formula,
                ):
                    counts[name] += 1
    return counts


def main(check : Bool = False) -> Int:
    with (ROOT / "corpus/spec/catalog.tsv").open(encoding="utf-8-sig", newline="") as handle:
        rows = list(csv.DictReader(handle, delimiter="\t"))
    registered = [row for row in rows if row["official_status"] == "registered"]
    names = registry_names()
    assert {row["name"] for row in registered} == names
    assert len(names) == 510
    assert sum(row["implemented"] == "yes" for row in rows) == 498
    assert sum(row["implemented"] == "degraded" for row in rows) == 12
    assert {row["name"] for row in rows if row["implemented"] == "degraded"} == DEGRADED

    corpus = corpus_counts()
    specs = spec_counts()
    gaps = sorted(
        row["name"] for row in registered
        if row["implemented"] == "yes" and corpus[row["name"]] < 15
    )
    assert not gaps, gaps

    report = json.loads((ROOT / "corpus/reports/real.json").read_text())
    assert report["total"] == report["passed"]
    buckets = report["buckets"]
    bucket_text = " + ".join(f"{key} {value}" for key, value in buckets.items())

    old = (ROOT / "docs/support-matrix.md").read_text()
    start = old.index("## 核心引用语义")
    end = old.index("## 汇总", start)
    semantic_sections = old[start:end].rstrip()

    groups = defaultdict(list)
    for row in registered:
        groups[CATEGORIES[row["category"]]].append(row)

    out = [
        "# 函数/语义支持矩阵（498 已实现 + 12 书面降级）",
        "",
        "状态截至 2026-12-09（Bessel 净室重写与 ADR 0026 披露桶收口）。**目标标准**：桌面 Excel 2024 / 2611 "
        "（Build 16.0.20625.20142，zh-CN）公式语言与计算语义，承诺完整符合性"
        "（[ADR 0009](adr/0009-full-conformance-endpoint.md)、"
        "[ADR 0010](adr/0010-excel-2611-version-repin.md)、"
        "[ADR 0015](adr/0015-excel-20625-20142-repin.md)）。",
        "",
        f"**权威语料**：`corpus/cases/` **{report['total']:,}/{report['passed']:,}（100%）**；"
        f"桶计数：{bucket_text}。报告：`corpus/reports/real.json`。",
        f"另有 **{divergence_key_count()} 条稳定差异键按 ADR 公开留证、不计入精确分母**（"
        "[ADR 0018](adr/0018-whitespace-before-call-divergence.md)、"
        "[ADR 0024](adr/0024-half-order-beta-tail-divergence.md)、"
        "[ADR 0025](adr/0025-extreme-inverse-kernel-divergence.md)，范围见 "
        "[POLICY-SCOPES.json](adr/POLICY-SCOPES.json)）。",
        "",
        "- 目录 × registry × 矩阵：**510 注册 = 498 已实现 + 12 书面降级**；"
        "官方 521 候选中 11 项在钉死版本未注册。",
        "- 「规格用例」按公式调用计数（含嵌套）；「权威语料」按标签或公式调用去重计数，"
        "每个已实现函数至少 15 条。随机性质按 ADR 0011，降级项按 ADR 0012 豁免。",
        "- `financial-solver-tolerance` 仅七个迭代财务标签、绝对差 ≤1e-8；"
        "`bessel-legacy-approximation` 仅顶层 BESSELI/J/K/Y、相对差 ≤1e-6"
        "（[ADR 0026](adr/0026-bessel-legacy-approximation-bucket.md)）；"
        "其余通过桶与失败桶见 `corpus/schema.md`。",
        "",
    ]
    for category in sorted(groups):
        items = sorted(groups[category], key=lambda row: row["name"])
        out.extend([
            f"## {category}（{len(items)}）",
            "",
            "| 函数 | 状态 | 规格用例 | 权威语料 | 偏差 / 说明 |",
            "|---|---|---:|---:|---|",
        ])
        for row in items:
            name = row["name"]
            if row["implemented"] == "degraded":
                status = "书面降级（ADR 0012）"
                note = "稳定离线行为键齐全；成功路径需宿主资源注入"
            elif row["classification"] == "host-injected":
                status = "已实现（宿主注入）"
                note = NOTES.get(name, "显式宿主侧契约，核心零 IO")
            elif row["classification"] == "random-property":
                status = "已实现（性质断言）"
                note = NOTES.get(name, "ADR 0011")
            else:
                status = "已实现"
                note = NOTES.get(name, "—")
            if name in SOLVER:
                note = "Excel 迭代精度桶披露；" + note
            if name in BESSEL:
                note = "Excel Bessel 近似精度桶披露（ADR 0026）；" + note
            out.append(
                f"| {name} | {status} | {specs[name]} | {corpus[name]}/{corpus[name]} | {note} |"
            )
        out.append("")
    out.extend([
        semantic_sections,
        "",
        "## 汇总",
        "",
        f"- **510/510 已注册**：498 已实现 + 12 书面降级；`moon test` **{baseline_test_count()}/{baseline_test_count()}**"
        "（native + wasm-gc）。",
        f"- 权威语料 **{report['total']:,}/{report['passed']:,}（100%）**：{bucket_text}。",
        "- M10 全部 440 个新增函数收口；M13 1904/locale/非 BMP/迭代易失收口；"
        "M14 全量复核收口；M15 数字开头表名、分数/locale/General TEXT 收口；"
        "M16 空工作表、整轴 INDEX 与 CSE/动态拓扑依赖收口；"
        "M17 毫秒/era/会计格式与多 locale TEXT 收口；"
        "M18 新增 16 种语言的月份/星期名称表；"
        "M19 日本 era 与 DBNum1–4 数字/日期/时间格式收口；"
        "M20 24 种 locale 的 AM/PM 文本收口；"
        "M21 空分段、条件符号、多百分号与填充符边界收口；"
        "M22 再新增 16 种 locale 的月份/星期与 AM/PM；"
        "M23 240 组差分审计并修复有序整数占位；"
        "M24 300 组深度差分收口完整整数占位对齐与分组首段；"
        "M25 300 组舍入/日期/非法格式边界收口；"
        "M26 300 组标量算术/比较/聚合/惰性差分全过；"
        "M27 查找/引用/日期差分修复 INDEX 负索引与空白 VLOOKUP；"
        "M28 数学/工程/复数差分修复 MROUND/空白条件并新增复数精度桶；"
        "M29 文本差分修复 LENB 窄字符与 NUMBERVALUE 百分号分隔符；"
        "M30 逻辑/信息/数据库 155 条有效差分全过；"
        "M31 统计差分修复 KURT、TREND 标量 X 与 BINOM.INV；"
        "M32 日期/时间差分修复 TIME 上限、TIMEVALUE 取模与时钟舍入；"
        "M33 动态数组差分修复 TAKE/DROP 模式边界并注册 SINGLE；"
        "M34 LAMBDA 差分收口词法作用域、Unicode/单元格形参、MAP 广播、回调标量化、"
        "MAKEARRAY 整数维度与 512 层原生递归保护；"
        "Q1 MAP 混合形状按实机通用索引规则收口并收回 20 条失败键；"
        "Q2 LAMBDA 显式续体栈对齐实机递归边界并收回 6 条键；"
        "Q3 CSE 工作表边缘与排除卫生收口并收回 m16-review-016；"
        "S2 每个边界点三次独立递归探针证伪参数数二分模型，改为参数数+结构化 LET 深度代理量；"
        "S3 收回 66 条 Q2 漏收键并逐条处置 216 条历史澄清探针；"
        "S5 20142 重探修复 RATE/COUPDAYS/TRANSPOSE/OFFSET/RANDARRAY，补测 5/6 参递归；"
        "第二轮复审后增加确定函数 property 禁用、冻结字节 manifest 与 source-aware 对账；"
        "第三轮复审后收回二维普通 TRANSPOSE，并钉死 freeze/spec/locale 根摘要与旧测试身份；"
        "第五轮精确对账回收 137 条稳定键并锁定测试正文/夹具字节；"
        "第六轮补正锁定 provenance registry、ADR policy scope 与 R1C1 锚点。"
        "旧 79 个答案键文件保持字节冻结。",
        "",
    ])
    rendered = "\n".join(out)
    if check:
        if rendered != old:
            print("support matrix is stale; run scripts/generate_support_matrix.py")
            return 1
        return 0
    (ROOT / "docs/support-matrix.md").write_text(rendered)
    return 0


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    raise SystemExit(main(args.check))
