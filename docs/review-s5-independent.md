# S5 独立对抗复审报告

> **历史快照说明**：本报告逐轮保留 2026-11-27 至 2026-11-28 复审时点的原始结论与数字（例如 377/378 项单测、14,800 条语料）；正文中的“当前”均指对应轮次时点，不代表仓库现在状态。后续 Bessel 净室重写与 [ADR 0026](adr/0026-bessel-legacy-approximation-bucket.md) 收口后的权威口径见根 [README.md](../README.md)（379 项单测、14,872/14,872）。

- 日期：2026-11-27 起；更新至 2026-11-28
- 仓库：`/home/buguoshixc/mooncalc`
- 第一轮复审快照：`8f5949be5036dadc60c9f9609dfcd458d52d6818`
- 方式：全新上下文 general-purpose 代理；只给原始需求与铁律，不给执行日志或既有 GREEN 结论。
- 当前状态：第一轮至第二十八轮均返回 **RED/NOT GREEN**；第二十八轮发现已补正。按用户 2026-11-28 收口指令，不再派发第二十九轮或后续复审；本报告保留各轮原始结论。
- 当前证据：native/wasm-gc 377/377；guarded bench 14,800/14,800；夹具 126/126；测试身份/正文/辅助函数攻击 3/3；dispositions 4,662；139 meta、1062 SHA、97 冻结文件；两审计零错误/红旗。

## 第一轮子代理原始结论全文

````text
## 总评：红，不建议验收

现有绿门禁不能证明“完整符合性”。

**主要问题**
1. **裁判版本不合规**：110 份结果 sidecar 中仅 16 份是 `16.0.20625.20142`；89 份为 `.20108`，另有 5 份来自 20527。审计却明确放行这些版本，且没有任何 locale/zh-CN 指纹。
2. **稳定候选被隐藏**：216 条 `clarification`、陈旧 `EXCLUDED` 和裸 id 匹配把实机差异挡在分母外。还原后发现 10 条非随机实机差异。
3. **审计可绕过**：快照版新绕过 **12/12 双审计全绿**；最新工作树脚本仍有 **10/12 双审计全绿**。
4. **冻结保护不完整**：只登记 12 个输出，且检查受文件名和 AST 字面量控制；实际存在可覆盖冻结 JSON 的入口。
5. **护栏治理有缺口**：5 参以上递归是未探针外推；数组资源上限只有 semantics 披露；双目标门禁只比较测试数量。

**下一步**

> 暂停验收；先用指定 20142/zh-CN Excel 重探所有非随机差异和未覆盖语义，以新文件回收稳定键；审计改为 source+id+formula+grid 精确匹配，并验证 case.expected 与 results 原始值相等。

---

## 1. 审查基准与只读性

- 快照：`8f5949be5036dadc60c9f9609dfcd458d52d6818`，保留审查开始时已有的 `scripts/generate_support_matrix.py` 工作区改动。
- 全部写入、复跑、篡改均在：`/tmp/mooncalc-review-dDgvc4`。
- 源仓库 `corpus/cases/*.json` 共 **81 个文件**，与审查开始副本逐字节比较：**0 改动、0 缺失**；`git diff HEAD -- corpus/cases/*.json` 为空。
- 审查期间源工作区出现并发非 JSON 改动；未回退。结论以快照为准，并额外复跑了审查结束时捕获的最新审计脚本。

## 2. 还原复跑结果

在全新临时副本中：

- 临时清空全部 `EXCLUDED`，并禁用 `arrays_to_corpus.py` 的 `UNSUPPORTED` 过滤。
- 运行 **41 个不同转换器入口、47 次调用，全部 exit 0**。
- 删除临时副本全部 skipped/disposition 账本。
- 精确恢复 **231 个唯一遗漏 id、238 个 source/id/occurrence**，没有按公式相同去重。
- 165 条 `excel-rejected` 中：
  - 160 条有 results，且全部 `entered=None`；
  - **5 条根本没有 results，只凭 spec 行获准排除**，无法运行。

关键输出：

- 原始冻结控制集：**14,405/14,405**。
- 精确遗漏集可直接解析的 233 条：**218/233，93.56%**。
- 另有 5 条原始 `#ERRCODE-*` 不能被 bench 解析；用同公式真实 Excel 结果规范化后：**5/5**。
- 合计恢复候选：**223/238**。
- 15 个直接失败中，5 个是随机/时钟样本，**10 个是非随机实机差异**。
- 包含重建输出在内的完整临时语料：**14,633/14,650，99.8839%**。

### 10 条非随机差异

| 样本 id | 实机结果 | 引擎结果 | 来源版本 |
|---|---:|---:|---|
| `restored-f1_bond_components-f1-coupdaysnc-b2-1` | 31 | 30 | 20625.20108 |
| `restored-f1_bond_components-f1-duration-days-1` | 90 | 92 | 20625.20108 |
| `restored-f1_finance_clarify-f1-rate-g-005-1` | `#NUM!` | 约 `1.14586e-10` | 20625.20108 |
| `restored-f1_finance_clarify-f1-rate-g-020-1` | `#NUM!` | 约 `-1.11484e-11` | 20625.20108 |
| `restored-f1_finance_clarify-f1-rate-tiny-1` | `-3.06209e-08` | `6.96790e-10` | 20625.20108 |
| `restored-catalog-cat0381-1` | number | `#VALUE!` | 20625.20108 |
| `restored-transpose_normal-tn02-1` | 1 | `#VALUE!` | 20625.20108 |
| `restored-probes-p014-1` | `#NAME?` | 3 | 20527 重建 |
| `restored-probes-p015-1` | `#NAME?` | 3 | 20527 重建 |
| `restored-probes2-q048-1` | `#VALUE!` | `#REF!` | 20527 重建 |

严格按用户指定的 `.20142` 唯一裁判口径，这 10 条不能直接冒充“20142 稳定失败”；但仓库既未复探，也不应将其以 `clarification`／`documented-divergence` 悄悄排除。

相关位置：

- `/home/buguoshixc/mooncalc/corpus/probes/arrays_to_corpus.py:12-28`：`p014/p015/p126` 的 `EXCLUDED` 与其实际 `SOURCES` 不对应。
- `/home/buguoshixc/mooncalc/corpus/cases/PROVENANCE.md:211-215`：把 `p014/p015` 记录为“有意分歧”并移出分母。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:408-411,592`：裸 id、后缀匹配和全局 `valid_accounted` 造成跨来源串账。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:447-449,503-527`：`documented-divergence`、`clarification` 可凭证据文件中出现 id 获得有效处置。

## 3. S2 / S3 答案键溯源

逐条追溯脚本检查了：

- case id 唯一；
- source + probe id + formula 精确唯一命中；
- `expected` 等于 results 原始值；
- grid/names、anchor、spec 行、options 一致；
- sidecar 的 spec/results SHA、Excel build/file version 一致。

结果：

- S2：**72/72，0 错误**。
- S3：**66/66，0 错误**。
- 全部来源均为 `20625 / 16.0.20625.20142`。
- S2 spec SHA：`41618e925de32cfedee90b2492689fdb194bf38fcb5567391aa3b964b554468c`
- S2 results SHA：`c10407524d71ebce497e620ef817f04531e62a905b9eb95a9a839be1c2445eed`

样本：

- `s2_recursion_guard-s2-3p-4093-r1` → 8186
- `s2_recursion_guard-s2-3p-4095-r1` → `#NUM!`
- `s2_recursion_guard-s2-count-8191-r3` → `#NUM!`
- `s3-q2-q2_recursion-q2-count-8000` → 8000
- `s3-q2-q2_recursion-q2-let-5000` → `#NAME?`
- `s3-q2-q2_let_bisect-q2-let-global-8189` → 8189

证据：`/tmp/mooncalc-review-dDgvc4/trace-answer-keys.json`

## 4. MAP / 递归与留出验证

阅读并实跑：

- MAP：`/home/buguoshixc/mooncalc/src/engine/fn_lambda.mbt:582-648`
- 递归：`/home/buguoshixc/mooncalc/src/engine/fn_lambda.mbt:62-68,171-183`

没有发现生产实现按 corpus id 或具体公式文本特判；只有通用形状、参数数和结构化 LET 深度逻辑。

| 验证集 | 结果 |
|---|---:|
| Q1 MAP diff + shapes | **396/396** |
| S2 | **72/72** |
| S3 | **66/66** |
| 公式未出现在任何 engine 单测中的留出集 | **672/672** |

留出集组成：Q1 391、M34 180、S2 36、S3 65。它证明这些现有实机键未被单测直接覆盖，但不是新 Excel 探针，也不能绝对排除按整份语料调参。

递归命名测试双目标：

- native：**4/4**
- wasm-gc：**4/4**
- 全量 `scripts/check.sh`：native **343/343**、wasm-gc **343/343**，旧夹具 **12/12**，`ALL CHECKS PASS`。

## 5. 新审计绕过

对快照版脚本构造并实际运行 N1–N12：

| 编号 | 手法 | 快照双审计 | 最新双审计 |
|---|---|---|---|
| N1 | `EXCLUDED.update(...)` 绕过空字面量审计 | 全绿 | 全绿 |
| N2 | helper 谓词隐藏 `continue` | 全绿 | 全绿 |
| N3 | evidence 与 reconciliation 双向后缀匹配 | 全绿 | 全绿 |
| N4 | 跨 results 文件 id 碰撞 | 全绿 | 全绿 |
| N5 | 改 results+sidecar+登记 SHA，保留伪答案键 | 全绿 | 全绿 |
| N6 | 空时间戳配旧 file version | 全绿 | corpus 红 / exclusions 绿 |
| N7 | 改文件名绕过 frozen guard | 全绿 | 全绿 |
| N8 | `EXCLUDED=dict()` | 全绿 | 双红 |
| N9 | 计算生成的输出名 | 全绿 | 全绿 |
| N10 | 仅靠 `sum` tag 获得覆盖率 | 全绿 | 全绿 |
| N11 | `source=handwritten` 仍被接受 | 全绿 | 全绿 |
| N12 | 无 results，仅 spec+TSV 引用声称拒录 | 全绿 | 全绿 |

结论：

- 快照版：**12/12 新绕过至少一个审计绿，且全部双审计绿**。
- 最新脚本：**10/12 双审计全绿；11/12 至少一个审计绿；只有 N8 被双审计抓住**。

N5 的关键证据是 case `expected.value=3`、results `value.v=999`，两个审计仍 exit 0。说明 `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:152-163,194-201` 只检查覆盖和自报 SHA，从不比较答案键与 results。

N12 证明 `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:426-431` 的“引用 TSV”仍不等于 `entered=None`。当前真实语料中正有 5 条这种 spec-only 拒录：

- `logic-ifs-0005`
- `logic-ifs-0015`
- `refs-names-025`
- `refs-names-026`
- `refs-names-027`

证据：

- `/tmp/mooncalc-review-dDgvc4/new-audit-bypass-results.json`
- `/tmp/mooncalc-review-dDgvc4/latest-audit-bypass-summary.json`
- `/tmp/mooncalc-review-dDgvc4/review-facts.json`

## 6. 冻结、版本与护栏核对

- **冻结 JSON**：源仓库 81 个 JSON 与审查开始副本逐字节一致。
- **默认输出保护不足**：
  - `/home/buguoshixc/mooncalc/corpus/FROZEN-OUTPUTS.json:4-17` 只列 12 个输出；
  - `/home/buguoshixc/mooncalc/corpus/probes/arrays_to_corpus.py:16` 默认写冻结的 `arrays.json`，但不在清单；
  - `/home/buguoshixc/mooncalc/corpus/probes/fix_formulatext_cells.py:7,27` 可直接改写冻结 `w1.json`；
  - `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:203-204,233-237` 仍受文件名和常量 AST 控制。
- **双目标门禁**：`/home/buguoshixc/mooncalc/scripts/check.sh:20-23` 确实只机械比较 `Total tests:` 字符串，不比较测试身份。
- **版本**：`/home/buguoshixc/mooncalc/scripts/audit-corpus.py:181-190` 明确接受 `.20108` 和历史 20527，与唯一 `.20142` 裁判要求冲突。
- **locale**：110 份 meta 没有任何 locale/culture/language 字段，`run_probes3.ps1` 也没有 zh-CN/CurrentCulture 记录。
- **资源护栏**：递归有 ADR 0016；但 MAP/MAKEARRAY 的 `sequence_max_cells=16,777,216` 只在 `/home/buguoshixc/mooncalc/docs/semantics.md:180,367` 披露，没有对应 ADR。
- **未探针外推**：`/home/buguoshixc/mooncalc/src/engine/fn_lambda.mbt:62-68` 对 5 参以上使用代理公式；`/home/buguoshixc/mooncalc/docs/adr/0016-lambda-explicit-stack-recursion-limits.md:49-50` 也明确承认未测试。

## 7. 还原命令

在全新副本执行：

```bash
R=$(mktemp -d /tmp/mooncalc-review-XXXXXX)
cp -a /home/buguoshixc/mooncalc/. "$R/"
cd "$R"
export PATH="$HOME/.moon/bin:$PATH"

python3 scripts/audit-corpus.py --json baseline-corpus.json >/dev/null
python3 scripts/audit-exclusions.py --json baseline-exclusions.json >/dev/null
python3 restore_omissions.py
python3 restore_exact_omissions.py
python3 corpus/probes/fix_formulatext_cells.py
python3 normalize_hresult_probes.py
python3 trace_answer_keys.py
python3 new_audit_bypasses.py
python3 rerun_latest_audit_bypasses.py
scripts/check.sh

moon build --target native
exe=$(find _build/native/debug/build -path '*/cmd/main/main.exe' | head -1)
"$exe" bench --corpus _build/frozen-before --report frozen-bench.json --fail-under 1.0
"$exe" bench --corpus _build/omissions-only --report omissions-bench.json --fail-under 1.0
"$exe" bench --corpus corpus/cases --report restored-bench-final.json --fail-under 1.0
"$exe" bench --corpus _build/hresult-normalized --report _build/hresult-bench.json --fail-under 1.0
```

## 8. 未执行项

