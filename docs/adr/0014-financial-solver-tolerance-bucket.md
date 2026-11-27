# ADR 0014：迭代财务求解器的绝对容差桶

- 状态：已接受（2026-11-27）
- 关联：ADR 0009 桶纪律、ADR 0010/0015 Excel 版本钉死

## 背景

RATE/IRR/XIRR/YIELD/ODDFYIELD/CUMIPMT/CUMPRINC 在 Excel 内部使用迭代求根或余额差分。
实机答案键保留的是该迭代过程的非精确根；MoonCalc 的数值实现使用独立算法，尾差可能
超过 15 位表征差阈值，但不构成公式语义差异。M10 W4 与 F1 澄清探针覆盖了猜值、收敛失败、
非规则现金流、due 时点与债券分量边界。

## 决定

新增 `financial-solver-tolerance` 通过桶：

1. 仅白名单标签：`RATE`、`IRR`、`XIRR`、`YIELD`、`ODDFYIELD`、`CUMIPMT`、`CUMPRINC`。
2. 仅数值标量，**绝对差 ≤ 1e-8** 才通过；不使用相对差。
3. 判定顺序在 `excel-precision` 之后、失败桶之前；报告单列披露。
4. 不放宽其他函数、错误类型、文本或容差外差异；非白名单与超界仍计失败。

## 证据与测试

- 实机探针：`corpus/probes/f1_solver_clarify.*`、`f1_finance_clarify.*`、
  `f1_bond_components.*`（Build 20625）与 M10 W4 财务批。
- 桶边界单测：`src/codec/codec_test.mbt` 的
  `bench financial solver bucket is whitelisted and absolutely bounded`，覆盖 7 个白名单标签、
  1e-8 内通过、1e-8 外失败与非白名单失败。
- 语义与 schema 交叉链接：`docs/semantics.md`、`corpus/schema.md`。
