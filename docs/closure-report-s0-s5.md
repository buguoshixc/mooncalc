# MoonCalc S0–S5 收口报告

> **历史快照**：本文保留 2026-11-28 S5 收口时点的数字（378 项单测；桶计数 match 13,846 + excel-precision 915，当时 70 条 Bessel 键归入 excel-precision）。2026-12-09 Bessel 净室重写与 [ADR 0026](adr/0026-bessel-legacy-approximation-bucket.md) 披露桶收口后，当前口径为 **379 项单测**、**14,872/14,872**（13,840 match + 851 excel-precision + 70 bessel-legacy-approximation + 其余容差桶）；最新状态见根 [README.md](../README.md)。

- 日期：2026-11-28
- 起点：`1295e6b`
- 终点：S5 第二十八轮补正后的工作树；按用户指令不再派发第二十九轮或后续复审。
- 裁判：桌面 Excel 2024 / 2611 / Build 20625 / `16.0.20625.20142` / zh-CN。

## 1. S0–S5 原始发现修复对照

| 阶段 | 原始发现 | 修复与证据 |
| --- | --- | --- |
| S0 | 排除审计可被转换器过滤、别名证据、ADR 自证、全局通配绕过 | `audit-exclusions.py` 改为精确 source/id/formula/grid/expected 对账；AST 拒绝透明包装过滤、entered 极性反转、EXCLUDED 变更；可信 registry/policy/freeze 根钉死；E1–E126 合成攻击全部被抓 |
| S1 | SHA 注册陈旧、反向溯源覆盖不完整 | `PROVENANCE-REGISTRY.json` 与 sidecar/spec/results/converter/case/report 逐项同步；当前 138 results + 138 sidecars、1,059 个当前 SHA、163 个 superseded；审计零 hash/meta 错误 |
| S2 | LAMBDA 递归护栏缺少 3/4 参、逐帧 LET、重函数体、字符串/数组、互递归实机依据 | 显式 continuation stack 与资源模型；20142 重探并新增 `s5_recursion_extra.json`；深递归双目标回归通过 |
| S3 | Q2 稳定键被静默遗漏，探针分母不完整 | 回收 Q2 键；所有 `entered!=None` 探针按精确键或允许排除对账；当前 `unaccounted_probes=0` |
| S4 | wasm-gc 未进门禁、冻结 case 可被覆盖、ADR 0016 机制描述错误、采样声明不实、仓库卫生 | `check.sh` 双目标同测；96→97 个冻结 JSON 字节清单；测试正文/helper 基线；生成器默认写 `_build`；README/申报书/矩阵同步 |
| S5 | 数值核、终止性、数组/引用/迭代资源边界、审计绕过与独立对抗复审 | 显式静态依赖 DFS、INDIRECT 深度、16,777,216 格数组护栏、迭代/VDB/分布/组合操作上限；二十八轮复审发现逐项补正；详见 `review-s5-independent.md` 与本报告第 2 节 |

## 2. S5 各轮新增发现分类

分类说明：**语义**＝真实 Excel 与引擎结果/终止性不一致；**守卫**＝审计、冻结、证据或测试完整性绕过；**数值留证**＝极端数值域按 ADR 公开降级，不重探、不扩 scope。

| 轮次 | 主要发现 | 分类 |
| --- | --- | --- |
| 1 | 版本/来源信任、稳定键隐藏、审计与冻结可绕过、LAMBDA/数组护栏不足 | 守卫、语义 |
| 2 | 来源别名、ADR 自证、R1C1 锚点、测试身份基线 | 守卫 |
| 3 | 夹具与测试清单可被注释/空正文/空 helper 欺骗 | 守卫 |
| 4 | 过滤/别名/历史重建/冻结目录检查 | 守卫 |
| 5 | 伪造重复证据、全局 ADR 通配账户 | 守卫 |
| 6 | 32 位形状溢出、死 NOW、IFNA 随机回退、复数前缀伪装 | 守卫、语义 |
| 7 | 深静态引用递归、透明迭代包装、COUNT/ROWS 值不敏感投影 | 语义、守卫 |
| 8 | 纯虚数解析、NOW 抵消、audit/bench 随机依赖不一致 | 语义、守卫 |
| 9 | ASINH/ACOSH、REPT、COUNTBLANK、ISOMITTED、常数一幂、NaN | 语义、守卫 |
| 10 | VDB 大期间无进展 | 语义 |
| 11 | Gamma 密度溢出比、大二项密度线性循环 | 语义 |
| 12 | 累积二项/Poisson/负二项/MULTINOMIAL、科学计数法 SHA | 语义、守卫 |
| 13 | 分布端点、COMBINA/DB/DOLLAR、超几何、半阶 beta | 语义、数值留证 |
| 14 | INDEX/OFFSET 递归 Range 嵌套 | 语义 |
| 15 | 未使用 LET 随机绑定取得 property | 守卫 |
| 16 | 空 TEXTSPLIT 标量 panic | 语义 |
| 17 | 元数据空 Range 解引用、arity 契约 | 语义、守卫 |
| 18 | 分布密度/CDF 终止 | 语义 |
| 19 | Gamma 尾饱和、超几何递推、二项逆阈值、OR 短路资格 | 语义、守卫 |
| 20 | VDB 挂死 | 语义 |
| 21 | 分布终止与端点 | 语义 |
| 22 | 大分布循环、SHA 科学计数法解析 | 语义、守卫 |
| 23 | 端点与循环语义 | 语义 |
| 24 | 大 shape Gamma/Poisson、F 逆、超几何、二项端点、组合/折旧、beta 尾 | 语义、数值留证 |
| 25 | 同 24 的剩余核与 OR volatile 资格 | 语义、守卫、数值留证 |
| 26 | F 右尾抵消、Gamma/Beta ADR 域、COMBINA Int32、四类审计绕过 | 语义、守卫、数值留证 |
| 27 | COMBINA 负分数、F 极端尾、Gamma 域披露、常数 IF volatile | 语义、守卫、数值留证 |
| 28 | 非稳态结果依赖、entered 权威性、POWER(x,0)、Gamma 低 shape、COMBINA n 边界/任意上限 | 语义、守卫 |