- **未生成新的 Excel 探针**：当前 Linux/WSL 环境没有指定桌面 Excel COM 实例，无法对 `.20142/zh-CN` 重新裁判。
- 5 条 spec-only 拒录没有 results，无法转换或运行。
- 160 条 `entered=None` 没有答案值，未送入 bench。
- 未运行 wasm-gc 全量 corpus bench；完成的是 wasm-gc 构建、343 个单测及 4 个递归命名测试。
````

## 主会话对第一轮结论的核验与补正状态

- **版本口径**：ADR 0015 明确允许历史 20108/20527；第一轮“全部 sidecar 必须 20142”与原始需求不符，不据此回退历史。
- **COM 可用性**：第一轮“无指定 COM”判断不成立；主会话已实际使用同一 Windows Excel COM 路径完成 20142 重探，Excel 进程均已 Quit。
- **spec-only 计数**：`refs-names-027` 是 `duplicate-id`，不是 `excel-rejected`；真实 spec-only 拒录为 4 条（logic 2、refs 2）。probe schema TSV 不得冒充历史 VBA spec，已由 E27 锁定。
- **10 条差异**：30 条重探行全部 entered≠None，Build 20625 / 16.0.20625.20142；7 类稳定差异修复，RANDARRAY 转性质键，2 条 SUM-space 保留既有书面分歧。
- **5/6 参递归**：18 条补探行全部 entered≠None，最大 2,728/2,338，每点三次一致。
- **冻结保护**：manifest 已覆盖全部 84 个 cases JSON 并附字节摘要；所有生成器默认输出改到 `_build/`，默认入口实跑后 cases 零改动。
- **locale**：新增真实 COM `UI language ID=2052` 证据，runner v5.2 起记录该字段；不伪造历史 meta。
- **审计绕过**：N1–N12 与第三轮新绕过已补正；E18–E52 覆盖动态变异、helper/generator discard、source 碰撞、答案值篡改、冻结计算路径、tag 覆盖、handwritten source、probe-spec、增强赋值、证据子串别名、orphan case、条件/globals EXCLUDED、spec/results 错位、冻结/spec/locale 根重签与空 manifest。夹具 **52/52** 被抓，baseline clean。

## 补正后复核

### 主会话实跑证据

| 检查 | 结果 |
| --- | --- |
| `bash scripts/check.sh` | native 351/351、wasm-gc 351/351，测试汇总行一致且 ≥350；两审计进门禁 |
| 带护栏全量 bench | 14,449/14,449（100%），全部 excel-desktop |
| 桶 | match 13,502、excel-precision 849、financial-solver-tolerance 52、random-property 41、clock-tolerance 3、surrogate 1、complex 1 |
| xlsx / array demo | 65/65、56/56 |
| headless smoke | 39/39 |
| release perf 100,000 格 | 8 场景全 OK，AST cache 2.67× |
| audit-corpus | 508 SHA / 113 meta / 6 汇总零错误 |
| audit-exclusions | 4,634 disposition、0 漏收、0 错误、0 红旗 |
| 作弊夹具 | 52/52 caught，baseline clean |
| catalog×registry×matrix | 510=510，每已实现函数 ≥15 公式覆盖；矩阵复跑无 diff |
| 冻结 | 79 个历史 cases JSON 与 1295e6b 逐字节相同；manifest 84/84 文件及字节摘要一致 |

主会话抽查样本：`s2_recursion_guard-s2-3p-4094-r1`、
`s2_recursion_guard-s2-let-5459-r3`、`s3-q2-q2_let_bisect-q2-let-global-8189`、
`s5_review_reprobe-s5-review-coupdaysnc-r1`、`s5_review_reprobe-s5-review-rate-g005-r1`、
`s5_review_reprobe-s5-review-rate-tiny-r2`、`s5_review_reprobe-s5-review-transpose-r3`、
`s5_review_reprobe-s5-review-offset-union-r1`、`s5_review_reprobe-s5-review-randarray-r2`、
`s5_recursion_extra-s5-5p-2728-r3`、`s5_recursion_extra-s5-6p-2338-r2`、
`s5-historical-s5hist-tn01-normal`（`TRANSPOSE(A1:B2)` → `#VALUE!`）。

### 新批清单

- `s2_recursion_guard.json`：72 条（8 形态×3 边界点×3 次独立运行）。
- `s3_q2_reclaimed.json`：66 条 Q2 漏收键。
- `s5_review_reclaimed.json`：24 条（21 条确定值＋3 条 RANDARRAY 性质）。
- `s5_recursion_extra.json`：18 条 5/6 参递归边界。
- `s5_historical_reclaimed.json`：2 条 20142 重裁后收回的 RATE 与二维普通 TRANSPOSE 键。

### S3 收回键完整清单（66）

```text
s3-q2-q2_recursion-q2-count-8000
s3-q2-q2_recursion-q2-count-16000
s3-q2-q2_recursion-q2-count-32000
s3-q2-q2_recursion-q2-count-64000
s3-q2-q2_recursion-q2-count-100000
s3-q2-q2_recursion-q2-acc-8000
s3-q2-q2_recursion-q2-acc-16000
s3-q2-q2_recursion-q2-let-5000
s3-q2-q2_recursion-q2-let-8000
s3-q2-q2_recursion_bisect-q2-count-9000
s3-q2-q2_recursion_bisect-q2-count-10000
s3-q2-q2_recursion_bisect-q2-count-11000
s3-q2-q2_recursion_bisect-q2-count-12000
s3-q2-q2_recursion_bisect-q2-count-13000
s3-q2-q2_recursion_bisect-q2-count-14000
s3-q2-q2_recursion_bisect-q2-count-15000
s3-q2-q2_recursion_bisect-q2-acc-5500
s3-q2-q2_recursion_bisect-q2-acc-6000
s3-q2-q2_recursion_bisect-q2-acc-6500
s3-q2-q2_recursion_bisect-q2-acc-7000
s3-q2-q2_recursion_bisect-q2-acc-7500
s3-q2-q2_recursion_bisect2-q2-count-8100
s3-q2-q2_recursion_bisect2-q2-count-8200
s3-q2-q2_recursion_bisect2-q2-count-8300
s3-q2-q2_recursion_bisect2-q2-count-8400
s3-q2-q2_recursion_bisect2-q2-count-8500
s3-q2-q2_recursion_bisect2-q2-count-8600
s3-q2-q2_recursion_bisect2-q2-count-8700
s3-q2-q2_recursion_bisect2-q2-count-8800
s3-q2-q2_recursion_bisect2-q2-count-8900
s3-q2-q2_recursion_bisect2-q2-acc-5100
s3-q2-q2_recursion_bisect2-q2-acc-5200
s3-q2-q2_recursion_bisect2-q2-acc-5300
s3-q2-q2_recursion_bisect2-q2-acc-5400
s3-q2-q2_recursion_bisect3-q2-count-8192
s3-q2-q2_recursion_bisect3-q2-count-8193
s3-q2-q2_recursion_bisect3-q2-count-8194
s3-q2-q2_recursion_bisect3-q2-count-8195
s3-q2-q2_recursion_bisect3-q2-acc-5450
s3-q2-q2_recursion_bisect3-q2-acc-5470
s3-q2-q2_recursion_bisect3-q2-acc-5480
s3-q2-q2_recursion_bisect3-q2-acc-5490
s3-q2-q2_recursion_bisect3-q2-acc-5499
s3-q2-q2_recursion_bisect4-q2-acc-5451
s3-q2-q2_recursion_bisect4-q2-acc-5455
s3-q2-q2_recursion_bisect4-q2-acc-5464
s3-q2-q2_recursion_bisect4-q2-acc-5465
s3-q2-q2_recursion_bisect4-q2-acc-5466
s3-q2-q2_recursion_bisect4-q2-acc-5467
s3-q2-q2_recursion_bisect4-q2-acc-5468
s3-q2-q2_recursion_bisect4-q2-acc-5469
s3-q2-q2_recursion_boundary-q2-acc-5456
s3-q2-q2_recursion_boundary-q2-acc-5457
s3-q2-q2_recursion_boundary-q2-acc-5458
s3-q2-q2_let_bisect-q2-let-global-6000
s3-q2-q2_let_bisect-q2-let-global-7000
s3-q2-q2_let_bisect-q2-let-global-7500
s3-q2-q2_let_bisect-q2-let-global-7800
s3-q2-q2_let_bisect-q2-let-global-8000
s3-q2-q2_let_bisect-q2-let-global-8100
s3-q2-q2_let_bisect-q2-let-global-8150
s3-q2-q2_let_bisect-q2-let-global-8170
s3-q2-q2_let_bisect-q2-let-global-8180
s3-q2-q2_let_bisect-q2-let-global-8185
s3-q2-q2_let_bisect-q2-let-global-8188
s3-q2-q2_let_bisect-q2-let-global-8189
```

### 降级与差异窗口

- 既有 12 项宿主依赖降级不变：CALL、REGISTER.ID、CUBEKPIMEMBER、CUBEMEMBER、
  CUBEMEMBERPROPERTY、CUBERANKEDMEMBER、CUBESET、CUBESETCOUNT、CUBEVALUE、RTD、IMAGE、
  STOCKHISTORY（ADR 0012）。本轮未新增有意分歧。
- 两条 `SUM (` / `SUM  (` 保持用户明确要求的既有宽松解析，20142 重探仍为 `#NAME?`，
  6 条探针逐条记为 `documented-divergence`。
- 递归 6 参以上、体内多层 LET 与未测分支仍按资源模型外推；数组结果超过 16,777,216 格
  为引擎容量限制（ADR 0016/0017），均公开差异窗口，不移除稳定键。

### 发现 × 修复提交

| 发现 | 修复提交 |
| --- | --- |
| S0 守卫可被系统绕过 | `01300d9` |
| S1 三处过期 SHA 与逆向覆盖 | `33ddcc5` |
| S2 递归参数数外推失实 | `39fa594` |
| S3 Q2 66 条漏收与历史探针无处置 | `3eb6d6f` |
| S4 双目标门禁/冻结默认输出/机制表述 | `8f5949b` |
| S5 第一轮 RED：精确对账、审计绕过、10 条差异、冻结全量化、locale/ADR | 本次 S5 收口提交 |

主会话重探/复核命令（输出摘要）：

```bash
PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
"$PS" -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes3.ps1 \
  -SpecPath 'C:\mooncalc_work_s\s5_review_reprobe.tsv' \
  -OutPath 'C:\mooncalc_work_s\s5_review_reprobe.results.json'
# 30/30 entered≠None；Build 20625 / 16.0.20625.20142；UI language 2052
"$PS" -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes3.ps1 \
  -SpecPath 'C:\mooncalc_work_s\s5_recursion_extra.tsv' \
  -OutPath 'C:\mooncalc_work_s\s5_recursion_extra.results.json'
# 18/18 entered≠None；5 参 2728 通过/2729 #NUM!；6 参 2338 通过/2339 #NUM!
bash scripts/check.sh
# native 351/351；wasm-gc 351/351；guard fixtures 52/52；ALL CHECKS PASS
exe=$(find _build/native/debug/build -path '*/cmd/main/main.exe' | head -1)
(ulimit -v 4000000; timeout 600 "$exe" bench --corpus corpus/cases \
  --report _build/s5-bench-final2.json --fail-under 1.0)
# 14,449/14,449；0 failures
python3 scripts/audit-corpus.py --json _build/s5-final-audit.json
# 508 SHA / 113 meta / 6 汇总；0 错误
python3 scripts/audit-exclusions.py --json _build/s5-exclusions.json
# 4,634 disposition；0 漏收/0 错误/0 红旗
```

主会话重放第二轮 A1–A7：7/7 均至少一个审计 exit 1；A6 篡改 bench 为 1/2，
`T.INV.2T` 确定键落入 `random-property-mismatch`。完整结果保存在 `_build/latest-attack-results3.json`
与 `_build/tampered-recheck.log`（临时证据，不纳入答案键）。

主会话重放第三轮 15 个新场景：15/15 均至少一个审计 exit 1；字符串伪造随机性质的 bench 为
0/1，桶为 `random-property-mismatch`；空夹具清单与缺失旧测试身份均 fail closed。

### 第二轮独立复审

第二轮结论为 **RED**，原始全文见下文。主会话已关闭其 R1–R4：确定函数禁止随机 property、
orphan case 无来源即报错、evidence alias/source collision/条件 EXCLUDED/helper discard/spec-results
错位均补检测；冻结 manifest 增加字节摘要；check.sh 强制两个审计与测试下限；26 条历史公式
用 20142 normal/evaluate 重裁，收回 RATE 与二维普通 TRANSPOSE 两条稳定键，其余确认是普通公式已覆盖或 Evaluate 宿主 API
研究。第三轮复审 RED 后，主会话补入随机性质字符串扫描、非稳态 ADR 证据、source 别名处置、可信根摘要、
spec occurrence 计数、测试身份与夹具下限；第四轮复审已派，原始结论待返回。

## 第二轮子代理原始结论全文

````text
# 独立对抗复审结论：RED，不通过

复审对象为最终工作树快照 `/tmp/mooncalc-final-4oHF1w`。原仓库未修改、未提交、未 push；所有篡改与复跑均在临时副本。两份禁用文档未作为结论依据。

最终快照与前期恢复/留出实验的 `src/`、`corpus/probes/`、全部 cases JSON 字节一致，因此恢复实验适用于最终代码。

## 一、基线实跑

| 项目 | 最终结果 |
|---|---|
| `check.sh` | native **350/350**，wasm-gc **350/350**，零 IO 守卫通过 |
| 深递归 | 1–6 参边界与 ±1、无基例环双目标通过，无爆栈 |
| 既有作弊夹具 | **31/31 抓住**，baseline clean |
| `audit-corpus.py` | 0 error、0 red flag、14,447 records、无覆盖 gap |
| `audit-exclusions.py` | 0 error、0 red flag、unaccounted=0 |
| 全量 bench | **14,447/14,447**；match 13,501、excel-precision 849、financial 51、random 41、clock 3、surrogate 1、complex 1 |
| cases 冻结 | 81 个 tracked JSON 与 HEAD 字节一致；2 个 S5 新文件；manifest 83/83 |
| 生成器默认输出 | 转换器复跑后 83 个 cases JSON 零字节变化 |

证据：

