# 一致性验收套件（Conformance Kit）

> 版本：2026-11-28　语料：`mooncalc-corpus/1`，**14,872 条答案键**（桌面 Excel 生成，98 个 JSON 文件；历史批 2610，M10–M34 与 Q1–S5 新批 2611）
> 角色：把“以真实 Excel 为唯一裁判”的验收方法做成可复用基础设施。MoonCalc 是第一个接入者，不是套件的所有者；任何引擎（包括 `mbtexcel`）都可以接入，且不需要引用 MoonCalc 的代码或数字。
> 披露：另有 **136 条稳定差异键按 ADR 公开留证、不计入精确分母**（[ADR 0018](../docs/adr/0018-whitespace-before-call-divergence.md)、[ADR 0024](../docs/adr/0024-half-order-beta-tail-divergence.md)、[ADR 0025](../docs/adr/0025-extreme-inverse-kernel-divergence.md)，范围由 [POLICY-SCOPES.json](../docs/adr/POLICY-SCOPES.json) 固定）。

## 1. 为什么需要一把公开的尺子

MoonBit 生态里“有没有公式引擎”已经有答案：`moonbitlang/mbtexcel@0.3.2` 自带公式求值，折叠 `_XLFN.` 与 `XdotY` 拼写后约 **438 个规范函数名**，并负责 `.xlsx` 读写（证据：[comparison-mbtexcel.md](comparison-mbtexcel.md) 的能力矩阵）。

但“算得对不对”缺少公共裁判。mbtexcel 的上游自述与门禁是 **excelize parity**：

- `README.mbt.md:6`：“A pure MoonBit library for reading and writing Microsoft Excel (XLSX) files. This is a port of the popular Go excelize library.”
- `README.mbt.md:397-416`：parity gate 指向 `../scripts/test_parity_gates.sh` 与 `../docs/excelize-parity.md`、`../docs/parity-commands.md`；这些文件**不在发布包内**。
- 发布包内**没有真实 Excel 答案键，也没有 `.xlsx` fixture**（包内 `*.xlsx` 计数为 0）。

“与另一个库一致”是有效的工程目标，但它不能推出“与 Excel 一致”：另一个库自身的语义偏差会被当成正确行为继承下来，而它的门禁不会报告这些偏差。本套件补的正是这一层——**一组由真实桌面 Excel 生成的答案键 + 一套公开的桶/归因规则 + 一个任何引擎都能实现的适配器契约**。裁判席上只有 Excel，MoonCalc 不在裁判席上。

## 2. Kit 构成

| 部件 | 位置 | 说明 |
| --- | --- | --- |
| 语料 schema | [`corpus/schema.md`](../corpus/schema.md) | `mooncalc-corpus/1`；多工作表 / 定义名称 / 整列整行 / 数组布局 / 随机性质为向后兼容扩展 |
| 答案键 | [`corpus/cases/`](../corpus/cases/) | 14,872 条，98 个 JSON 文件；来源、生成器与 SHA-256 见 [PROVENANCE.md](../corpus/cases/PROVENANCE.md) |
| 生成器（旧批） | [`corpus/excel/generate_corpus.bas`](../corpus/excel/generate_corpus.bas) + [`run_batch.ps1`](../corpus/excel/run_batch.ps1) | 桌面 Excel VBA：保留旧入口，新增 `GenerateCorpusBatch` 参数化批入口；驱动负责 COM 卫生与版本指纹 |
| 生成器（M9/M12 探针批） | [`corpus/probes/run_probes.ps1`](../corpus/probes/run_probes.ps1) / [`run_probes2.ps1`](../corpus/probes/run_probes2.ps1) + 对应 `*_to_corpus.py` | COM 逐例探针；v4 每例新建工作簿并记录完整文件版本；转换器只复制 Excel 结果，随函数性质记录不计算精确随机期望 |
| 桶与归因规则 | [`corpus/schema.md`](../corpus/schema.md) §比较策略 + 本文件 §2.2 | 精确/容差/性质/类型/解析/崩溃/不可比，全部单列 |
| 参考适配器 | [`examples/compare/`](../examples/compare/) | 独立 MoonBit 模块，**不 import mooncalc**，重写桶规则；已用于 mbtexcel 旧批差分 |
| 语义探针（单列） | [`corpus/probes/`](../corpus/probes/) | 历史 338 条 + M12 140 条 + M11 82 条；M12 转 128 条、M11 转 81 条答案键，探针本身不重复计入主分母 |

