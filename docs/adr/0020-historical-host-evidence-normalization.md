# ADR 0020：历史宿主证据规范化与缓存补全

- 状态：已接受（2026-11-28）
- 范围：只读历史探针的审计解释；不修改原始 results 或冻结答案键

## 背景

早期 COM runner 把部分 Excel 错误序列化为 `#ERRCODE-<hresult>!`，后续 runner 已把它们映射为
`#SPILL!` 等正式错误名。早期 live PivotTable 结果也没有在 JSON 中记录宿主缓存，只有转换器
另行注入缓存契约。

## 决定

1. 审计只按 runner 已公开的固定 HRESULT→Excel 错误名表规范化历史错误名；不修改原始文件，
   不把数值、文本或任意错误值归一为成功。
2. 20142 重探的 `s5_pivot_reprobe.results.json` 在每条原始记录中自带实际创建的 PivotTable
   缓存契约，可对网格、锚点、公式和期望值做精确相等验证。
3. 旧 `pivot_live.results.json` 作为缓存信息不完整的历史证据保留，并用引用本 ADR 的
   `documented-divergence` 处置；稳定答案键仍由 20142 精确结果证明。
4. 规范化不适用于其他历史字段；缺缓存、缺锚点或任意期望值差异仍必须报错。

## 影响

精确对账继续拒绝伪造 covered-elsewhere 别名，同时避免把已知序列化形态差异误报为语义差异。
