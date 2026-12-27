# 数值实现来源（Numerics Provenance）

本文汇总 `src/engine` 中数值核函数所依据的公开数学文献，以及随源码分发的第三方系数表。
第三方许可全文与覆盖范围见 [NOTICE.md](NOTICE.md)。行号对应 0.5.3（与 0.5.2 相同）。

## 1. 公开数学文献（无第三方系数表）

### Bessel 族（`src/engine/fn_w3.mbt`）

2026-12-09 起全部 12 个整数阶核函数按公开公式净室重写，不含任何第三方系数表
（背景与逐键证据见仓库内 ADR 0026）。

| 公式来源 | 用途 | 源码位置 |
|---|---|---|
| DLMF 10.2.1 | `J_n` 远小参数幂级数 | `w3_bessel_j_small`（`:2346-2370`），注释 `:2342` |
| Miller 反向递推 + Neumann 归一化 `J_0 + 2 sum_{j>=1} J_{2j} = 1` | `\|x\| <= 30` 的 `J_n`；起始阶 `max(n,\|x\|) + 100 + 20*sqrt(\|x\|)` 由 mpmath 实测定标 | `w3_bessel_miller`（`:2389-2471`），注释 `:2383-2386` |
| DLMF 10.8.1 | 同一 Miller 数组的 Neumann 展开，给出 `Y_0` / `Y_1` | `w3_bessel_miller`（`:2389-2471`） |
| A&S 9.1.11 | 小参数 `Y_0` / `Y_1` 的对数展开 | `w3_bessel_y_small`（`:2373-2381`） |
| DLMF 10.6.1 | `Y_n (n >= 2)` 向上递推 | `w3_bessel_y`（`:2581-2606`），注释 `:2589` |
| DLMF 10.17.3 | `J_n` / `Y_n` 的 P/Q 渐近式（`x > 30`） | `w3_bessel_asym_pq`（`:2217-2246`），注释 `:2213` |
| DLMF 10.25.2 | `I_n` 全正幂级数 + Neumaier 补偿求和 | `w3_bessel_i_order`（`:2305-2340`），注释 `:2301` |
| DLMF 10.31.1 / A&S 9.6.11 | `K_0` 级数，双倍双精度（two-sum / two-product / Dekker 除法）累加 | `w3_bessel_k0`（`:2489-2514`），注释 `:2485` |
| DLMF 10.28.2 | Wronskian `I_0 K_1 + I_1 K_0 = 1/x`，由 `K_0` 得 `K_1` | `w3_bessel_k1`（`:2520-2528`），注释 `:2516` |
| DLMF 10.29.2 | `K_n (n >= 2)` 向上递推 | `w3_bessel_k`（`:2558-2579`），注释 `:2566` |
| DLMF 10.40.2 | `K_n` 渐近式（`x > 17`） | `w3_bessel_k_asym`（`:2279-2303`），注释 `:2276` |

渐近相位用加法公式在精确已知的 `cos/sin((2n+1)pi/4)` 上合成，配套的 sin/cos 用双倍双精度
象限归约（`w3_bessel_sin_cos`，`:2170-2215`）；相位常量取全精度的 `w3_pi / 4` 与
`3 * w3_pi / 4`（`:2042`），不使用十进制截断近似。

### ERF / ERFC 与不完全 Gamma / Beta

| 公式来源 | 用途 | 源码位置 |
|---|---|---|
| DLMF 8.9.2 | 不完全 Gamma 的连分式（Lentz 求值）；`ERF`/`ERFC` 大参数分支的 `Q(1/2, z)` | `w6_gamma_cf`（`src/engine/fn_w6.mbt:266-`），注释 `:261-263`；`w3_erf_pair`（`src/engine/fn_w3.mbt:2608-2638`），注释 `:2629` |
| `erf` 交错幂级数 | `ERF`/`ERFC` 的 `z < 1.5` 分支 | `w3_erf_pair`（`src/engine/fn_w3.mbt:2613-2627`） |
| Stirling 级数 | `log Gamma` 的 `x >= 8` 分支与指数相消修正 | `w1_lgamma`（`src/engine/fn_w1.mbt:129-139`）、`w1_stirling_corr`（`:579-586`） |
| 修正 Lentz 连分式 | 不完全 Beta | `w1_beta_cf`（`src/engine/fn_w1.mbt:316-`），注释 `:313`；`w6_beta_fraction`（`src/engine/fn_w6.mbt:308-`），注释 `:305` |
| 牛顿 / 单调求逆 | `BETA.INV`、`GAMMA.INV` 等分布求逆 | `w1_beta_inv`（`src/engine/fn_w1.mbt:795-`）、`w6_monotone_inverse`（`src/engine/fn_w6.mbt:516-`） |

## 2. 第三方系数表（许可见 NOTICE.md）

| 位置 | 内容 | 来源 |
|---|---|---|
| `src/engine/fn_w1.mbt:431-460`（`w1_erfc_cephes`） | 系数表 `T` / `U` / `P` / `Q` / `R` / `S` | Cephes `ndtr.c`，BSD 3-Clause |
| `src/engine/fn_w6.mbt:445-513`（`w6_normal_inverse`） | 系数表 `P0` / `Q0` / `P1` / `Q1` / `P2` / `Q2` 与 `exp(-2)` 拆分常量 | Cephes `ndtri.c`，BSD 3-Clause |
| `src/engine/fn_w1.mbt:748-764`（`w1_norm_inv`） | 系数表 `a` / `b` / `c` / `d` 与 `plow = 0.02425` | Peter J. Acklam 公开的逆正态有理逼近说明 |
| `src/engine/fn_w6.mbt:207-211`、`src/engine/fn_w1.mbt:143-147` | Lanczos g=7 / n=9 系数表 | Paul Godfrey 公开系数表 |

`w1_erfc_cephes` 仅由 `w1_beta_half_large_cdf`（`src/engine/fn_w1.mbt:462-470`）调用；
`w6_normal_inverse` 由 `CONFIDENCE`、`LOGINV`、`NORM.INV`、`NORM.S.INV` 调用
（`src/engine/fn_w6.mbt:871`、`:1219`、`:1328`、`:1375`）。这两处 Cephes 移植的
Excel 行为理由见各自函数内的注释。

## 3. 构建依赖

`moonbitlang/x@0.5.7`，Apache License 2.0，用于 `src/value` 的 Unicode 处理；
不随本包源码分发，仅在构建时解析。