### 2.1 答案键与分母

- 生成环境：历史批为桌面 Excel 2024 版本 2610 / Build 16.0.20527.20196（zh-CN）；M12 起按 ADR 0010 使用 2611 / Build 20625，Q1 起按 ADR 0015 重钉文件版本 16.0.20625.20142。生成方式与逐文件指纹见 [PROVENANCE.md](../corpus/cases/PROVENANCE.md)。
- 分母构成：
  - 8 个函数族 spec 共 1,171 条 → 导出 1,169 条（2 条奇数参数 `IFS` 被 Excel 拒绝录入，见 `corpus/cases/logic.skipped.txt`）。
  - M8 refs 批 106 条 → 导出 103 条（3 条非法/重复定义名称被 Excel 拒绝录入，见 `corpus/cases/refs.skipped.txt`）→ **裁定后 98 条**（5 条移出：`INDIRECT`/`SUMSQ`/`COUNTBLANK` 超出当时 60 函数覆盖，1 条迭代关闭的环瞬态属非稳态；原答案键保留在 [`corpus/excluded/refs-out-of-subset.json`](../corpus/excluded/refs-out-of-subset.json)，不伪造、不计分）。
  - M9 数组批 238 条（`arrays.tsv`）→ 真实 Excel 导出 238/238（无拒录），全部转为主分母；M9 时点另有 239 条探针回放记录（236 通过：2 条 `SUM (` 有意分歧 + 1 条不稳定覆盖），仅存档，不改变本批 238 条。
  - M9.1 spill 引用批 25 条（`spill_ref.tsv`）→ 真实 Excel 导出 25/25（0 录入错误），其中 23 条当时转为主分母；`s12`/`s21` 依赖未注册的 `ROWS`，已在 M12 用等价动态/ CSE 探针收回。
  - SEQUENCE 批 75 条（`sequence.tsv`；sq001–sq064 新探针 + 复跑 p071–p079/q003/q004）→ 真实 Excel 导出 75/75（0 录入错误），全部转为主分母；SEQUENCE 已于 2026-11-21 注册。
  - M12 动态数组批 140 条（`dynamic.tsv`）→ Excel 2611 导出 135 条有效公式结果，5 条录入非法；128 条转主分母（14 条随机性质），5 条 Formula2 内联数组常量非稳态探针与 2 条 TRANSPOSE 交互另记 `dynamic.skipped.txt`。
  - M11 引用批 82 条（`m11.tsv`）→ Excel 2611 导出 81 条有效公式结果，1 条越界 R1C1 拒录；81 条全部转主分母。
  - S2 递归护栏批 72 条（8 形态×3 边界点×3 次独立工作簿运行）全部转主分母；3/4 参与体内 LET 边界按实机再标定。
  - S3 从全部 Q2 批次收回 66 条尚未入键的唯一 id；stable2/3 只作稳定性复跑，不重复计数。
  - S5 新增 286 条复审补正键：24 条语义重探、18 条 5/6 参递归、26 条历史重探、2 条排除重裁、135 条第五轮精确对账回收、1 条 CSE spill 回收、6 条空 TEXTSPLIT、3 条元数据 Range、16 条数值护栏、2 条 VDB 大期间、3 条分布护栏、11 条分布终止与 39 条端点/循环实机键。
  - 验收分母 = `corpus/cases/` 全部 98 个 JSON 文件的 14,872 条记录；拒录/排除不进入分母但逐条留证。
