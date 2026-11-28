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

## S5 修订：20142 重探与求解器顺序

独立复审指出的三条 RATE 与两条债券日期差异已在 Excel 2024 / 2611 / Build 20625 /
16.0.20625.20142 / zh-CN 三次重探：`RATE(...,guess=.05/.2)` 均 `#NUM!`，
`RATE(2,-1,2,0,0,.1)` 为 `-3.0620897159571124e-08`。RATE 改用割线法，第二个初值为
`0.5*guess+2*guess²`（残差正）或 `2*guess`（残差负），残差绝对值 `<1e-7` 收敛；
期初支付（type=1）割线不收敛时保留旧牛顿路径；guess≥1 也走旧牛顿路径，以维持
`RATE(10,-100,1000,0,0,1)` 的实机近零根。近零根仍按本 ADR 的
绝对 `1e-8` 桶披露，不把尾差冒充精确 match。

COUPDAYS 使用 maturity 日直接平移、短月自然截断的券期表；COUPNCD/DURATION 等保留
既有月末锚点规则。实机 `COUPDAYS(2024-02-29,2029-02-28,4,1)=90`，而
`DURATION(...)=4.543789013753539`、`COUPNCD(...)=2024-05-31`，不能共用一套月末规则。