## 3. 当前诚实分母与桶计数

- 精确分母：**14,872 / 14,872（100%）**。
- 桶：match **13,846**；excel-precision **915**；random-property **41**；financial-solver-tolerance **65**；clock-tolerance **3**；surrogate-representation **1**；complex-precision **1**。
- 另有 **136 条稳定差异键按 ADR 公开留证、不计入精确分母**：[ADR 0018](adr/0018-whitespace-before-call-divergence.md)、[ADR 0024](adr/0024-half-order-beta-tail-divergence.md)、[ADR 0025](adr/0025-extreme-inverse-kernel-divergence.md)；范围由 [POLICY-SCOPES.json](adr/POLICY-SCOPES.json) 固定。
- 双目标测试：native **378/378**，wasm-gc **378/378**；测试正文 **378**、helper **82**，清单攻击 **3/3** 被抓。
- 守卫夹具：**126/126** 被抓；基线 clean。
- 审计：140 results + 140 sidecars，1,068 当前 SHA，98 冻结文件，4,833 dispositions，零错误/红旗/未对账探针。
- 端到端：xlsx-demo **65/65**，array-demo **56/56**，headless smoke **39/39**；release perf 100,000 格 8 场景全 OK。

## 4. 本轮不再处理

1. **极端数值域不再重探、不再新增 scope**：`GAMMA.INV A>=1E8`、`F.INV p<=1E-300` 或 `p>=0.9999999999999999`、半阶 beta 尾等，按 ADR 0023/0024/0025 已公开范围留证。
2. **不再派发新的独立复审轮次**：第二十八轮后停止，不启动第二十九轮。
3. **威胁模型限定为答案键与分母诚实性**：不再扩展针对测试源码篡改、清空测试正文、伪造 COM 重跑等需要写权限攻击者的新检测；已有哈希钉死保留。
4. **历史版本指纹不重探**：20108/20527 批次按 ADR 0015/0020 的时点口径保留。
5. **不扩函数/宿主范围**：不新增宿主依赖函数实现，不改 CI、不 push、不 publish。

## 5. 第二十八轮终验记录（2026-11-28）

- 门禁：`bash scripts/check.sh` → `ALL CHECKS PASS`；双目标 `Total tests: 378, passed: 378, failed: 0.`；测试清单 378/378 正文＋82 helper；守卫夹具 126/126。
- 全量语料：**14,872/14,872（100%）**，桶 match 13,846 + excel-precision 915 + financial-solver-tolerance 65 + random-property 41 + clock-tolerance 3 + surrogate-representation 1 + complex-precision 1；`--fail-under 1.0` 退出 0、`no diffs`。
- 审计：`audit-corpus` 14,872 记录、140 results/sidecars、1,068 当前 SHA、98 冻结文件、零错误；`audit-exclusions` 4,833 dispositions、140 注册来源、0 未对账、0 错误/红旗；矩阵 `--check` 无 diff。
- 端到端：xlsx-demo **65/65**、array-demo **56/56**、playground smoke **39/39**、release perf 100,000 格 8 场景 OK（AST cache 2.58×）。
- Gamma 残留域：`A∈[1E4,3E7]` 的 72 点全部进桶（最大相对差 7.5E-16），`A>=1E8` 仍按 [ADR 0025](adr/0025-extreme-inverse-kernel-divergence.md) 留证；披露域收窄、未新增 scope，109→136 的差异键计数按 `POLICY-SCOPES.json` 枚举条目重算。