- 代表性当前文件指纹（2026-11-28 由仓库字节重算；完整清单见 PROVENANCE 与机器可读注册表）：

| 文件 | 条数 | SHA-256 |
| --- | --- | --- |
| `date.json` | 113 | `f408050cc8dd02a2a4adf50e2375d743f935825e48e8aa6331d823816820b9b4` |
| `dynamic.json` | 135 | `274dde4e04d43249bf1ee4819c772376af3d5509c54af81ea40cd41e4291af18` |
| `m11.json` | 81 | `589c85833350248dd7b3627d0957e1b836fdca4120d16aed8267b1bd4c454f99` |
| `arrays.json` | 261 | `6119c6fca8c17b7693c6d54580b07e8d120e39c1c5c673e024714f3553fb9471` |
| `generic.json` | 237 | `e7ee6fb5244a6d85f0eb4a8eba43698b5bede45d46e18a1d4e105badd04df88b` |
| `iter.json` | 18 | `e98782af9c0090c7de44b462e4c1ddf6a1ab0a052338bf7f74d350815ca68d9e` |
| `logic.json` | 101 | `c47adef20a1e1ed3af850a5c0d16451060221bf43b38a0d2a2b715f9bf08c99e` |
| `lookup.json` | 135 | `cc01ec452a429e9b3063a8f2e8b097242e243a64a454f688e3cc47379c14f47b` |
| `math.json` | 168 | `0418ab5950e31d63f96760c7e0601a7bac0c96768c01de48b947ce1f66813196` |
| `refs.json` | 98 | `1415b4da47ba0e7f197717f9636b2760ef85b6f92a437f6678e6467d82903eb7` |
| `sequence.json` | 75 | `e490fe012068be584cab61a57a747c9e4320010369b86cfc12db8bdfe8aa2abf` |
| `s2_recursion_guard.json` | 72 | `4ee55c8113c93c4148b832e34c4ef0abe57915db9b205dc262ba13fe1d4bfdae` |
| `s3_q2_reclaimed.json` | 66 | `410798d39414023116b3b792ef93a5f19c2b1d2a42acda84681caaa1491f9c5c` |
| `s5_review_reclaimed.json` | 24 | `3fc1e82567c3d1bba87aed140d173cc53395541d3e074d0deca58e0537911932` |
| `s5_recursion_extra.json` | 18 | `af0cbd1a85c8092a57f623d5e4f59f479ce649cb5a189a5e9592eacd5be7d587` |
| `s5_historical_reclaimed.json` | 26 | `c4f6f79759ea1fc62dc86d0da005badb3090e7923560acc47a923469c36c7bed` |
| `s5_exclusion_reclaimed.json` | 2 | `e3b9fa05877c0542e77bbe9ed126da65dc4cd724ccb2274c0f415dcfb961a360` |
| `s5_r5_reclaimed.json` | 135 | `87e7ffa1d9058b6e1e9b4be3a62ab2c42fa2884fd7435f76b7bd402849089e89` |
| `s5_r5_spill_reclaimed.json` | 1 | `a6f80f2d1ed6cc8381d869e06b7d4c47305e7bdee6547145773983d691ae7d4d` |
| `s5_textsplit_empty.json` | 6 | `419e4ed10b90e2b0ab5298392e91086e6ef77917ecc1c9c738b7d49ca02be065` |
| `s5_metadata_empty.json` | 3 | `c80d73de990acd8fbdfc443095f2322592c0ea42831828a3c2fed54527321935` |
| `s5_numeric_guards.json` | 16 | `4b5342efdd9328cb02e20dce9c9513643db90f148f108d069a1707e379f2c9ba` |
| `s5_vdb_large.json` | 2 | `15e6628ef66a6fb95a45f9d1087728a61b44d3c37f54d9e20f761016294d466f` |
| `s5_distribution_guards.json` | 3 | `e5e55d0d0dc5cfce659c968e32cc2923f2c07721300c06207364713ec52d7367` |
| `s5_distribution_termination.json` | 11 | `f3a62d82a6e089d43d5be53ebe8dde34be004fcde755a4d28c0392261d2d11ce` |
| `s5_endpoint_loops.json` | 39 | `9588a2a73179d0256cab8c22640183d9cd874e3d4b25993b006c8de8135c8617` |
| `stat.json` | 131 | `33b268f6924a43ffc9de3656c8c2150e57fe1f595b6165a6219363b0e7ad5465` |
| `text.json` | 266 | `53cb234ed7670ccf57de134517e91cf7e7f6aea6083abc0d04fab1d0797532ce` |