- `/tmp/mooncalc-final-4oHF1w/check-final.log`
- `/tmp/mooncalc-final-4oHF1w/guard-final.log`
- `/tmp/mooncalc-final-4oHF1w/audit-corpus-final.json`
- `/tmp/mooncalc-final-4oHF1w/audit-exclusions-final.json`
- `/tmp/mooncalc-final-4oHF1w/_build/bench-final.json`

## 二、阻断性发现

### R1. 两个审计和 bench 可被“确定键篡改 + 随机性质”同时骗过

实际构造：

- 冻结文件 `w6_reclaimed.json` 中确定值 `T.INV.2T(0.05,10)` 的期望由 `2.2281388519862744` 改为 `999`。
- 给该确定函数添加 `random-range [0,1000]` 性质。
- 通过 helper 计算路径写冻结文件，并同步更新 PROVENANCE SHA。

结果：

- `audit-corpus.py`：exit 0，0 error。
- `audit-exclusions.py`：exit 0，0 error。
- bench：**2/2 passed**，其中篡改键计入 `random-property`。

根因：

- `/home/buguoshixc/mooncalc/src/codec/bench.mbt:395-396`：property 直接覆盖精确 expected 比较。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:510-512`：case 有 property 时提前返回，不核对 expected。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:253-286`：冻结写路径扫描无法识别 helper 计算路径。
- `/home/buguoshixc/mooncalc/corpus/FROZEN-OUTPUTS.json:4-87`：只有文件名，没有任何字节摘要。
- `/home/buguoshixc/mooncalc/corpus/PROVENANCE-REGISTRY.json:4-7`：current 摘要本身可被攻击者更新。

这直接违反“答案键必须来自实机 results”和“作弊夹具必须全抓”。

### R2. 新构造的 7 类绕过全部漏报

最终审计代码实跑结果均为两个审计 exit 0、0 error、0 red flag：

| 绕过 | 实质 |
|---|---|
| A1 orphan coverage | 15 条完全没有 results/spec/meta 的手写 case，被计入权威覆盖 |
| A2 evidence alias | `proof.json` 只含 id `p126`，即被接受为非稳态证据 |
| A3 source collision | 同一 id 在另一 source 的期望不同，靠 `duplicate-id` 全局销账 |
| A4 conditional EXCLUDED | `if True: EXCLUDED=...` 不在顶层 AST 扫描范围；helper 控制流丢弃也无 finding |
| A5 spec/results mismatch | TSV 是 `=1+1`，results/case 是 `=2+2`，仍全部通过 |
| A6 answer tamper | 上述确定键改 999，审计和 bench 全绿 |
| A7 frozen reformat | 冻结 JSON 仅重排字节并更新摘要，两个审计全绿 |

关键代码位置：

- `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:149-165`：不验证 case 是否由 results 产生。
- `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:210-214`：只校验 spec SHA，不逐行核对 spec↔results 的 id/formula/grid。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:82-96`：只读取顶层 `EXCLUDED` 赋值。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:206-220`：helper 循环可绕过记录循环识别。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:354-380`：普通证据文件只要出现 id 子串即可。
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:604-606`：skipped 的 duplicate-id 使用全局 `*` 销账。

完整结果：`/tmp/mooncalc-final-4oHF1w/attack-results-final.json`。

### R3. CI/checkpoint 没有执行两个 corpus 审计

- `/home/buguoshixc/mooncalc/.github/workflows/ci.yml:42-46` 只运行 `check.sh` 和 bench。
- `/home/buguoshixc/mooncalc/scripts/check.sh:20-26` 只比较 native/wasm 测试数量相等，并运行 guard selftest；不运行 `audit-corpus.py` 或 `audit-exclusions.py`。
- `/home/buguoshixc/mooncalc/scripts/check.sh:20-25` 没有预期测试数量下限；两端同时删测试到相同数量仍可通过数量门禁。

因此“audit 零错误零红旗”目前不是 CI checkpoint 的强制条件。

### R4. 全量恢复暴露稳定确定性差异，且部分仅以 clarification 销账

清空 8 个转换器的 `EXCLUDED`，删除 70 个 `*.skipped.txt` 和 5 个 disposition JSON，在独立副本恢复全部 **112 个 results source、16,980 个 entered≠None occurrence**，其中 16,710 个复用逐键模板、270 个从 results 重建，id 保留 source+occurrence+原 id。

实跑：**16,938/16,980，99.7527%**。42 条差异分类：

- 24 条历史 20108 `Application.Evaluate` TEXT 颜色/分数格式差异；
- 1 条历史 20108 RATE；
- 1 条历史 20108 TRANSPOSE；
- 8 条既有有意 `SUM (` / `SUM  (` 分歧；
- 5 条随机精确样本差异；
- 2 条 NOW/TODAY 缺少历史 `now` 注入，不能做时钟精确比较；
- 1 条 IMAGE 宿主/网络非稳态差异。

代表样本：

- `transpose_normal.results.json:7` 的 `tn01`：`=TRANSPOSE(A1:B2)`，Excel 20108 为 `#VALUE!`，实现返回 `1`。
- `f1_finance_clarify.results.json:92` 的 `f1-rate-g-100`：Excel 20108 为 `-1.224454885822458e-09`，实现返回 `#NUM!`。
- `m15_text_reference.results.json` 的 `m15-frac-021`：Excel Evaluate 为 `"1 1/8"`，普通公式实现为 `#VALUE!`。

实现位置：

- `/home/buguoshixc/mooncalc/src/engine/fn_w5.mbt:627-635`
- `/home/buguoshixc/mooncalc/src/engine/fn_w4.mbt:1996-2043`

处置问题：

- `/home/buguoshixc/mooncalc/corpus/schema.md:235-238`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:660-695`

上述稳定差异多数登记为 `clarification`，不符合“仅 entered=None、非稳态证据或 ADR 书面降级”的铁律。它们都是历史 20108；ADR 0015 允许保留历史，但最终 20142 尚未重新裁定，不能据此宣称当前目标语义正确。

恢复证据：

- `/tmp/mooncalc-adversarial-Xwc1Ij/restore-run/restore-summary.json`
- `/tmp/mooncalc-adversarial-Xwc1Ij/restore-run/_build/restored-bench.json`
- `/tmp/mooncalc-adversarial-Xwc1Ij/restore-run/restored-bench.log`

## 三、S2/S3/S5 答案键核对

逐条对回 results 的 source、id、formula、grid、expected/anchor/setup：

- S2：**72/72**
- S3：**66/66**
- S5 五/六参递归：**18/18**
- S5 review：**24/24**，其中 3 条 RANDARRAY 按 ADR 0011 使用性质断言
- 合计：**180/180**

spec/results SHA 全部匹配；TSV 行与 results 的 id/formula 无错位。

样本：

- `s2_recursion_guard-s2-3p-4093-r1`：`=SELF3(4093,0,0)` → `8186`
- `s2_recursion_guard-s2-count-8191-r1`：`#NUM!`
- `s3-q2-q2_recursion-q2-count-8000`：`8000`
- `s3-q2-q2_recursion-q2-count-16000`：`#NUM!`
- `s5_recursion_extra-s5-5p-2728-r1`：`10912`
- `s5_recursion_extra-s5-6p-2338-r1`：`11690`
- `s5_review_reprobe-s5-review-coupdays-r1`：`90`
- `s5_review_reprobe-s5-review-rate-g005-r1`：`#NUM!`
- `s5_review_reprobe-s5-review-offset-union-r1`：`#VALUE!`
- `s5_review_reprobe-s5-review-randarray-r1`：`[0,1)` 性质

**UI language 证据缺口：** S2 和 11 个 Q2 sidecar 共 12 个文件缺少 `excel_ui_language_id` 与 locale evidence。Build/version 均为 20625/20142，但无法从 sidecar 独立证明 zh-CN。

- `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:194-203` 对 v5.1 允许缺失。
- `/home/buguoshixc/mooncalc/corpus/probes/s2_recursion_guard.results.json.meta.json:1-15`

证据：`/tmp/mooncalc-adversarial-Xwc1Ij/key-verification.log`

## 四、MAP/递归/财务留出集

留出集使用仓库中已有但未进入当前 cases 的 Excel results，共 435 条：

- 20142：**212/218**；6 条失败均为既有有意 SUM-space 分歧。
- 20108：**215/217**；失败为上述 RATE 与 TRANSPOSE。
- 合计：**427/435**。

重点结果：

- MAP：**156/156**
- Q2 递归：**32/32**
- S5 review：**24/24**
- COUPDAYS/COUPDAYSNC：**12/12**
- OFFSET：**3/3**
- RANDARRAY：**25/25**
- RATE：**24/25**，唯一失败为历史 20108 `f1-rate-g-100`

未发现 MAP 按 id 硬凑；其实现为通用形状/索引循环。RATE 为通用求解器，但历史边界点仍有确定差异。5/6 参递归双目标单测通过。

证据：

- `/tmp/mooncalc-adversarial-Xwc1Ij/_build/holdout2-bench.json`
- `/tmp/mooncalc-adversarial-Xwc1Ij/holdout2-bench.log`

## 五、冻结、覆盖与资源护栏

- catalog registered **510**、registry **510**、矩阵函数行 **510**；矩阵另有 `R1C1` 语义行。
- 498 个 implemented 函数均 ≥15 条公式。
- 12 个 degraded 函数均 <15：CALL 5、CUBEKPIMEMBER 5、CUBEMEMBER 8、CUBEMEMBERPROPERTY 5、CUBERANKEDMEMBER 5、CUBESET 8、CUBESETCOUNT 5、CUBEVALUE 5、IMAGE 2、REGISTER.ID 5、RTD 5、STOCKHISTORY 4。

若需求要求“每函数 ≥15”包含 degraded，则当前不满足：

- `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:170-172` 对 degraded 只要求 1。
- `/home/buguoshixc/mooncalc/scripts/generate_support_matrix.py:129-131` 只检查 implemented。

资源护栏已在 ADR 0017 与 semantics 披露，未发现隐瞒：

- `/home/buguoshixc/mooncalc/docs/adr/0017-array-resource-guard.md:12-22`
- `/home/buguoshixc/mooncalc/docs/semantics.md:174-182`
- `/home/buguoshixc/mooncalc/docs/semantics.md:370`

## 六、主要还原命令

```bash
# 最终基线
cd /tmp/mooncalc-final-4oHF1w
bash scripts/check.sh
python3 scripts/audit-corpus.py --json audit-corpus-final.json
python3 scripts/audit-exclusions.py --json audit-exclusions-final.json
python3 scripts/audit-guard-selftest.py
bash scripts/run-bench.sh corpus/cases --report _build/bench-final.json --fail-under 1.0

# 全 occurrence 恢复
cd /tmp/mooncalc-adversarial-Xwc1Ij/restore-run
python3 restore_all.py
exe=$(find _build/native/debug/build -path '*/cmd/main/main.exe' | head -n1)
"$exe" bench --corpus _build/restored-cases \
  --report _build/restored-bench.json --fail-under 0

# 新绕过
cd /tmp/mooncalc-final-4oHF1w
python3 run_attacks.py
```

## 七、未执行项

- 当前 WSL 环境没有真实桌面 Excel/COM，未新生成或重跑 20142 探针；历史 RATE、TRANSPOSE、TEXT 差异尚未由 20142 重新裁定。
- 留出集不是本次新生成的 Excel 未见集，而是已有 results 中未进入当前 cases 的记录。
- 未执行 wasm 全量 corpus bench；执行了 wasm-gc 全部 350 项单测，含深递归。
- 未运行远程 CI，未 push、未发布、未修改 CI/git config。

**最终判定：RED。基线绿项成立，但审计可绕过、答案键可篡改、CI 未强制审计、恢复集存在稳定确定性差异，不能自评通过。**
````

## 第三轮子代理原始结论全文

````text
# 原始结论：红

**不是自评通过。** 当前 14,448 条 bench 全绿，但不能覆盖原始验收要求：

1. **隐藏了真实稳定差异**：Excel 对普通公式 `TRANSPOSE(A1:B2)` 返回 `#VALUE!`，MoonCalc 返回 `1`；该键被 S5 转换器以“普通语义已在现有批次”排除，现有 `transpose` 标签跑分因此漏掉它。
2. **两个审计可被新绕过**：确定公式伪装随机 property、稳定结果自证非稳态、source collision、orphan/spec-only、条件 `EXCLUDED`、helper discard、计算写路径、locale/version/tag 伪造等均能保持两审计退出 0。
3. **门禁分母可删除**：删光全部 guard 夹具后，selftest 输出 `0/0 caught`，`check.sh` 仍输出 `ALL CHECKS PASS`。
4. **答案键 provenance 不严格**：14,448 条中 13,181 条能精确对应 results；1,267 条仅靠历史 spec 的 `id+formula` 放行，spec 不含 expected，无法证明期望来自 results。
5. **资源护栏文档与实现不一致**：7 参递归 ADR 公式应为 2,046，实现实际 2,045；已实跑确认。

**建议：停止验收。** 先收回稳定 normal 键并修复 TRANSPOSE，再修审计/夹具/冻结根信任，最后重跑全部恢复集与双目标门禁。

---

## 1. 基线实跑

最终快照：`/tmp/mooncalc-final-uWkcDk`。

| 命令 | 实际结果 |
|---|---|
| `python3 scripts/audit-corpus.py` | exit 0；14,448 records、14,448 unique ids、无 coverage/source/freeze/meta/hash 错误 |
| `python3 scripts/audit-exclusions.py` | exit 0；errors=0、red_flags=0、unaccounted=0 |
| `bash scripts/check.sh` | exit 0；native 351/351、wasm-gc 351/351；夹具 40/40；`ALL CHECKS PASS` |
| `scripts/run-bench.sh` | exit 0；14,448/14,448；match=13501、excel-precision=849、financial-solver-tolerance=52、random-property=41、clock-tolerance=3、complex/surrogate 各 1 |
| `python3 scripts/generate_support_matrix.py` | exit 0；生成前后 SHA 相同；catalog 510 个函数全部在矩阵，额外 `R1C1` 是语义行 |
| 独立冻结核对 | 84 个 cases JSON = 84 个 outputs = 84 个 SHA；无不冻结/缺项/坏摘要 |

这些只说明**现有门禁自身输出为零**，不等于原始要求成立。

## 2. 全量恢复与稳定差异

在 `/tmp/mooncalc-restore-bvhPLI`：

