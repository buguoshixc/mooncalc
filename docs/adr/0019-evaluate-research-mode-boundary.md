# ADR 0019：Evaluate 研究模式与单元格公式分母分离

- 状态：已接受（2026-11-28）
- 范围：历史研究与 20142 对照探针；不改变任何冻结答案键

## 背景

`Application.Evaluate` 与 `Range.Formula` / `Formula2` 不是同一宿主入口。部分历史 TEXT
颜色码/分数格式研究仅在 Evaluate 入口返回文本，而普通单元格公式返回 `#VALUE!`。这些研究
记录稳定，但不能代表单元格公式语义。

## 决定

1. 权威答案键只采用单元格公式入口（normal/dynamic/CSE）生成的期望值。
2. Evaluate 记录保留原始结果与版本指纹，作为宿主 API 研究证据，不进入单元格公式分母。
3. 每个 Evaluate 处置必须引用本 ADR 和对应 results 文件；普通模式稳定键必须精确回收或
   指向公式、网格、锚点、期望值完全一致的 case_ids。
4. 本 ADR 不用于排除普通模式差异、非稳态未证实的探针或 `entered=None` 之外的结果。

## 影响

审计把 Evaluate 研究处置与 `covered-elsewhere` 精确别名分开验证；修改期望值、网格或锚点
不能再靠一个存在但不匹配的 case id 销账。