> 探针侧指纹（同一时点重算）：`corpus/probes/spill_ref.tsv` `7aa2e6c7ebd1337e68f708fd5a925ee0ec07d29dfd7bbdf382729bc1587be69c`、`spill_ref.results.json` `f1a64bf01a27a6299f314ebf5bfd87828926e96f28d2946d722104efc445ca6d`、`arrays_to_corpus.py` `a417664757f5c6f997d7053bd3d26a041dd11d5420f9ea3f91ff1dffcc6146d5`、`sequence.tsv` `a17a127634b5ddeba676c435584e9911d1cd8aba8cfde45b20f222a0966ddcd7`、`sequence.results.json` `7bda9408a906616b96e65a837e5ad4e85391ba551c1b2fc1af9a49fdf70b1638`、`sequence.results.json.meta.json` `a306589b6804161cfbe77caac7ea8884e40aed34637efc4235cbacc1ddc81f94`、`sequence_to_corpus.py` `c7596799717a8c7c383a944c81ed185fc05f4128d60d0f42d9cb4ed3b9dbe868`、`run_probes.ps1`（v3）`6c0f849de7f0e8d7925dec5f088b723b3f61977e0601498deb393aac8f09de44`；`arrays.tsv` `09831d1b802dd8aa83a5559c4f0638a35f36e040f145651380c2b74f2567052c`、`arrays.results.json` `5fde606afa4ea9375bc51e83664bb8db4decc38c40d940689c665e5613b6a078`。M9/M9.1 历史批由 v1/v2 生成，v3 的独立指纹见 PROVENANCE。

> 注：[PROVENANCE.md](../corpus/cases/PROVENANCE.md) 的逐文件表记录首次导出批次；其中 `iter.json` 一行写的是 17:09 的旧哈希 `49c146b3…`，该文件在 17:33 因控制组用例重生成（见该文件「M7 裁定记录」），以上表为重算后的仓库字节。其余 cases 文件（含 M8/M9/M9.1/SEQUENCE 新增批）与各自 PROVENANCE 节一致。该旧哈希行属于源文档的已知滞后；本套件不改动已冻结的答案键，当前重算值以本节及末尾 S5 补充为准。

### 2.2 桶规则（分类顺序即优先级）

