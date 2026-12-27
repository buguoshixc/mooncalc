# NOTICE

MoonCalc 以 MIT License 发布（见 [LICENSE](LICENSE)）。本文件按各第三方来源的许可要求，
列出随本仓库源码分发的第三方系数表与数值常量、其覆盖范围以及许可全文。

除本文件列出的条目外，`src/` 下的代码均为本仓库原创实现，不含其他第三方代码或系数表。

## 1. Cephes Math Library（BSD 3-Clause）

### 覆盖范围

| 本仓库位置 | 移植内容 | 上游文件 |
|---|---|---|
| `src/engine/fn_w1.mbt:431-460`（`w1_erfc_cephes`） | 有理逼近系数表 `T` / `U` / `P` / `Q` / `R` / `S` 与 `z < 1` / `z < 8` 分段结构 | Cephes `ndtr.c` |
| `src/engine/fn_w6.mbt:445-513`（`w6_normal_inverse`） | 有理逼近系数表 `P0` / `Q0` / `P1` / `Q1` / `P2` / `Q2`、`sqrt(2*pi)` 常量与 `exp(-2)` 拆分常量 `0.13533528323661269189` | Cephes `ndtri.c` |

行号对应 0.5.3 的源码布局（与 0.5.2 相同）。0.5.1 中这两个函数分别位于
`src/engine/fn_w1.mbt:428-457` 与 `src/engine/fn_w6.mbt:442-510`；0.5.2 在函数上方
各插入了一段指向本文件的注释，因此整体下移 3 行。函数体本身未改动。

### 上游版权声明

Copyright 1984, 1987, 1989, 1992, 2000 Stephen L. Moshier

上游各文件头的原文为：

- `ndtr.c` — "Cephes Math Library Release 2.9: November, 2000 / Copyright 1984, 1987, 1988, 1992, 2000 by Stephen L. Moshier"
- `ndtri.c` — "Cephes Math Library Release 2.8: June, 2000 / Copyright 1984, 1987, 1989, 2000 by Stephen L. Moshier"

### 许可全文

```
Copyright 1984, 1987, 1989, 1992, 2000 Stephen L. Moshier

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:
    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of the <organization> nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL <COPYRIGHT HOLDER> BE LIABLE FOR ANY
DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
(INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
(INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
```

## 2. Acklam 逆正态有理逼近

- 位置：`src/engine/fn_w1.mbt:740-792`（`w1_norm_inv`）；出处注释在 `:747`，系数表
  `a` / `b` / `c` / `d` 与分段阈值 `plow = 0.02425` 在 `:748-764`。
- 出处：Peter J. Acklam 公开的逆正态累积分布有理逼近算法说明。
- 说明：本仓库只引用该说明中公开的系数数值，Horner 求值与两段尾部分支为自行实现，
  并在结果上追加两步 Newton 抛光（`:783-790`），未复制上游源码。

## 3. Lanczos g=7 / n=9 系数表

- 位置：`src/engine/fn_w6.mbt:203-211`（注释与 `w6_log_gamma` 的 `p[]`）、
  `src/engine/fn_w1.mbt:143-147`（`w1_lgamma` 的 `c[]`）。
- 出处：Paul Godfrey 公开的 Lanczos 逼近系数表（g=7, n=9），系数与公开再现逐位一致。
- 说明：系数为公开数学常量；反射公式与递推求和为本仓库自行实现。

## 4. 构建依赖

| 依赖 | 版本 | 许可 | 用途 |
|---|---|---|---|
| `moonbitlang/x` | 0.5.7 | Apache License 2.0（SPDX: `Apache-2.0`） | `src/value` 的 Unicode 处理 |

该依赖不随本包源码分发，仅在构建时解析。许可全文见
<https://www.apache.org/licenses/LICENSE-2.0>。

## 5. 公开数学文献

Bessel、ERF/ERFC、不完全 Gamma/Beta 等数值核函数依据 DLMF 与 Abramowitz & Stegun
的公开公式实现，逐条公式与对应源码位置见 [NUMERICS-PROVENANCE.md](NUMERICS-PROVENANCE.md)。
这些公式不含第三方系数表，不产生额外的许可义务。

## 6. 历史说明

0.5.0 及之前的 Bessel 核函数曾复刻 Numerical Recipes 第 2 版 §6.5–6.6 的系数表。
Numerical Recipes 禁止自由再分发，与本仓库的 MIT 许可冲突；相关代码已于 0.5.1
按公开公式净室重写并全部移除（见仓库内 ADR 0026）。当前仓库不含 Numerical Recipes
的任何内容。
