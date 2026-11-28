# ADR 0023：分布与组合调用操作上限

- 状态：已接受（2026-11-28，S5 独立复审补正）
- 关联：ADR 0009 完整符合性、ADR 0022 VDB 大期间终止

## 背景

部分分布/组合函数按参数大小逐项循环，单一公式可占用线程数秒或永久运行。
20142 实机确认：大 Hypergeometric 参数返回 `#NUM!`，`T.INV(...,1E15)` 返回 `#NUM!`；
`COMBINA(1,1E9)` 返回 1，`DB(1,0.5,1E9,1E9,1)` 返回 0。

## 决定

1. 累积二项/负二项使用有界 beta CDF；Poisson 使用上正则化 gamma 与尾饱和；
   Hypergeometric 在 population/sample/draws >1,000,000 或 k>100,000 时返回 `#NUM!`。
2. COMBINA 使用 `min(k,n-1)` 对称；n=1 直接返回 1；组合步数 >100,000 返回 `#NUM!`。
   MULTINOMIAL 同样使用非有限早停与 100,000 组合步上限。
3. DB 改闭式累积，不再逐期循环；DOLLARDE/DOLLARFR 使用 `ceil(log10(f))` 与 Double
   缩放，避免 Int32 `place *= 10` 回绕。
4. 半阶 beta 对数使用 Stirling 渐近式；`T.INV` 在实机确认的 `df >= 1E15` 边界、`F.INV/F.INV.RT` 在任一 `df > 1E10`
   边界返回 `#NUM!`，避免按 shape 单位线性扫描。
5. 上述上限是引擎资源/数值边界，不声称 Excel 内部实现相同。差异窗口为超过操作上限
   或实机已确认的 T.INV 边界；不通过排除稳定键隐藏，已有答案键均来自 20142。

## 影响

- 双目标回归覆盖 9999/10000/10001、Int32 最大分布参数、半阶大 shape 与 dollar 最大分母。
- 普通参数保留原路径或等价有界核，答案键继续以真实 Excel 为唯一裁判。