| 桶 | 判定 | 计通过？ | 说明 |
| --- | --- | --- | --- |
| `match` | 值与类型精确相等（数值按 Double） | ✅ | 默认要求 |
| `excel-precision` | 数值相对差 ≤ `1e-14` | ✅ | Excel/VBA 只能以 15 位有效数字序列化答案，此量级是表征差 |
| `clock-tolerance` | 带 `clock` 标签且同记录注入 `now`，数值绝对差 ≤ `clock-tol`（默认 `1e-6` 天） | ✅ | `now` 由生成器在同一次重算中捕获 |
| `surrogate-representation` | 文本按孤代理对归一后相等 | ✅ | VBA 把半代理对序列化为 U+FFFD |
| `complex-precision` | `IM*` 复数文本实部/虚部绝对差均 ≤1e-12 | ✅ | 近零分量跨库尾差（ADR 0013） |
| `financial-solver-tolerance` | 7 个白名单财务标签存在对应真实函数调用且数值绝对差 ≤1e-8 | ✅ | Excel 迭代求根/余额差分精度（ADR 0014） |
| `bessel-legacy-approximation` | 顶层 `BESSELI`/`BESSELJ`/`BESSELK`/`BESSELY` 调用且数值相对差 ≤1e-6 | ✅ | Excel legacy Bessel 近似误差，实测最大 4.728e-07（ADR 0026） |
| `random-property` | 随机结果的形状/范围/整数性/分布性质满足 `property` | ✅ | ADR 0011；不混入 match |
| `random-property-mismatch` | 随机性质不满足 | ❌ | 单列失败并保留实际值 |
| `numeric-tolerance` | 相对差介于 `1e-14` 与 `tol`（默认 `1e-9`）之间 | ❌ | 单列计失败，避免把“差不多”混进通过 |
| `value-mismatch` | 同类型、值不同 | ❌ | |
| `type-mismatch` | 类型不同（含“应得错误却得数值”） | ❌ | |
| `parse-error` | 被测引擎拒绝解析/求值该公式 | ❌ | 适配器需保留引擎原始错误文本 |
| `engine-crash` | 进程崩溃（信号） | ❌ | 适配器需先定位到单条记录再归因，避免整批中断 |
| `clock-no-injection` | 带 `clock` 标签，但引擎无时钟注入 API | ❌（不计通过） | **不可比不冒充通过**：即使宿主时钟偶然一致也不改桶 |

相对差定义：`rel_diff(a,b) = |a-b| / max(|a|,|b|)`，零尺度视为相等。所有失败必须落桶并写入 `failures[]`（`id` / `formula` / `tags` / `expected` / `actual` / `bucket` / `detail`），**不设“其他”桶**。

### 2.3 归因字段

报告另带 `attribution`，用于披露“引擎能力”而不是给通过率注水：

- `attribution.clock`：`tagged_records` 33、`exact_matches_if_compared` 9；说明引擎无注入、`NOW`/`TODAY` 读宿主时钟、该桶不计通过。
- `attribution.iteration`：`tagged_records` 18、`with_settings` 17；说明迭代设置可存但求值单趟，结果如实记录。
- `by_source` 区分 `excel-desktop`（权威）与 `manual`（过渡，非权威）；对外指标只用前者。

## 3. 适配器契约（接入自己的引擎）

参考实现是 [`examples/compare/`](../examples/compare/)（约 1,200 行 MoonBit，只依赖被测引擎、`moonbitlang/x` 与 core）。它刻意不 import MoonCalc、不复用 MoonCalc 的比较代码——桶规则是独立重写的第二实现。

### 3.1 硬性要求

1. **独立**：适配器不得 import `buguoshixc/mooncalc`，不得调用其 bench/比较代码；只调用被测引擎的公开 API。
2. **逐条隔离**：每条记录新建工作簿/求值上下文；记录之间不共享状态（定义名称、工作表、迭代设置都要在记录结束后清理/丢弃）。
3. **写入 grid**（与 [`corpus/schema.md`](../corpus/schema.md) 一致）：JSON 数字 → 数值；字符串 → 文本（含文本型数字）；`true`/`false` → 布尔；`null` → 空白；`{"formula":"=..."}` → 公式；`{"error":"#N/A"}` → 错误值。`SHEET!A1` 键创建命名工作表，`[Book.xlsx]SHEET!A1` 注入外部缓存；裸 `A1` 键写主表；`names` 写入名称存储，`sheetOrder`/`referenceStyle`/`date1904` 按记录设置。
4. **答案格**：把 `formula` 原样写入固定单元格（参考实现写主表 `ZZ1`；主表名 `MoonCalcMain`，若记录本身占用该名则改名），调用**单格求值入口**（参考实现 `Workbook::calc_cell_typed`）。M9 数组记录带 `anchor`/`array`，需要引擎提供宿主格与 CSE/dynamic 入口；参考适配器尚未扩展，故 mbtexcel 对照仍只覆盖旧批 1,267。
5. **值态映射（五态）**：number / text / bool / error / blank（`None` 视为 blank）；blank 归一为数值 0 与 harness 一致；错误按 `#...#` 字符串名比较。
6. **分类**：按 §2.2 顺序判定；容差可用 `--tol` / `--clock-tol` 覆盖并写入报告。
7. **时钟**：引擎支持注入时用记录的 `now`；不支持 → `clock-no-injection`，不得计通过。
8. **迭代**：记录带 `iter` 时，按 `max_iterations`/`max_change` 求值；引擎若“存设置但求值不读”，如实计失败并在 `attribution.iteration` 披露。
9. **崩溃**：单条记录崩溃时，适配器应二分/隔离到该记录并记 `engine-crash`，不让整批中断。
10. **随机性质**：记录带 `property` 时按 `random-range` 检查实际形状、数值区间/开闭、整数性及可选均值/不同值数量；通过记 `random-property`，不得把随机采样写成 match。

