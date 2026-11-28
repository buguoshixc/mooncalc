# ADR 0018：函数名与左括号之间空白的既有有意分歧

- 状态：已接受（2026-11-28，S5 复审补登）
- 关联：ADR 0009 完整符合性、ADR 0015 版本钉死

## 背景

真实 Excel 2024 / 2611 / Build 20625 / 16.0.20625.20142 / zh-CN 对
`=SUM (A1:A2)` 与 `=SUM  (A1:A2)` 均返回 `#NAME?`。MoonCalc 按用户早期明确要求，
把 `Ident + 空白 + (` 继续识别为函数调用并返回 3。该分歧在 M9 已书面披露，但未分配 ADR 编号。

## 决定

1. 保留这一既有有意分歧，不把它伪称 Excel 一致，也不纳入权威精确答案键分母。
2. 相关 entered≠None 探针必须逐条登记为 `documented-divergence`，引用本 ADR 与实机 results。
3. 不扩大分歧范围：其他函数名与左括号之间的空白仍按当前解析契约处理；未来若用户要求
   与 Excel 对齐，只改解析器并新增实机答案键，不改写历史 cases。

## 影响

- `semantics.md` 的“有意分歧”节链接本 ADR。
- 审计要求 documented-divergence 同时有 results id 证据与 ADR/PROVENANCE 引用。