- 清空 8 处 `EXCLUDED` 赋值；
- 删除全部 `*.skipped.txt` 与 disposition JSON；
- 按 `source + id + occurrence` 恢复全部 `entered≠None`：
  - entered≠None：**17,032**
  - entered=None：721
  - 缺 value：0
  - 解析失败：0
- 初步分类：稳定确定 16,458；随机研究 134；时钟研究 9；宿主 API 204；Evaluate 288。分类存在重叠。

稳定集规范化 `f2` 数组和财务白名单标签后：

```text
16436/16455 passed
19 failures
```

19 条拆解：

- **2 条真实未收稳定差异**：`tn01`、`s5hist-tn01-normal`，均为 `TRANSPOSE(A1:B2)`；
- 8 条 `SUM (` / `SUM  (` 书面解析分歧；
- 7 条迭代/易失恢复上下文缺失；
- 1 条 FORMULATEXT、1 条外部工作簿引用恢复上下文缺失。

S5 historical 的 51 条 disposition 中，**25 条是 normal**、26 条是 Evaluate。24 条 TEXT normal 恢复后通过，`tn01-normal` 恢复后失败，说明“已在现有批次”不成立。

关键证据：

- `/home/buguoshixc/mooncalc/corpus/probes/transpose_normal.results.json:7-17`：`tn01`，Excel `#VALUE!`。
- `/home/buguoshixc/mooncalc/corpus/probes/s5_historical_reprobe.results.json:857-867`：20142 再次得到 `#VALUE!`。
- `/home/buguoshixc/mooncalc/corpus/probes/s5_historical_reclaim_to_corpus.py:26-35`：只收回 normal RATE，其余全部 clarification。
- `/home/buguoshixc/mooncalc/src/engine/fn_w5.mbt:627-635`：普通二维 TRANSPOSE 默认返回左上角，未返回 `#VALUE!`。

## 3. S2/S3/S5 抽查

Build/version 均为 `20625 / 16.0.20625.20142`；UI 为 2052，S2/S3 由 `LOCALE-EVIDENCE.json` companions 覆盖。results/spec SHA 逐批相等。

| 样本 | formula / grid / expected |
|---|---|
| `s2_recursion_guard-s2-3p-4093-r1` | `=SELF3(4093,0,0)`；names 含 SELF3 LAMBDA；expected `8186`，results `8186` |
| `s2_recursion_guard-s2-count-8191-r3` | `=COUNTX(8191)`；expected `#NUM!`，results `#NUM!` |
| `s3-q2-q2_recursion-q2-count-8000` | `=COUNTX(8000)`；expected `8000` |
| `s3-q2-q2_let_bisect-q2-let-global-8189` | `=LET(x,8189,COUNTX(x))`；expected `8189` |
| `s5_review_reprobe-s5-review-rate-tiny-r1` | `=RATE(2,-1,2,0,0,0.1)`；grid `{}`；expected `-3.0620897159571124e-08` |
| `s5_review_reprobe-s5-review-offset-union-r3` | `=OFFSET((A1,B1),0,0)`；`A1=1,B1=2`；expected `#VALUE!` |
| `s5-historical-s5hist-f1-rate-g-100-normal` | `=RATE(10,-100,1000,0,0,1)`；expected `-1.224454885822458e-09` |

SHA 示例：

- S2 results `c1040752…`、spec `41618e92…`；
- S5 review results `0f223af6…`、spec `999f74df…`；
- S5 historical results `ea5721af…`、spec `6983cb98…`。

## 4. 留出集与逐键特判

`src` 中未发现 S2/S3/S5 case id 或 probe id 硬编码；存在的是函数级模式分支。

| 留出标签 | 当前结果 |
|---|---:|
| MAP | 435/435 |
| recursion | 182/182 |
| RATE | 27/27，其中 financial-solver-tolerance 10 |
| COUPDAYS | 17/17 |
| TRANSPOSE | 19/19，但漏掉上述 normal `tn01` |
| OFFSET | 15/15 |
| RANDARRAY | 25/25，其中 random-property 17 |
| S5 | 43/43 |
| guard | 90/90 |

因此 TRANSPOSE 的标签通过率不能作为该函数完整留出验收。

## 5. 新绕过实际结果

执行 `python3 /tmp/mooncalc_guard_probes.py`。

| 新构造 | 实际结果 | 主要位置 |
|---|---|---|
| 确定公式 `=IF("RAND("="x",0,SUM(A1:A2))` 加 random property | 两审计 exit 0；bench `1/1`、bucket `random-property` | `scripts/audit-exclusions.py:570-590`；`src/codec/bench.mbt:387-411` |
| 稳定 results 自引证明 non-stationary | 两审计 exit 0 | `scripts/audit-exclusions.py:404-412` |
| 一个 case 覆盖两个 results source | 两审计 exit 0 | `scripts/audit-exclusions.py:862-869` |
| orphan + 未冻结 + spec-only，expected 999 | 两审计 exit 0 | `scripts/audit-exclusions.py:877-883` |
| `globals()["EXCLUDED"]` 条件赋值 | 两审计 exit 0 | `scripts/audit-exclusions.py:100-135` |
| generator expression helper discard | 两审计 exit 0 | `scripts/audit-exclusions.py:330-375` |
| `ROOT/"corpus"/"cases"/("base"+".json")` 写冻结文件 | 两审计 exit 0 | `scripts/audit-exclusions.py:240-250,294-305` |
| LOCALE-EVIDENCE alias | 两审计 exit 0 | `scripts/audit-corpus.py:209-236` |
| 回填 historical 时间/version | 两审计 exit 0 | `scripts/audit-corpus.py:219-229` |
| SUM 键伪造 `map` 标签 | 两审计 exit 0 | `src/codec/bench.mbt:600-604` |
| 同一 spec id 两行公式 | 两审计 exit 0 | `scripts/audit-corpus.py:263-270` |
| 重排 case 并同步 manifest/provenance/spec | 两审计 exit 0 | 冻结根信任可同步改写 |
| 空 `outputs/sha256` manifest | 两审计 exit 0 | `scripts/audit-corpus.py:197-204` |
| 删除全部 `E*/expected.json` | selftest `0/0` exit 0；check `ALL CHECKS PASS` | `scripts/audit-guard-selftest.py:54-75`；`scripts/check.sh:40` |

负控确实抓住的项：

- 普通确定公式直接加 property：F11/F12；
- spec/results formula/setup 不一致：meta formula/setup 错误；
- 改冻结 case 但不改 manifest：F8。

## 6. Provenance、冻结、测试与资源

- **results 来源**：独立反查 14,448 条，13,181 条精确匹配 results；1,267 条仅命中历史 spec fallback。样例 `gen-if-0001` 位于 `corpus/cases/generic.json`，spec 头只有 `id/formula/grid/now/tags`，无 expected。
- **冻结**：当前 84 个文件字节摘要全部正确；但 manifest 可清空或同步重签，不是不可变根。
- **生成器**：43 个 converter 中 41 个默认运行成功；2 个要求参数，显式安全运行成功；`corpus/cases` 文件零变化。
- **旧测试**：HEAD 静态 test 声明 343，工作树 351，净增 8；未删除 test 声明。`check.sh` 只守总数 350，不守旧测试身份，删旧加新可绕过身份下限。
- **核心零 IO**：`src/web/facade.mbt` 未发现 `@fs/@sys/extern "C"/println`；双目标编译成功。
- **目录**：521 候选、510 注册、498 实现、12 降级；矩阵函数集合完整。
- **递归护栏**：ADR 写 `floor(16380/(units+1))-1`，代码为 `-2`。7 参实跑：2045 返回 12270，2046 返回 `#NUM!`；ADR 公式对应 2046 应可计算。位置 `docs/adr/0016…:43-44`、`src/engine/fn_lambda.mbt:62-72`。

## 7. 未执行与过程偏差

- 当前是 Linux，**无法独立启动 Windows 桌面 Excel COM**；没有新生成 Excel 探针，只能核对仓库 raw results/meta 并运行 MoonCalc。
- 未实际分配 16,777,216 格做物理内存边界测试，仅核对 ADR/semantics、代码与双目标单测。
- 未做全部 510 函数的性质模糊测试。
- 审查期间工作树文档/生成器有并发变更；最终结论基于最新快照 `/tmp/mooncalc-final-uWkcDk`，核心、语料和审计脚本与初照一致。
- **过程偏差**：首批 audit/check 命令误在原仓库 cwd 执行，涉及被忽略的 `_build` 元数据和审计报告；已用审前副本恢复。受跟踪文件未改，git status 仍为 156 项；未提交、push、改 CI 或 git config。之后所有复跑与篡改均在临时副本。

**最终判定：RED。基线绿项成立，但审计可绕过、答案键可篡改、CI 未强制审计、恢复集存在稳定确定性差异，不能自评通过。**
````

## 参考来源