### 3.2 第三方接入步骤

1. 复制 `examples/compare/` 或自写适配器（只需要被测引擎的“建工作簿 + 写格 + 单格求值”三件事）。
2. 把 `--corpus` 指向本仓库的 `corpus/cases`（只读）。
3. 输出报告 JSON，字段至少包含：`engine`（名称/版本/工具链）、`total`、`passed`、`failed`、`rate`、`tolerances`、`buckets`、`by_source`、`by_tag`、`failures`、`attribution`、`rerun`（确切命令）。
4. 用同一桶规则与 [`corpus/reports/real.json`](../corpus/reports/real.json)（MoonCalc 的 14,872/14,872）对照；差异逐条归因。
5. 报告放在你自己的仓库/发布页即可；套件不要求注册、授权或联系维护者。

### 3.3 复跑命令（2026-11-18 已实跑验证）

```bash
export PATH="$HOME/.moon/bin:$PATH"

# 1) 被测引擎（示例：MoonCalc 自身，14,872/14,872）
bash scripts/run-bench.sh

# 2) 第三方引擎（示例：mbtexcel 0.3.2，独立适配器；写 _build，不覆盖权威报告）
mkdir -p _build/conformance
(cd examples/compare && moon run --target native . -- \
  --corpus ../../corpus/cases \
  --report ../../_build/conformance/mbtexcel.json)
```

期望输出（mbtexcel 0.3.2）：`total=1267 passed=1023 failed=244`，桶计数 `match 1019`、`excel-precision 3`、`surrogate-representation 1`、`value-mismatch 106`、`type-mismatch 99`、`parse-error 4`、`engine-crash 2`、`clock-no-injection 33`。

**不要**把 `--report` 指向 `corpus/reports/mbtexcel.json`：权威报告只由维护者在确认结果后更新；日常复跑写 `_build/` 即可。

### 3.4 已接入引擎

| 引擎 | 通过 | 失败 | 通过率 | 覆盖 |
| --- | --- | --- | --- | --- |
| 桌面 Excel（判官/答案键生成者） | 14,872 | 0 | 100% | 全部答案键 |
| MoonCalc（本仓库） | **14,872** | 0 | **100%** | 桶：13,840 match + 851 excel-precision + 70 bessel-legacy-approximation + 65 financial-solver-tolerance + 41 random-property + 3 clock-tolerance + 1 surrogate + 1 complex-precision |
| mbtexcel 0.3.2（参考适配器） | 1,023 | 244 | 80.74% | **旧 1,267 条**；桶分解见 §3.3；33 条时钟不可比；数组批未纳入（适配器待扩展） |

语义探针另计：M9 时点 239 条有效探针中 MoonCalc 236 通过（2 条 `SUM (` 有意分歧 + 1 条不稳定覆盖探针，历史记录）；M9.1 的 25 条 spill 引用探针中 23 条当时转主分母，s12 已在 M12 收回，s21 在第五轮用 20142 CSE 重探收回；SEQUENCE 75 条、M12 128 条、M11 81 条、M10–M34、Q1–Q3、S2/S3/S5 收回键已进入主分母。历史澄清/研究/复跑探针不重复计入主分母；处置账合计 4,833 条，其中 `probe-dispositions.json` 承载 216 条历史澄清记录；当前 14,872 条包含全部已收录答案键。

**复跑核验（2026-11-18）**：用上述命令重跑 mbtexcel 适配器，`total`/`passed`/`failed`/`buckets`/`by_source` 与权威报告逐项一致，失败 id 集合与按 id 的桶完全一致；唯一变化是 33 条 `clock` 记录的 `actual` 值（宿主时钟，报告已在 `attribution.clock` 声明）。这条“除时钟外可复现”的性质由适配器自身保证，不是维护者的口头承诺。

## 4. 边界与诚实声明

- **判官是采样行为，不是规范**：历史答案键来自桌面 Excel 2024（2610 / 16.0.20527.20196 / zh-CN），M12 起来自 2611 / Build 20625；Q1 起重钉文件版本 16.0.20625.20142（ADR 0010/0015）。套件只声称“与对应钉死版本一致”；不同版本/区域设置可能存在差异。
- **覆盖是当前里程碑，不是终点**：当前 510 注册＝498 已实现＋12 书面降级，含 M8/M11 引用、M9/M9.1 数组/spill、M12 动态数组与 M13 双纪元/locale；无已注册但未实现函数。完整终点见 [ADR 0009](adr/0009-full-conformance-endpoint.md)。
- **不可比单列**：33 条时钟记录在无注入引擎上记为 `clock-no-injection`，不计通过；5 条越界/非稳态旧用例移出分母并保留原答案键；M12 的 7 条方法学/后续里程碑探针记入 `dynamic.skipped.txt`。探针不重复计入主分母。
- **不评性能、文件 IO、格式**：套件只回答“公式结果是否与 Excel 一致”。与 excelize parity 是不同目的，不互斥，也不替代。
- **“生态首个”的范围**：截至 2026-11-18，在我们可核验的公开 MoonBit 包/仓库范围内，这是首个以真实 Excel 答案键为唯一裁判的公开验收套件。若有更早的公开套件，欢迎指出，我们改口径——这句话本身也应被当作可证伪的声明。
- **许可**：本仓库 MIT；答案键由 Excel 行为生成，可自由用于验收与回归。

## 5. 复核清单

```bash
# 语料指纹（与 §2.1 表对照）
sha256sum corpus/cases/*.json

# 报告指纹（权威报告，随仓库入库）
sha256sum corpus/reports/real.json corpus/reports/mbtexcel.json corpus/reports/mbtexcel-probes.json
# real.json              86957ab823d58561606c717f8ff06790130837e2a0a5b004f9c87c3d6941813d
# mbtexcel.json          94e46b1a398cfe8a91ab51326db72716bd6bfe29c07fe1fd95d6eac2486a9178
# mbtexcel-probes.json   c4f73e49ea69e39d743b3ae981ec0a631ab14b0dbe94687a22f5b200a6e5fd90

# 本套件自身的数字：MoonCalc 14,872/14,872；mbtexcel 1,023/1,267（旧批，§3.3 命令）
```

## 6. 相关文档

- 语料 schema 与桶规则：[`corpus/schema.md`](../corpus/schema.md)
- 来源、生成器、逐文件指纹与裁定记录：[`corpus/cases/PROVENANCE.md`](../corpus/cases/PROVENANCE.md)
- 桌面 Excel 生成步骤：[`corpus/excel/README.md`](../corpus/excel/README.md)
- 参考适配器与方法说明：[`examples/compare/README.md`](../examples/compare/README.md)
- mbtexcel 差分全文（能力矩阵 / 口径继承 / 架构能力）：[`docs/comparison-mbtexcel.md`](comparison-mbtexcel.md)