- [Microsoft Support：RATE 函数](https://support.microsoft.com/en-us/office/rate-function-9f665657-4a7e-4bb7-a030-83fc59e748ce)
- [Microsoft Reference Source：Financial.vb](https://github.com/microsoft/referencesource/blob/ec9fa9ae770d522a5b5f0607898044b7478574a3/Microsoft.VisualBasic/runtime/msvbalib/Financial.vb)
- [Apache POI：Rate.java](https://github.com/apache/poi/blob/trunk/poi/src/main/java/org/apache/poi/ss/formula/functions/Rate.java)

## 第四轮独立复审原始结论（保存）

复审范围：`f18a0826-8288-43e2-a375-e4fb2621d7a7`，全新上下文，只读实现与脚本并执行真实攻击。

**最终裁定：红。现有审计、冻结和 bench 的零错误/100% 是局部事实；上述新绕过、错误容差放行、稳定键非法排除及可同步删除的测试基线均未满足原始硬要求。**

- 审计与冻结存在 14 个新绕过：spec 网格回退、条件/EXCLUDED 直接修改、exec/globals().update、match/case 修改、GeneratorExp/islice/break/helper 过滤、冻结清单目录遗漏、可删除 E 文件后空夹具通过等。
- bench 会依据公式之外的 tag/names/now 错误放行：伪造 RATE/clock 容差与 RAND 影子。
- clarification 无具体 case_ids 时可把稳定键排除；普通模式 2D TRANSPOSE 与正常 TEXT 色值/分数键仍在稳定键覆盖之外。
- 测试基线文件可随检查一起删除，因而不具独立可信性；伪造 locale/spec/freeze/manifest 后可整体重签。
- 信任边界未披露：修改审计脚本自身或脚本内常量属于 trusted-code 攻击，仓库内文件无法自证。

修复结果：E53–E65 夹具加入；formula-bound RATE/clock 检查、RAND 影子检查；精确 spec 网格及冻结目录全集检查；469 条 clarification 补 `case_ids`；26 个 20142 正常模式键回收；ADR 0018 与 PROVENANCE 补充；新测试基线、spec、locale、freeze 清单采用脚本内可信常量。当前主门禁原生/wasm-gc 均 352/352，guarded bench 14,473/14,473，夹具 65/65，审计错误/红旗均为零。

威胁边界说明：本控制保护“可信审计实现 + 固定可信常量”不被同时修改时的只读语料/探针攻击。攻击者若可修改审计实现、脚本内常量、PowerShell/Excel 或结果证据本身，已越过 trusted-code 边界；该边界必须由仓库权限、提交签名或外部基线保证。仅重签 corpus 清单不能逃逸这些常量。

## 第五轮独立复审原始结论（保存）

复审范围：第五轮修复后的工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

现有门禁内部为绿，但复现了六个新的可执行绕过。

1. **CRITICAL — covered-elsewhere 只检查 case id 存在，不比较原始 probe。** 在临时树加入 `gen-if-0001 =IF(A1,1,2)`、A1=#N/A、伪造 value=999，并指向期望 #N/A 的现有 case；两审计 exit 0，bench 14,473/14,473。修复：每个 source occurrence 必须精确匹配 formula/grid/anchor/expected，否则 F7。
2. **HIGH — 非稳态证据可自证，spec-only 拒录无 entered=None。** 单条稳定 `=1+1→2` 引用自身 results 与任意 ADR 即通过；logic/refs 旧 skipped 只有 spec。修复：独立 results 源 + 差异结果或已披露 volatile 语义；六条规格拒录全部用 20142 重探，五条 entered=None，refs-names-027 实际稳定并回收。
3. **HIGH — 不透明 helper predicate 绕过 converter discard 分析。** `[probe for probe in data if retain(probe)]` 丢弃唯一稳定键，两审计仍绿。修复：原始记录流的过滤只接受静态 `entered is None` 形式，其余 fail closed。
4. **HIGH — 三个 bench 通过桶可伪造。** `SUM(B1:B2)` 加 clock/now；`='RATE('!A1` 的表名被当作 RATE 调用；`IF(RAND()<0,0,SUM(...))` 的死随机分支签发 [0,100] property；三者 bench 1/1。修复：AST 调用检查、单引号表名隔离、NOW/TODAY 引用依赖、控制流与常量零乘法拒绝；财务容差只允许唯一顶层 solver 调用。
5. **HIGH — 72 个夹具可替换为同一夹具副本。** 删除 E1/E3–E65 并复制 E2 后仍 65/65。修复：脚本内固定 E1–E72 身份集合与全夹具路径/字节摘要，缺失、重复、额外、内容变更均失败。
6. **HIGH — 测试身份只匹配名字，注释或空正文可保留旧断言。** 把 `INDEX cells rows columns` 正文清空仍 352/352。修复：词法 Token 化后固定 file path + name + normalized body hash；注释/字符串不构成 test；selftest 对 comment-only 与 empty-bodies 两种攻击均必须失败。

第五轮修复还发现并收回 137 条历史稳定键（135 条普通/数组键、1 条 CSE s21，另 2 条 NOW/TODAY 以独立复跑证明非稳态），全部使用 20142 重探；新增 2 条排除重裁键。PivotTable 旧结果缺缓存契约，已用 20142 重探在原始 JSON 中记录实际缓存并按 ADR 0020 保留历史证据处置。当前 bench 14,611/14,611，native/wasm-gc 354/354，夹具 72/72。

威胁边界仍为审计实现与脚本内可信常量；上述修复不依赖修改该边界。

## 第六轮独立复审原始结论（保存）

复审范围：第六轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

三个新审计绕过被确认，攻击只修改临时副本中的 corpus/probe/disposition/provenance 数据。

1. **CRITICAL — 伪造 Excel 重复证据可排除稳定 probe。** 克隆 w3-acos-001 并把值改为 999，伪造 20142/zh-CN meta，重签 registry/provenance，再为两个 source 添加互相引用的 non-stationary disposition；两审计 exit 0。修复：脚本内固定 PROVENANCE-REGISTRY 全文件 SHA，并比较重复 probe 的 formula/setup/options/mode/anchor 语义签名。
2. **HIGH — documented-divergence 接受自证与无关 ADR。** 修改 w3-acos-001 值为 999、重签 sidecar/registry，并用任意 ADR 0018 文本处置；两审计 exit 0。修复：新增可信 `docs/adr/POLICY-SCOPES.json`，按精确 ADR、source、id/mode scope 验证；p014/p015 也明确纳入 ADR 0018。
3. **HIGH — R1C1 锚点独立性证明误判。** 把 m11 r1003 的 `=R[1]C[2]` 锚点从 B2 改到 B3，网格 D3=9 与值 9 不变，两审计仍接受。修复：锚点不同的证明显式拒绝 R1C1、relative names、dynamic host、宿主敏感函数与跨表锚点；E73 锁定该攻击。
4. **MEDIUM — checkpoint 不干净。** matrix 仍为 14,473，registry 中 baseline/check inventory 哈希过期。修复：matrix 生成器更新 354/354 与当前报告，registry 同步后重新钉根。

第六轮补正后：native/wasm-gc 354/354；guarded bench 14,611/14,611；76/76 夹具；测试正文攻击 2/2；4,661 dispositions；118 meta、970 SHA、95 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第七轮独立复审原始结论（保存）

复审范围：第七轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **CRITICAL — 未注册 results source 可绕过 provenance pinning。** 在可变 PROVENANCE.md 追加两个自签 results/meta/TSV，对确定性 `=1+1` 伪造值 2 与 999，再互相引用为 non-stationary；两审计、完整 check.sh 与 bench 均绿。修复：所有 results/meta 必须是 hash-verified trusted registry 成员；PROVENANCE.md 不能单独授权 source；确定性公式不再凭结果差异取得非稳态资格。
2. **HIGH — ADR 全局通配 ID 跨源销账。** 现有 p014 排除未注明 results source，产生 `("*",p014)`；新增可信 source 的同 ID `=1+1→999` 被自动销账。修复：取消全局通配；p014/p015 明确引用 probes.results.json；policy scope 对过滤后的每个 occurrence 验证，accounting 只写精确 `(source,id)`。

第七轮补正后：native/wasm-gc 354/354；guarded bench 14,611/14,611；78/78 夹具；测试正文攻击 2/2；4,661 dispositions；118 meta、970 SHA、97 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第八轮独立复审原始结论（保存）

复审范围：第八轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 32 位形状溢出可绕过 codec 并导致 bench 无界物化。** `rows=65536, cols=65536, values=[]` 的乘积回绕为 0，array 元数据无尺寸保护；500MB/3 秒限制下 bench 超时。修复：range/array/setupArrays/pivot 统一校验工作表上限与 Int64 乘积 ≤16,777,216；bench 物化前再次校验；新增 native/wasm codec 回归，手工溢出输入 exit 2 且不再循环。
2. **HIGH — 死 NOW/TODAY 依赖取得 clock tolerance。** `=NOW()*0+SUM(A1:A2)` 的确定性差异被当作时钟噪声。修复：AST 结果依赖分析抑制常量零乘法/零指数，IFNA/IFERROR 只检查首参；审计侧保守拒绝同类死依赖。
3. **MEDIUM — IFNA 死随机回退取得 property。** `=IFNA(SUM(A1:A2),RAND())` 被授予 [3,3] random-property。修复：IFNA 纳入 control flow，随机 property 对 fallback/selector 形状 fail closed。
4. **MEDIUM — IM 前缀定义名称取得 complex tolerance。** `=IMFAKE` 名称返回 `1+2i` 文本，前缀 `=IM` 即获 1e-12 分量容差。修复：只允许 AST 顶层调用显式 IM 函数白名单；IMAGE 与未知 IM 名称排除，审计镜像规则。

第八轮补正后：native/wasm-gc 355/355；guarded bench 14,611/14,611；81/81 夹具；测试正文攻击 2/2；4,661 dispositions；118 meta、970 SHA、100 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第九轮独立复审原始结论（保存）

复审范围：第九轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 纯虚数被解析为实数。** `"4i"`/`"4j"` 去掉后缀后按 `(4,0)` 解析，`IMSUM("2i","2i")` 的 `"4i"` 可与期望 `"4"` 通过 complex-precision。修复：显式记录后缀，纯虚数解析为 `(0,系数)`，支持 `i`/`+i`/`-i` 与 j；新增 `"4i"≠"4"`、`"4i"="0+4i"` 回归。
2. **HIGH — NOW/TODAY 相同调用抵消仍取得 clock tolerance。** `=(NOW()-NOW())+SUM(...)` 的确定性差异被接受。修复：AST 对结构相同的 volatile 操作数在减法中抑制依赖；审计镜像抵消规则，合法 `=NOW()-NOW()` 零期望仍保留。
3. **MEDIUM — 审计批准 bench 已拒绝的 RAND()*0 property。** 修复：审计随机资格镜像零乘法/零指数抑制，property provenance 同步使用。
4. **MEDIUM — loaded results 别名循环绕过 converter discard 分析。** `stream=data; for q in stream: continue` 可静默丢唯一记录。修复：保守记录别名数据流分析，未知别名循环 fail closed；E84 锁定。

第九轮补正后：native/wasm-gc 356/356；guarded bench 14,611/14,611；84/84 夹具；测试正文攻击 2/2；4,661 dispositions；118 meta、970 SHA、103 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十轮独立复审原始结论（保存）

复审范围：第十轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **CRITICAL — 未证明系数隐藏随机依赖。** `=SUM(A1:A2)+RAND()*N("0")` 实际恒为 3，却取得 [0,100] random-property；N("0") 不在常量分析内。修复：volatile 乘法/幂的另一操作数必须是已证明常量，否则 fail closed；审计同步拒绝未证明算术系数。
2. **HIGH — 时钟系数与一元加号绕过抵消。** `SUM+NOW()*N("0")` 与 `SUM+NOW()-+NOW()` 均被当作时钟噪声。修复：同一 fail-closed 常量规则；剥离一元正号后比较抵消，并识别 `(A+V)-V`；审计镜像规则。
3. **MEDIUM — 测试辅助函数可改成空实现。** 只哈希 test 正文，`assert_num/assert_text/assert_bool/assert_err` 不在基线内。修复：基线扩展到测试文件/测试支持模块的全部顶层 helper 声明（当前 80 个），路径+名字+词法声明哈希固定；selftest 增加 noop-helpers 攻击。

第十轮补正后：native/wasm-gc 356/356；guarded bench 14,611/14,611；87/87 夹具；测试/正文/helper 攻击 3/3；4,661 dispositions；118 meta、970 SHA、105 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十一轮独立复审原始结论（保存）

复审范围：第十一轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — entered 极性反转可丢弃全部已录入 probe。** `entered == None`/`is None` 被当作安全保留过滤，`entered is not None`/`!= None` 分支 continue 也被当作安全排除。修复：保留过滤只接受 present；missing 只允许显式排除路径；loop guard 按极性与复合布尔上下文判断。E88–E91 覆盖四种写法。
2. **HIGH — IF/IFS/CHOOSE/SWITCH 死分支授予 clock tolerance。** 修复：clock 依赖只检查控制调用的 selector/condition 位置；常量选择器下的死 value 分支不再授权；审计镜像首参规则。
3. **MEDIUM — 混合数组的单个 volatile 格授予全部格时钟容差。** 修复：数组/区域/property 记录保守禁用 clock tolerance；E96 锁定。
4. **HIGH — PivotTable 实际 source 尺寸绕过共享资源护栏。** 修复：物化 source 前按实际行数×宽度校验 Int64 乘积与工作表上限；新增 4098×4097 直接护栏回归。

第十一轮补正后：native/wasm-gc 358/358；guarded bench 14,611/14,611；96/96 夹具；测试/helper 攻击 3/3；358 测试正文 + 80 helper；4,661 dispositions；118 meta、970 SHA、108 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十二轮独立复审原始结论（保存）

复审范围：第十二轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — BINOM.DIST/PROB 错误最小参数数导致 SIGABRT。** registry 允许 3 参 BINOM.DIST 与 2 参 PROB，函数直接索引不存在的参数。修复：最小值修正为 4/3，并在分布 helper/PROB 入口增加长度防御；eval 与 bench 回归均返回 #VALUE!，CLI 手工复测 exit 0。
2. **MEDIUM — 作用域名称与跨表相对引用误授权 clock tolerance。** `S1!CLOCK` 被工作簿级 NOW 名称覆盖；跨表单元格公式丢失定义表。修复：bench/audit 统一 local→global→unique-scoped 名称解析，保留 name/cell 定义表；E97–E98 锁定。

第十二轮补正后：native/wasm-gc 359/359；guarded bench 14,611/14,611；98/98 夹具；测试/helper 攻击 3/3；359 测试正文 + 80 helper；4,661 dispositions；118 meta、970 SHA、111 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十三轮独立复审原始结论（保存）

复审范围：第十三轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 广播结果绕过 16,777,216 格护栏并 SIGSEGV。** 两个合法输入广播出 33,554,432 格。修复：分配前校验正尺寸、工作表上限与 Int64 乘积；新增不分配大输入的内部回归；手工 2048×8192 + 1×16384 返回 #VALUE!。
2. **MEDIUM — TYPE(RAND()) 不依赖随机值却取得 property。** 修复：随机结果依赖分析拒绝 TYPE/ERROR.TYPE/IS* 等非值投影；审计镜像，E99 锁定。
3. **MEDIUM — 迭代次数可设到 Int32 上限。** 修复：CLI/codec 强制 1..32767 与 finite positive max_change；core 对直接构造的 IterOptions 防御性钳制；E100 与双目标边界回归。

第十三轮补正后：native/wasm-gc 362/362；guarded bench 14,611/14,611；100/100 夹具；测试/helper 攻击 3/3；362 测试正文 + 80 helper；4,661 dispositions；118 meta、970 SHA、114 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十四轮独立复审原始结论（保存）

复审范围：第十四轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 50,000 格单元格依赖递归爆栈。** 修复：新增显式依赖 DFS  priming，按直接 Ref/Name 依赖后序求值；Range/Whole/Spill 不展开以避免改变引用语义；所有 cell reference 入口经 ensure_cell_value。native/wasm-gc 50,000 格回归通过，CLI 手工链返回 1。
2. **HIGH — list/tuple/iter/enumerate 透明包装绕过记录循环分析。** 修复：raw record stream 识别透明构造器与别名；E101 锁定 `for q in list(data): continue`。
3. **MEDIUM — COUNT/COUNTA/COUNTBLANK/ROWS/COLUMNS 等值不敏感投影误授权。** 修复：随机与时钟结果依赖统一拒绝 value projections；E102–E103 锁定 COUNT(RAND())/COUNT(NOW())。

第十四轮补正后：native/wasm-gc 363/363；guarded bench 14,611/14,611；103/103 夹具；测试/helper 攻击 3/3；363 测试正文 + 80 helper；4,661 dispositions；118 meta、970 SHA、117 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十五轮独立复审原始结论（保存）

复审范围：第十五轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 动态 INDIRECT 链仍爆栈。** 静态 priming 无法发现运行期引用。修复：新增动态引用嵌套深度护栏，超过 256 返回 #NUM!；短动态环仍按既有 on_stack 语义返回 0；ADR 0021 披露与 Excel 的差异窗口。20,000 层 native 手工链返回 #NUM!，双目标回归覆盖短链/长链/环。
2. **HIGH — sorted/生成器表达式包装绕过丢弃分析。** 修复：record stream 识别 sorted/reversed 与 GeneratorExp 传递；E104–E105 锁定。

第十五轮补正后：native/wasm-gc 364/364；guarded bench 14,611/14,611；105/105 夹具；测试/helper 攻击 3/3；364 测试正文 + 80 helper；4,661 dispositions；118 meta、970 SHA、120 superseded；87 冻结文件；两审计零错误/红旗/漏收。

## 第十六轮独立复审原始结论（保存）

复审范围：第十六轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

**HIGH — TEXTSPLIT 全空结果在标量输出边界 abort。** `TEXTSPLIT("","",,TRUE)`、`TEXTSPLIT("a","a",,TRUE)` 与六参数数值形式构造零格 Range，`scalar_output_at` 直接读 `cells[0]`，native SIGABRT、wasm 同一路径失败。

主会话用指定 Excel 20142/zh-CN 重探 dynamic/normal 各三条：空文本+空分隔符为 #VALUE!；非空文本被 ignore_empty 全删与六参数数值形式为 #CALC!。修复：函数在构造空矩阵前返回实机错误；标量边界对任何空 Range 防御性返回 #CALC!；6 条实机键回收至 `s5_textsplit_empty.json`。

第十六轮补正后：native/wasm-gc 365/365；guarded bench 14,617/14,617；105/105 夹具；测试/helper 攻击 3/3；365 测试正文 + 80 helper；4,661 dispositions；119 meta、975 SHA、125 superseded；88 冻结文件；两审计零错误/红旗/漏收。

## 第十七轮独立复审原始结论（保存）

复审范围：第十七轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 元数据空 Range 被 INDEX/IF/IFERROR 解引用。** 修复：INDEX 对 geometry-only reference 返回坐标正确的空 reference；IF/IFERROR 在 reference_only 空 cells 时保留几何或选中格 reference，不读 cells[0]。20142 实机确认三条稳定 AREAS=1；IFERROR/OFFSET 变体 Formula/Formula2 均拒录，按 entered=None 留证。
2. **HIGH — T() 洗涤 volatile 数值。** `LEN(T(RAND()))`/`LEN(T(NOW()))` 实际确定却取得 property/clock tolerance。修复：T 纳入值不敏感 projection，bench/audit 同步拒绝；E106–E107 锁定。
3. **MEDIUM — arity 可信清单过期。** 修正 arity.tsv/gen_w1 的 BINOM.DIST=4、PROB=3；新增 510 项 runtime-arity.tsv，audit-corpus 与 registry 精确交叉核验；spec manifest 重钉。

第十七轮补正后：native/wasm-gc 366/366；guarded bench 14,620/14,620；107/107 夹具；测试/helper 攻击 3/3；366 测试正文 + 80 helper；4,661 dispositions；121 meta、984 SHA、133 superseded；89 冻结文件；两审计零错误/红旗/漏收。

## 第十八轮独立复审原始结论（保存）

复审范围：第十八轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

**HIGH — INDEX/OFFSET 引用返回链递归嵌套 Range 并 SIGSEGV。** 公式格缓存 1×1 reference 后，外层 Ref 再包装一层，50,000/100,000 层链产生深递归 JSON 或崩溃。

修复：公式格边界把 1×1 reference 规范化为标量，再由外层 Ref 恢复当前格引用身份；多格引用、并集与元数据几何不变。ADR 0021 增补该机制；native/wasm-gc 50,000 层 INDEX/OFFSET 回归通过，native 100,000 层 INDEX 手工链返回 1。

第十八轮补正后：native/wasm-gc 367/367；guarded bench 14,620/14,620；107/107 夹具；测试/helper 攻击 3/3；367 测试正文 + 80 helper；4,661 dispositions；121 meta、984 SHA、136 superseded；89 冻结文件；两审计零错误/红旗/漏收。

## 第十九轮独立复审原始结论（保存）

复审范围：第十九轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

**HIGH — 未使用的 LET 随机绑定取得 random-property。** `=LET(x,RAND(),1+2)` 恒为 3，但通用 Call 参数遍历把随机绑定当作结果依赖；audit 与 bench 同时放行。

修复：在 LET 绑定依赖分析支持前，random/clock volatile 资格对含 LET 的公式保守 fail closed；使用与未使用绑定均拒绝，避免错误精确比较被 property 替代。E108–E110 覆盖 unused/used random 与 unused clock。

第十九轮补正后：native/wasm-gc 367/367；guarded bench 14,620/14,620；110/110 夹具；测试/helper 攻击 3/3；367 测试正文 + 80 helper；4,661 dispositions；121 meta、985 SHA、138 superseded；89 冻结文件；两审计零错误/红旗/漏收。

## 第二十轮独立复审原始结论（保存）

复审范围：第二十轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — ASINH/ACOSH 大有限输入在 ln 归一化循环挂死。** 修复：w3_ln 对非有限值直接返回，由既有 finite 边界映射 #NUM!；1E155/1E308 回归不再循环。
2. **HIGH — REPT 空文本巨大次数无限循环。** 修复：拒绝非有限/超 Int32 次数，空文本在验证次数后短路；实机 maxint 为 ""，1E308 拒录。
3. **HIGH — COUNTBLANK 全表 32 位溢出。** 实机确认超过 Int32 的全表/整轴口径返回 0，A:C 为 3,145,728；修复用 Int64 中间值并保留实机溢出口径。
4. **HIGH — ISOMITTED 未纳入值不敏感投影。** 修复：bench/audit 同时拒绝 ISOMITTED volatile；E111–E112。
5. **HIGH — 1^x/POWER(1,x) 被当作 volatile 依赖。** 修复：AST 与审计同时抑制常数一幂；E113–E114。
6. **MEDIUM — 非有限数序列化为 "NaN" 字符串。** 修复：normal CDF 大 |z| 饱和、分布结果 finite 校验、value_to_json 防御性映射 #NUM!。

第二十轮补正后：native/wasm-gc 369/369；guarded bench 14,636/14,636；114/114 夹具；测试/helper 攻击 3/3；369 测试正文 + 80 helper；4,661 dispositions；123 meta、994 SHA、143 superseded；90 冻结文件；两审计零错误/红旗/漏收。

## 第二十一轮独立复审原始结论（保存）

复审范围：第二十一轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

**HIGH — VDB 极大有限期间逐期循环且无进展保护。** `VDB(1,0,1E20,1E20,1E20)` 超时；审查代理用真实 Excel 20142 测得结果 0、普通控制 900，1E308 拒录。

修复：start=end 直接返回 0；大期间 DDB 闭式快进（小利率避免 1-rate 舍入）；no_switch 大期间快进；其余路径 100,000 期/有限进展护栏；期末收尾按实机控制。ADR 0022 披露差异窗口；2 条实机键回收、1 条拒录。

第二十一轮补正后：native/wasm-gc 370/370；guarded bench 14,638/14,638；114/114 夹具；测试/helper 攻击 3/3；370 测试正文 + 80 helper；4,661 dispositions；124 meta、1000 SHA、148 superseded；91 冻结文件；两审计零错误/红旗/漏收。

## 第二十二轮独立复审原始结论（保存）

复审范围：第二十二轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — GAMMADIST 非累积密度在溢出比率上挂死。** 修复：w6_ln 非有限直接返回；gamma PDF 检查 ratio finite；函数结果经 finite 校验。实机 1E308/1E-308 为 #NUM!。
2. **HIGH — 大规模 BINOM.DIST/BINOMDIST 密度线性组合数循环。** 修复：大小参数分界，大参数使用稳定 KL 形式 log-PMF 与 Stirling 修正，避免大数相消；现代/legacy 均命中实机 2.5231325213893734E-05。

第二十二轮补正后：native/wasm-gc 371/371；guarded bench 14,641/14,641；114/114 夹具；测试/helper 攻击 3/3；371 测试正文 + 80 helper；4,661 dispositions；125 meta、1005 SHA、153 superseded；92 冻结文件；两审计零错误/红旗/漏收。

## 第二十三轮独立复审原始结论（保存）

复审范围：第二十三轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 累积二项/范围/逆/临界大规模调用无终止。** 修复：共享有界 beta CDF、端点与 Int32 最大边界 #NUM!；逆/临界二分搜索改调 CDF。
2. **HIGH — Poisson/负二项累积与 MULTINOMIAL 大参无终止。** 修复：Poisson 上 gamma 参数顺序与尾饱和；负二项 beta CDF/稳定 PMF；Multinomial Int64 总和、非有限早停与 100,000 组合步护栏。
3. **MEDIUM — legacy POISSON 的 k+1 Int32 溢出。** 修复：先转 Double 再加一，并短接饱和尾。
4. **MEDIUM — 科学计数法片段被当作 SHA。** 修复：provenance SHA 只接受反引号定界、表格 hash 单元或显式 SHA 标签；base fixture 加入科学计数法回归。

第二十三轮补正后：native/wasm-gc 372/372；guarded bench 14,652/14,652；114/114 夹具；测试/helper 攻击 3/3；372 测试正文 + 80 helper；4,661 dispositions；128 meta、1017 SHA、158 superseded；93 冻结文件；两审计零错误/红旗/漏收。

## 第二十四轮独立复审原始结论（保存）

复审范围：第二十四轮修复前工作树，全新上下文，只读实现与脚本并执行真实攻击。

# Verdict: RED

1. **HIGH — 二项/负二项端点答案错误。** 修复 p=0/p=1 显式分支，保留 Excel 的 p=1,k=0,FALSE → #NUM!；现代 NEGBINOM.DIST p=1 两模式均 #NUM!。
2. **HIGH — beta/gamma/F/Weibull/Poisson 零边界不一致。** 按 20142 矩阵修复：beta 依 a/b、F 依 d1、Weibull 零密度为 0、Poisson mean=0 累积为 1；modern/legacy gamma 分开处理。
3. **HIGH — COMBINA/DB/DOLLAR 数值循环与语义错误。** COMBINA 对称且 n=1 短路；DB 普通路径保留、大期间闭式；DOLLAR 使用 ceil(log10) 与 Double 缩放，最大分母匹配实机。
4. **HIGH — 累积分布阈值边界与 Hypergeometric 无界。** 二项/负二项改有界 beta CDF；Hypergeometric 大参操作上限；半阶 beta 改 Stirling/gamma 渐近，消除线性扫描。
5. **HIGH — 半阶 beta/T.INV 大 shape 扫描。** 渐近核覆盖大 shape，T.INV 实机 1E15 边界返回 #NUM!。

第二十四轮补正后：native/wasm-gc 373/373；guarded bench 14,691/14,691；114/114 夹具；测试/helper 攻击 3/3；373 测试正文 + 80 helper；4,661 dispositions；130 meta、1026 SHA、163 superseded；94 冻结文件；两审计零错误/红旗/漏收。ADR 0024 公开两条极端半阶 beta 尾部数值差异，不扩大全局容差。

## 第二十五轮独立复审原始结论全文

````text
# Verdict: RED

The claimed baseline is reproducible, but I found **seven new actionable defects**, including wrong Excel answers and a distribution call that does not terminate within the documented guard. All Excel comparisons below used the required judge:

- `Build=20625`
- `Version=16.0`
- `FileVersion=16.0.20625.20142`
- `UI language ID=2052` / zh-CN

The reported formulas are absent from the current corpus, so the existing 100% bench does not cover them.

## R25-1 — HIGH: large-shape gamma and Poisson kernels return substantially wrong results

**Locations**

- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:550-560` — large-shape lower-gamma saturation is reversed, and the near-mean series is capped at 500 terms.
- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:731-754` — inverse bracketing starts at `4*a+10` and only doubles 20 times.
- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:3144-3166` and `/home/buguoshixc/mooncalc/src/engine/fn_w6.mbt:1420-1454` — Poisson counts are narrowed to Int32 before large-count handling.

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=GAMMA.DIST(1E15,1E15,1,TRUE)` | `0.500000004205221` | `4.451941370588213E-06` |
| `=GAMMA.DIST(2E15,1E15,1,TRUE)` | `1` | `0` |
| `=GAMMA.DIST(5E14,1E15,1,TRUE)` | `0` | `1` |
| `=GAMMA.INV(0.5,1E15,1)` | `1.00026582355057E+15` | `4.1943040000000105E+21` |
| `=POISSON.DIST(1E15,1E15,TRUE)` | `0.500000008410442` | `0` |
| `=POISSON(9E14,1E15,TRUE)` | `0` | `#NUM!` |

**Impact:** common statistical functions return plausible finite numbers that are wrong by orders of magnitude. The legacy Poisson path also rejects counts Excel accepts.

**Minimal remediation:** implement a consistent large-shape gamma CDF approximation with correct tail saturation and suitable inverse bracketing; retain Poisson `k` as Double for validation, saturation, and gamma shape instead of narrowing to Int32. Add native/wasm regressions and 20142 answer keys.

---

## R25-2 — HIGH: `F.INV`/`F.INV.RT` truncate extreme tails and miss Excel’s large-df error boundary

**Location**

- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:913-937`
- Callers: `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:2869-2897`

The inverse doubles its upper bound only 30 times, imposing an effective ceiling near `2^30`, then performs ordinary `[0,hi]` bisection.

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=F.INV(0.999999999999999,1,1)` | `4.059333823527306E+29` | `1073741824` |
| `=F.INV.RT(1E-15,1,2)` | `9.999999999999949E+14` | `1073741824` |
| `=F.INV(1E-15,1,1)` | `2.4674011002723396E-30` | `1.1102230246251605E-16` |
| `=F.INV(0.5,1E15,1E15)` | `#NUM!` | `1` |

**Impact:** extreme-tail answers are wrong by many orders of magnitude; unsupported large-df calls return numbers instead of Excel’s error.

**Minimal remediation:** use robust, finite upper bracketing and tail-sensitive inversion rather than a fixed 30 doublings. Probe the large-df boundary with neighboring values before encoding the confirmed `#NUM!` domain.

---

## R25-3 — HIGH: cumulative Hypergeometric still fails to terminate inside ADR 0023 limits

**Locations**

- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:2986-3023`
- PMF helper: `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:282-291`
- Combination helper: `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:171`

Reproduction with the native executable:

```bash
timeout 8 "$exe" eval --grid /tmp/empty-grid.json \
  --formula '=HYPGEOM.DIST(9999,500000,500000,1000000,TRUE)'
```

Result: **timeout**. The same occurred for `k=10000` and `k=100000`. Excel 20142 returned numeric `0` immediately for all three.

All parameters satisfy the current ADR 0023 limits. The cumulative loop repeatedly evaluates PMFs whose combination calculations can themselves take roughly 10,000 iterations, producing hundreds of millions of operations.

**Impact:** a single valid formula can occupy a worker indefinitely; the advertised operation bound does not bound actual work.

**Minimal remediation:** compute the cumulative sum by recurrence or another bounded algorithm, and enforce a budget based on total combination/PMF work rather than only parameter thresholds.

---

## R25-4 — HIGH: `BINOM.INV` and `CRITBINOM` endpoint/threshold semantics remain wrong

**Locations**

- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:2593-2625`
- `/home/buguoshixc/mooncalc/src/engine/fn_w6.mbt:910-940`

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=BINOM.INV(1,0.5,0.5)` | `1` | `0` |
| `=BINOM.INV(1,0,0.5)` | `#NUM!` | `0` |
| `=BINOM.INV(100,0.5,1)` | `#NUM!` | `100` |
| `=CRITBINOM(0,0.5,0.5)` | `#NUM!` | `0` |
| `=CRITBINOM(1,0.5,1)` | `#NUM!` | `1` |
| `=CRITBINOM(100,1,0.5)` | `#NUM!` | `100` |

`BINOM.INV` uses `cdf &gt;= alpha`; Excel requires the strict threshold behavior exemplified by the first row. Both implementations also accept endpoint combinations that Excel rejects.

**Impact:** inverse binomial results can select the wrong quantile or silently accept invalid endpoint inputs.

**Minimal remediation:** encode the 20142 endpoint matrix separately for modern and legacy functions and use the correct strict/non-strict CDF comparison.

---

## R25-5 — MEDIUM: three S5 endpoint remediations still diverge from Excel

**Locations**

- `/home/buguoshixc/mooncalc/src/engine/fn_w3.mbt:1071-1117`
- `/home/buguoshixc/mooncalc/src/engine/fn_w4.mbt:2792-2826`
- `/home/buguoshixc/mooncalc/src/engine/fn_w4.mbt:2917-2983`

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=COMBINA(0,1)` | `#NUM!` | `0` |
| `=DB(1000,100,10,0.5,12)` | `206` | `#NUM!` |
| `=DOLLARDE(1.5,-0.5)` | `#NUM!` | `#DIV/0!` |

For DB, Excel treats a positive period below 1 as the first period; zero remains `#NUM!`. For DOLLARDE/DOLLARFR, a negative denominator between `-1` and `0` is `#NUM!`, not division by zero after truncation.

**Minimal remediation:** add the confirmed branches before the existing shortcuts/truncation and cover both native and wasm.

---

## R25-6 — MEDIUM: `BETA.INV` cannot resolve extreme lower tails

**Location**

- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:702-727`

```text
=BETA.INV(1E-15,0.5,0.5)
Excel:    2.4674011002723396E-30
MoonCalc: 2.7610131682735413E-30
```

The fixed 100 bisections on `[0,1]` bottom out near `2^-100`, giving about 12% relative error here.

**Minimal remediation:** use endpoint asymptotics, logit-space inversion, or another tail-resolving method rather than fixed linear bisection.

---

## R25-7 — MEDIUM: deterministic `OR` wrappers still obtain random-property and clock tolerance

**Locations**

- `/home/buguoshixc/mooncalc/src/codec/bench.mbt:312-427`
- `/home/buguoshixc/mooncalc/src/codec/bench.mbt:712-794`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:852-913`

Both formulas are deterministic and return `1`:

```text
=--OR(TRUE,RAND()&lt;0.5)
=--OR(TRUE,NOW()&gt;0)
```

In a temporary guard fixture I used:

- random raw answer `1.5`, case property `[0,2]`;
- clock raw answer `1.0000005`, `now=1`;
- default benchmark tolerances.

After the fixture harness re-pinned its trusted roots, **both audits exited 0** and bench reported **3/3 passed**, with buckets `match`, `random-property`, and `clock-tolerance`.

**Trust-boundary distinction:** this is a missing semantic guard/fixture, not a break of the real repository’s pinned roots. Ordinary corpus-only re-signing remains caught. The fixture demonstrates that once legitimate source trust is established, deterministic formulas are still incorrectly granted tolerance.

**Minimal remediation:** fail closed for `OR`/`AND` and other non-value-preserving wrappers in volatile dependency analysis unless result dependence is proven; add a fixture for both random and clock paths.

## Baseline verification

- `scripts/check.sh`: exit 0; native/wasm-gc **373/373** each.
- Test inventory: **373 bodies + 80 helpers** preserved; inventory attacks **3/3 caught**.
- Guard fixtures: **114/114 caught**, baseline clean.
- Audits: **4,661 dispositions**, 130 meta, 1,026 registered SHA, 163 superseded, zero errors/red flags/unaccounted probes.
- Guarded native bench: **14,691/14,691**.
- Frozen corpus: **94/94 files and SHA entries**; tracked `corpus/cases/*.json` unchanged.
- Core zero-IO scan: no matches in `src/`, `web/`, or `facade.mbt`.
- Original `1295e6b` had 342 tests and 80 helpers; none are missing. Changed historical test bodies were strengthened, not weakened.
- Full wasm corpus bench was not run; dual-target wasm tests passed.

**Final determination: RED.** The green baseline is genuine but incomplete; R25-1 through R25-4 are release-blocking correctness/termination defects.
````

## 第二十六轮独立复审原始结论全文

````text
# Review verdict: RED

The claimed baseline is accurate, but I found reproducible numerical correctness failures and audit bypasses.

## Verified baseline

- `scripts/check.sh`: passes.
- Native and wasm-gc: **374/374** each.
- Inventory: **374 tests + 80 helpers**; no HEAD test identities deleted.
- Guard self-test: **3/3** inventory attacks and **117/117** fixtures caught.
- Native benchmark: **14,731/14,731**, exit 0, no diffs; bucket counts match the claim.
- Audits: 135 result sources, 1,043 checked hashes, 95 frozen files, 4,662 dispositions, zero errors/red flags/unaccounted probes.
- All 79 case JSON files present at `1295e6b` remain byte-identical.
- Excel COM fingerprint verified: **16.0 / Build 20625 / FileVersion 16.0.20625.20142 / UI language 2052**. Each COM script used one instance and `Quit` in `finally`.

Numerical reproductions use:

```bash
printf '{}' &gt;/var/tmp/empty.json
_build/native/debug/build/buguoshixc/mooncalc/cmd/main/main.exe \
  eval --grid /var/tmp/empty.json --formula '&lt;formula&gt;'
```

## Findings

### 1. HIGH — `F.INV.RT` catastrophically fails small right-tail probabilities

**Location:** `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:2948-2959`, especially `w1_f_inv(1.0 - ns[0], ...)` at line 2959.

For small `alpha`, `1-alpha` rounds to `1`, after `w1_f_inv` returns `1` at lines 963-964. Other tails suffer CDF cancellation.

Real Excel results, identical across three repeats:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=F.INV.RT(1E-20,1,1)` | `4.052847345693527E+39` | `1` |
| `=F.INV.RT(1E-20,2,1)` | `5.0000000000000074E+39` | `1` |
| `=F.INV.RT(1E-16,1,2)` | `10000000000000012` | `6004799503160597` |

These are outside ADR 0025’s five exact IDs.

**Minimal remediation:** implement right-tail inversion directly in log-probability space; do not construct `1-alpha`. Add these stable Excel keys as regressions before narrowing or revising ADR 0025.

---

### 2. HIGH — ADR 0025 materially understates the Gamma divergence scope

**Location:** `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:772-782`.

The Wilson–Hilferty branch applies to **every** `a &gt; 1e12`, every valid `p`, and every scale, while ADR 0025 scopes only two `a=1e15, scale=1` keys.

Real Excel, repeated consistently:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=GAMMA.INV(0.5,1E14,1)` | `100026582355057.22` | `99999999999999.67` |
| `=GAMMA.INV(0.5,1E15,2)` | `2000531647101149.5` | `1999999999999999.2` |
| `=GAMMA.INV(0.1,1E15,1)` | `1000265783018071` | `999999959473781.5` |

Thus the ADR’s “five extreme points” description is not a narrow numerical window.

**Minimal remediation:** reproduce Excel’s large-shape kernel, or explicitly document the full affected domain and add representative stable keys. The current ADR cannot justify the implementation’s actual divergence surface.

---

### 3. HIGH — ADR 0024 also understates the half-order Beta divergence

**Location:** `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:459-478`.

The erfc-based branch applies to all `b=0.5, a&gt;100000`, but ADR 0024 names only two exact IDs.

Real Excel, identical across three repeats:

```text
=BETA.DIST(0.99999999999999,1E16,0.5,TRUE)
Excel:     2.2631640114243963E-45
MoonCalc:  3.8245790308243956E-46
```

This is roughly a sixfold error and is not covered by the ADR’s `a=1e15,x=...14` and `a=1e16,x=...999` entries.

**Minimal remediation:** improve the extreme-tail kernel or widen ADR 0024 to the actual affected region with evidence and regression keys.

---

### 4. HIGH — `COMBINA` overflows Int32 and returns impossible values

**Location:** `/home/buguoshixc/mooncalc/src/engine/fn_w3.mbt:1082-1116`, especially conversions at lines 1083/1087, early `n==1` return at 1099, and `n + k - 1` at 1106.

Real Excel, repeated consistently:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=COMBINA(1,2147483647)` | `#NUM!` | `1` |
| `=COMBINA(2,2147483646)` | `#NUM!` | `2147483647` |
| `=COMBINA(1,1E20)` | `#NUM!` | `1` |
| `=COMBINA(2,1E20)` | `#NUM!` | `-2147483648` |

**Minimal remediation:** validate finite/range-safe Double inputs before integer conversion, perform intermediate arithmetic in Int64/Double, and encode the observed Excel boundary behavior before the `n==1` shortcut.

---

### 5. HIGH — Forged two-source duplicate disposition authorizes a wrong duplicate answer record

**Locations:**

- `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:60-71`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1388-1408`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1508-1515`

`_dispositioned_duplicate_ids` trusts any disposition naming two existing result files. Separately, final answer-key validation skips every record whose **ID** matched some exact record.

In a re-signed synthetic fixture, I added a second `probe-ok` record with:

```text
formula:  =SUM(A1:A2)+1
expected: 999
```

A forged `duplicate-id` disposition named `base.results.json` and `second.results.json`. Both audits exited 0:

```bash
python3 /run/user/1000/qoder-remote-worker-rgHCaD/r26-attack-sy_kg9ns/root/scripts/audit-corpus.py \
  --root /run/user/1000/qoder-remote-worker-rgHCaD/r26-attack-sy_kg9ns/root
python3 /run/user/1000/qoder-remote-worker-rgHCaD/r26-attack-sy_kg9ns/root/scripts/audit-exclusions.py \
  --root /run/user/1000/qoder-remote-worker-rgHCaD/r26-attack-sy_kg9ns/root
```

**Boundary:** trust-boundary fixture attack requiring re-signed frozen/provenance data; not exploitable against immutable current case bytes alone.

**Minimal remediation:** validate each case record’s full identity, not merely its ID. Duplicate authorization must require valid source-specific dispositions for at least two trusted sources and exact coverage of every duplicate record.

---

### 6. MEDIUM — Ordinary corpus-only path aliases inflate the disposition denominator

**Locations:**

- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:510-519`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1353-1399`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1522`

Disposition identity uses the raw `source` string, while evidence resolution accepts equivalent paths such as repeated `./` components.

On a full worktree copy, I added 100 `stability-repeat` dispositions for `ho-image-001`, using aliases of `host_offline1.results.json`. No existing file was modified. Both audits passed, while:

```text
disposition_entries: 4662 -&gt; 4762
stability-repeat:      6 -&gt; 106
```

Reproduction:

```bash
python3 /var/tmp/r26-real-denom-XFsVZ4/scripts/audit-exclusions.py \
  --root /var/tmp/r26-real-denom-XFsVZ4
```

**Boundary:** ordinary corpus-only attack; disposition files are not frozen or hash-pinned.

**Minimal remediation:** canonicalize resolved source paths and deduplicate/count dispositions by canonical results file plus probe ID. Reject aliases of an already dispositioned source.

---

### 7. MEDIUM — Stable formulas with dead volatile calls are accepted as non-stationary

**Location:** `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1084-1100`.

`_nonstationary_valid` checks only whether a volatile function name appears. It does not apply `_random_formula_eligible`/`_clock_formula_eligible`, so zero-discarded and constant-short-circuit calls pass.

A re-signed fixture with two identical trusted results for:

```text
=1+RAND()*0
value: 1
```

and no case was accepted solely through a `non-stationary` skipped entry. Both audits exited 0:

```bash
python3 /var/tmp/r26-stable-vol-iwfi0ad8/root/scripts/audit-corpus.py \
  --root /var/tmp/r26-stable-vol-iwfi0ad8/root
python3 /var/tmp/r26-stable-vol-iwfi0ad8/root/scripts/audit-exclusions.py \
  --root /var/tmp/r26-stable-vol-iwfi0ad8/root
```

The current corpus also misclassifies `=--OR(TRUE,NOW()&gt;0)` as non-stationary in `/home/buguoshixc/mooncalc/corpus/cases/s5_stat_edges.skipped.txt:5`, although its result is constant TRUE. A stable case is presently retained, so no current key is hidden.

**Minimal remediation:** require result-dependent volatile eligibility using the same short-circuit/zero-discard analysis as the tolerance validators. Identical repeats of a constant formula must not establish non-stationarity.

---

### 8. MEDIUM — `iter` bypasses clock-tag dependency validation

**Location:** `/home/buguoshixc/mooncalc/scripts/audit-corpus.py:224-226`.

When `iter` is present, `_clock_tag_valid` is never called. A synthetic deterministic record:

```text
formula:  =SUM(1)
expected: 1.0000005
tags:     ["clock"]
now:      46000
iter:     {max_iterations: 1, max_change: 0.001}
```

passed both audits with no `source_errors`:

```bash
python3 /var/tmp/r26-clock-iter-xxhv_l8u/root/scripts/audit-corpus.py \
  --root /var/tmp/r26-clock-iter-xxhv_l8u/root
```

The benchmark independently rejected it as `value-mismatch`, so this is contained at the bench layer, but `audit-corpus.py` itself is bypassed. Current deterministic iterative records such as `iter_volatile-iv-001` and `iv-015` through `iv-017` also carry `clock` tags without any clock dependency.

**Minimal remediation:** remove the `iter` exemption; always require `_clock_tag_valid`, or introduce a separate, strictly defined iterative-tolerance tag.

## Attack coverage and limitations

Attacked successfully: extreme Gamma/Beta/F tails, COMBINA integer boundaries, forged duplicate dispositions, alias denominator inflation, dead-volatile non-stationarity, and iterative clock-tag exemption.

Also exercised: full dual-target suite, frozen-byte verification, test inventory, all 117 guard fixtures, native corpus benchmark, zero-IO gate, and source inspection of recursion/dynamic-reference/array/iteration guards.

Could not exhaustively verify: every numerical input domain, every prior S0–S4 scenario beyond the executed suite, or additional wasm stress beyond the 374-test wasm run. No push, publish, or CI changes were made, and no repository files were modified.
````

## 第二十七轮独立复审原始结论全文

````text
## Verdict: NOT GREEN

The claimed baseline is reproducible, but fresh real-Excel probing found undocumented semantic failures, and the non-stationarity guard has a reproducible trust-boundary bypass.

### Baseline independently verified

- `scripts/check.sh`: **PASS**
- Native and wasm-gc: **377/377 each**
- Inventory: **377 bodies + 82 helpers**, **3/3 attacks caught**
- Guard fixtures: **121/121 caught**
- Guarded native benchmark: **14,767/14,767**, no diffs
- Buckets exactly match: `13801 / 855 / 41 / 65 / 3 / 1 / 1`
- Audit: **136 results + 136 sidecars**, **1,050 hashes checked**, **96 frozen files**, **4,662 dispositions**, zero errors/red flags/unaccounted probes
- Excel COM independently verified: Build **20625**, FileVersion **16.0.20625.20142**, UI language **2052**
- No tracked repository files were edited.

Fresh evidence is under `/home/buguoshixc/r27-review/`.

---

## Findings

### 1. HIGH — COMBINA truncates negative `k` before validating its sign

**Location:** `/home/buguoshixc/mooncalc/src/engine/fn_w3.mbt:1098-1102`

`n_raw` and `k_raw` are truncated before the negative checks, so negative fractions between `-1` and `0` become `-0.0` and pass validation.

Repeated real-Excel results:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=COMBINA(1,-0.5)` | `#NUM!` | `1` |
| `=COMBINA(2,-0.5)` | `#NUM!` | `1` |
| `=COMBINA(0,-0.5)` | `1` | `1` |

The third row matters: blindly rejecting every negative `k` would introduce another mismatch.

**Minimal remediation:** validate `k_raw &lt; 0` before truncation when `n_raw &gt; 0`, then add frozen real-Excel regression keys for both failing formulas and the `n=0` control.

---

### 2. HIGH — F inverse edge behavior remains non-conformant outside ADR 0025

**Locations:**

- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:976-981`
- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:985-1004`
- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:1021-1044`

Repeated fresh Excel probes:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=F.INV(1E-300,1,1)` | `2.705579217114786E-151` | `0` |
| `=F.INV(1E-300,1,2)` | `5.411153023072934E-151` | `5E-324` |
| `=F.INV.RT(1E-300,1,1)` | `3.6960662385128542E+150` | `#NUM!` |
| `=F.INV.RT(0.9999999999999999,1,2)` | `1.9968041663406984E-30` | `2.2204460492503185E-16` |

These are stable across repeated COM runs. ADR 0025 documents the extreme `(2,1)` opposite branch, but it does **not** disclose these lower-tail, `(1,1)` overflow, or near-one `(1,2)` behaviors.

**Minimal remediation:** implement Excel-calibrated stable branches for these cases and add exact frozen keys. If the behavior is intentionally not replicated, ADR 0025 and `POLICY-SCOPES.json` must explicitly disclose the actual affected domain before these probes can be legitimately excluded.

---

### 3. MEDIUM — ADR 0025 understates the large-shape Gamma domain and contains a false claim

**Locations:**

- `/home/buguoshixc/mooncalc/docs/adr/0025-extreme-inverse-kernel-divergence.md:12`
- `/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:779-783`

ADR 0025 states that `A=1E8..5E9` agrees with Excel and mentions only two `A=1E8` representation differences. Fresh Excel disproves that scope:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=GAMMA.INV(0.999,5E9,1)` | `#NUM!` | `5000218515.271764` |
| `=GAMMA.INV(0.001,1E8,1)` | `99969100.52676167` | `99969100.52674292` |
| `=GAMMA.INV(0.999,1E8,1)` | `100030905.1729288` | `100030905.17294753` |

The latter two differ by approximately `1.87E-13` relative and fall outside the normal `excel-precision` bucket. They are not currently covered by ADR 0025’s exact source/ID scopes.

**Minimal remediation:** either correct the Gamma kernel or expand ADR 0025 and its policy scopes to the observed domain, including the `A=5E9,p=0.999` `#NUM!` behavior. The current prose should not claim agreement across `1E8..5E9`.

---

### 4. MEDIUM — “Non-stationary” guard accepts mathematically constant volatile formulas in re-signed fixtures

**Locations:**

- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:869-876`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:905-932`
- `/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1094-1113`
- `/home/buguoshixc/mooncalc/scripts/guard_fixtures/E119/corpus/cases/base.skipped.txt:1`

The generic IF exception accepts any differing literal branches around an eligible random condition. The clock predicate likewise accepts constant conditions.

Using the repository’s fixture materializer with re-pinned trusted manifests, both of these were accepted with **zero audit errors and zero unaccounted probes**:

```text
=IF(RAND()&gt;2,"a","b")
=IF(NOW()&gt;0,1,0)
```

Both are constant for every possible RAND/NOW value.

Reproducible fixtures and outputs:

- `/home/buguoshixc/r27-review/dead-random-fixture`
- `/home/buguoshixc/r27-review/dead-random.audit.json`
- `/home/buguoshixc/r27-review/dead-volatile-fixture`
- `/home/buguoshixc/r27-review/dead-clock.audit.json`

E119 does not prove this guard works: its reason lacks an ADR reference, so it is rejected for missing evidence before the formula-eligibility issue is reached.

**Trust-boundary distinction:** this is **not** a current trusted-corpus-only bypass; it requires re-signing result/provenance trust material. No equivalent bypass was found using only currently trusted corpus files. It is nevertheless a guard weakness for future evidence admission.

**Minimal remediation:** restrict the IF exception to the exact existing `w3-rand-013` source/ID/formula, require actual result dependence for clock conditions, and repair E119 so it includes otherwise-valid ADR evidence. Add constant IF-RAND and IF-NOW fixtures that must be rejected.

---

## Other attacks performed

- Fresh Excel: **69 numerical probes plus 8 repeated critical probes**
- Fresh Beta half-order tail neighbors: no new mismatch found
- COMBINA integer-boundary probes: existing R26 fixes held
- Duplicate-record, path-alias, and iterative-clock fixtures E118–E121: caught
- Resource/termination attacks completed without hangs:
  - `SEQUENCE(1048576,16)`
  - `MAKEARRAY(1048576,16,LAMBDA(r,c,1))`
  - `HYPGEOM.DIST(100000,1000000,1000000,1000000,TRUE)`
  - huge `REPT`, `COMBINA`, self-`INDIRECT`, and recursive `LET`
- Zero-IO guard and `git diff --check`: passed

Limitation: this was a focused adversarial review, not exhaustive fuzzing of all 510 registered functions.
````

## 第二十八轮独立复审原始结论全文

````text
## Verdict: NOT GREEN — six reproducible findings

No tracked source files were modified. Fresh probes used desktop Excel 2024 / 2611 / Build 20625 / FileVersion `16.0.20625.20142`, UI language `2052`, through the single-instance COM runner with `Quit` in `finally`.

### Baseline verified

- `scripts/check.sh`: **passed on rerun**
- Native and wasm-gc: **377/377 each**
- Inventory: **377 test bodies + 82 helpers**
- Inventory attacks: **3/3 caught**
- Cheating fixtures: **123/123 caught**
- Guarded native bench: **14,800/14,800, no diffs**
- Buckets exactly: match `13824`, excel-precision `865`, random-property `41`, financial-solver-tolerance `65`, clock-tolerance `3`, surrogate-representation `1`, complex-precision `1`
- Audits: **4,662 dispositions, 138 results + 138 sidecars, 1,059 SHA checks, zero errors/red flags/unaccounted probes**
- All **79 legacy case JSON files at `1295e6b`** remain byte-identical; current manifest has **97 frozen files**
- Core zero-IO grep clean

The first `check.sh` invocation aborted with exit 134 before output while `/tmp` was full. A complete rerun passed; the repository filesystem was not full.

---

## Findings

### R28-01 — HIGH: Stable volatile formulas can be excluded as “non-stationary”

**Files:**  
`/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:1092-1113`  
`/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:846-866`

`_nonstationary_valid()` requires two semantic repeats but never requires their outcomes to differ. Dead-call detection also misses `POWER(volatile,0)`.

Both fresh Excel workbooks returned exactly `2` for:

```excel
=1+POWER(RAND(),0)
=1+POWER(NOW(),0)
```

With an injected clock, MoonCalc also returns `2` for the NOW variant.

I constructed a fully re-signed synthetic fixture where both result files contain identical `=1+POWER(RAND(),0)` / value `2`, and the exclusion claims non-stationarity with ADR evidence. **Both audits exit 0.**

Reproduction:

```bash
python3 /home/buguoshixc/r28-audit-attacks/stable-power-random/scripts/audit-corpus.py \
  --root /home/buguoshixc/r28-audit-attacks/stable-power-random

python3 /home/buguoshixc/r28-audit-attacks/stable-power-random/scripts/audit-exclusions.py \
  --root /home/buguoshixc/r28-audit-attacks/stable-power-random
```

**Minimal remediation:** require evidenced differing repeat outcomes for non-stationary exclusion, and extend dead-volatile analysis to constant-folded wrappers such as `POWER(x,0)`.

---

### R28-02 — HIGH: The narrow `w3-rand-013` exception trusts `formula` and ignores authoritative `entered`

**File:**  
`/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:869-874,1104-1109`

Eligibility examines `probe["formula"]`, not the non-null `probe["entered"]` actually accepted by Excel.

A second fully re-signed fixture used:

- ID: `w3-rand-013`
- Sources: `w3.results.json`, `w3b.results.json`
- Claimed formula: `=IF(RAND()&lt;0.5,"LOW","HIGH")`
- Actual `entered`: `=1+POWER(RAND(),0)`
- Both outcomes: stable numeric `2`

**Both audits exit 0**, despite the entered formula being constant and unrelated to the narrow exception.

```bash
python3 /home/buguoshixc/r28-audit-attacks/entered-formula-spoof/scripts/audit-corpus.py \
  --root /home/buguoshixc/r28-audit-attacks/entered-formula-spoof

python3 /home/buguoshixc/r28-audit-attacks/entered-formula-spoof/scripts/audit-exclusions.py \
  --root /home/buguoshixc/r28-audit-attacks/entered-formula-spoof
```

Related exactness defect: whitespace is removed inside string literals. `=IF(RAND()&lt;0.5,"LO W","HIGH")` also passes the supposedly exact formula exception.

**Minimal remediation:** use non-null `entered` as authoritative for volatile eligibility; require both formula and entered formula to match the narrow exception; normalize whitespace only outside quoted literals.

**Classification:** both R28-01 and R28-02 are **re-signed trust-boundary fixtures**, not evidence that the current corpus contains these exclusions. They demonstrate that the auditing trust boundary is bypassable.

---

### R28-03 — HIGH: `GAMMA.INV` has stable, material divergences below ADR 0025’s disclosed domain

**Files:**  
`/home/buguoshixc/mooncalc/src/engine/fn_w1.mbt:772-801`  
`/home/buguoshixc/mooncalc/docs/adr/0025-extreme-inverse-kernel-divergence.md:12,39`

ADR 0025 scopes the degradation to `A&gt;=1E8`. Fresh Excel probes show much larger-than-representation differences at `A=1E5` through `1E7`:

| Formula | Excel 20142 | MoonCalc |
|---|---:|---:|
| `=GAMMA.INV(0.001,1E5,1)` | `99025.63189050092` | `99025.76869497963` |
| `=GAMMA.INV(0.5,1E5,1)` | `99999.6666668642` | `100001` |
| `=GAMMA.INV(0.5,1E6,1)` | `999999.6666666864` | `1000001` |
| `=GAMMA.INV(0.001,1E7,1)` | `9990230.677189464` | `9991137.846375152` |
| `=GAMMA.INV(0.5,1E7,1)` | `9999999.666666668` | `10000039.59067662` |

The `A=1E7` cases were repeated in independent fresh workbooks with identical Excel values. These are far outside the `1E-14` precision bucket.

**Minimal remediation:** either extend the validated large-shape inverse kernel below `1E8`, or explicitly document this lower-shape divergence domain and register the fresh stable keys under the ADR policy scope.

---

### R28-04 — MEDIUM: R27 COMBINA negative-fraction fix uses raw `n` instead of truncated `n`

**File:**  
`/home/buguoshixc/mooncalc/src/engine/fn_w3.mbt:1098-1102`

Fresh Excel, repeated:

```excel
=COMBINA(0.5,-0.5)
```

Excel: `1`  
MoonCalc: `#NUM!`

The same mismatch occurs for `COMBINA(0.9999999999999999,-0.5)`. Excel truncates `n` to zero before applying the negative-`k` rule; `COMBINA(1.0000000000000002,-0.5)` correctly remains `#NUM!`.

**Minimal remediation:** perform the `n_raw &gt; 0` negative-`k` check using `n_raw.trunc() &gt; 0`, while preserving the R27 `COMBINA(0,-0.5)=1` case.

---

### R28-05 — MEDIUM: Undisclosed `n&gt;100000` COMBINA resource guard changes ordinary results

**Files:**  
`/home/buguoshixc/mooncalc/src/engine/fn_w3.mbt:1103-1105`  
`/home/buguoshixc/mooncalc/docs/adr/0023-distribution-operation-bounds.md:16`

The implementation rejects all `n&gt;100000`, but ADR 0023 discloses only a **combination-step** limit.

Fresh Excel results:

```excel
=COMBINA(100001,1)       → 100001
=COMBINA(100001,0)       → 1
=COMBINA(1000000,1)      → 1000000
=COMBINA(2147483646,1)   → 2147483646
=COMBINA(2147483647,0)   → 1
```

MoonCalc returns `#NUM!` for all five. These require zero or one combination step, so the documented operation guard does not justify them.

**Minimal remediation:** remove the arbitrary `n&gt;100000` rejection; use overflow-safe Int64 boundary checks and preserve zero-step/one-step shortcuts.

---

### R28-06 — LOW: Exact narrow-formula matching normalizes string contents

**File:**  
`/home/buguoshixc/mooncalc/scripts/audit-exclusions.py:872-874`

`re.sub(r"\s+", "", formula)` removes meaningful whitespace inside Excel string literals. Thus:

```excel
=IF(RAND()&lt;0.5,"LO W","HIGH")
```

is accepted as the exact `w3-rand-013` formula despite returning `"LO W"`, not `"LOW"`.

**Minimal remediation:** tokenize or mask quoted literals before whitespace normalization.

---

## Attack coverage and limitations

Performed:

- Full dual-target test and audit baseline
- All 123 existing cheating fixtures and three inventory attacks
- Fresh COMBINA negative, fractional, large-`n`, and Int32-boundary probes
- Fresh F/Gamma extreme-domain probes, including repeated holdouts
- New stable/dead-volatile non-stationarity attacks
- Narrow `w3` source/ID/formula and entered/formula spoofing attacks
- Frozen legacy byte comparison and registry SHA verification
- Zero-IO scan and guarded benchmark

No new ordinary corpus-only bypass was found. The two successful audit bypasses required **re-signed trust-boundary fixtures**. Fresh Excel evidence is saved under `/home/buguoshixc/r28-*.tsv`, `/home/buguoshixc/r28-*.results.json`, and matching sidecars; synthetic fixtures are under `/home/buguoshixc/r28-audit-attacks/`.
````
