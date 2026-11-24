# 附录 C 执行计划与执行 Prompt（M10–M14 完整符合性收口）

> 生成日期：2026-11-23。基线：main @ 7c39969（工作区干净）。
> 2026-11-24 执行裁定：Excel 已升级到 2611 / Build 20625，新批次目标版本按 [ADR 0010](adr/0010-excel-2611-version-repin.md) 重钉；本文其余范围、分母与硬停止纪律不变。
> 本文档分两部分：**第一部分**是给决策者看的执行计划；**第二部分**是自包含的执行
> Prompt，整段复制给执行者（人或 AI agent）即可开工，无需其他上下文。
> 文中所有命令、路径、数字均在生成时于本仓库/本机实测核对。

---

# 第一部分：执行计划

## 1. 目标与现状

目标：关闭[项目申报书](../项目申报书.md)附录 C 的全部公开缺口，达成
[ADR 0009](adr/0009-full-conformance-endpoint.md) 承诺的终点——桌面 Excel 2024 / 2610
（Build 16.0.20527.20196，zh-CN）公式语言与计算语义的完整符合性；无法离线符合的项
走 ADR 0009 允许的「书面降级」通道，逐条公开。

现状（已实测核对）：

| 项 | 数值 |
| --- | --- |
| 已实现函数 | 62（六族 + PRODUCT + SEQUENCE） |
| 真实 Excel 答案键 | 1,603/1,603（1,583 match + 3 clock-tolerance + 16 excel-precision + 1 surrogate-representation） |
| 单元测试 | 182 项，native + wasm-gc 双目标 |
| 示例断言 | xlsx-demo 65/65；array-demo 45/45；playground smoke 39 |
| 剩余里程碑 | M10 全部内置函数、M11 引用完整性、M12 动态数组函数族、M13 计算模式边界、M14 全量复核 |

## 2. 执行顺序与理由

```
阶段 0（基建）→ M12 → M11 → M10（W0 目录 + W1–W6 逐族）→ M13 → M14（收口）
```

- **阶段 0**：生成器参数化 + 探针运行器扩展 + 执行日志。后续所有批次的地基。
- **M12 先行**：spill/CSE/`#` 基础设施已就位，SEQUENCE 刚打通完整流水线，边际成本
  最低；顺带 ROWS/COLUMNS 收回 s12/s21 两条被排除探针。
- **M11 其次**：引用语义是解析器/求值器工作，3D/表级名称/空实参/外部链接/R1C1 的
  契约定型后，M10 的大批量函数才能站在完整引用语义上生成答案键。
- **M10 是长杆**：约 420 个剩余函数 × 每函数 ≥15 条答案键 ≈ 6,300+ 条新答案键，
  分 6 个波次按附录 B「语料缺口优先」推进（统计/查找/文本先行）。
- **M13/M14 收尾**：计算模式边界 + 全量复核与文档收口。

每个里程碑/波次是一个**检查点**：全量门禁绿、全量语料 100%、文档数字同步、本地
commit。任何时刻中断，仓库都处于可发布状态。

## 3. 关键设计决策（已给默认值，执行者按默认执行并记录）

| # | 决策 | 默认方案 |
| --- | --- | --- |
| D1 | RAND/RANDBETWEEN/RANDARRAY 等随机函数无法精确对照 | 新增性质断言桶（范围/形状/类型/分布性质），性质来自真实 Excel 多次探针 + 官方文档；新 ADR + 报告单列披露，不混入 match |
| D2 | 工作表级名称的网格契约 | 沿用 `Grid.names` 键空间扩展（`SHEET!NAME` 形态，归一化规则与现有键一致），向后兼容；解析/求值/增量/explain 同步 |
| D3 | 外部工作簿链接与零 IO 内核的矛盾 | 宿主注入外部网格侧契约（先例：`now` 时钟注入、`Grid.names`），核心不做任何 IO；缺外部数据的行为按真实 Excel（关闭工作簿读缓存值/缺文件 `#REF!`）探针对照 |
| D4 | 依赖网络/OLAP/实时服务的函数（WEBSERVICE、RTD、CUBE*、STOCKHISTORY、IMAGE 等） | 逐个三分：纯计算→实现；可确定性注入→侧契约实现；无法离线赋予意义→书面降级（新 ADR 逐条论证，M14 汇总公开）。降级是 ADR 0009 明示的合法收口通道 |
| D5 | R1C1 引用 | 默认实现为显式 opt-in 解析模式（`FormulaR1C1` 探针生成答案键）；只有探针证据表明其不属于钉死版本公式语言时才书面降级 |
| D6 | 1904 / locale | 1904 为选项开关（网格/选项契约扩展）；locale 以钉死的 zh-CN 为准深挖（TEXT 格式码、NUMBERVALUE/DATEVALUE 分隔符），其他 locale 不属于钉死标准，书面说明即可 |

## 4. 规模与风险（诚实口径）

- 这是**马拉松不是冲刺**：6,300+ 条新答案键、数千条探针、约 420 个函数实现与归因
  循环。执行者应连续推进，按检查点交付，不要求用户逐里程碑确认。
- Excel COM 生成是分钟级/批（实测约 0.3 s/用例），瓶颈在引擎实现与归因，不在生成。
- 最大风险：①Excel 自动更新导致版本漂移（硬停止，见 prompt）；②LAMBDA 族与
  GROUPBY/PIVOTBY 语义复杂度高；③IO 依赖函数的降级论证需要严谨，避免被质疑
  「用降级缩小分母」——每条降级必须附探针证据与 ADR。
- 需要用户参与的只有：硬停止事件（版本漂移、需要 push/发布、无法用「与 Excel 一致」
  裁定的产品级歧义）。其余全部由执行者按默认决策推进并记录。

## 5. 交付物

1. 全部里程碑收口：矩阵无「未实现」（除书面降级项），全量语料 100%，门禁绿。
2. 每批答案键的 PROVENANCE 记录（生成器/规格/结果 SHA-256 + Excel 版本指纹）。
3. 新 ADR（随机桶、外部链接契约、降级清单等）+ 全部公开文档数字同步
   （README、项目申报书附录 A/C/D、support-matrix、semantics、conformance-kit）。
4. `docs/execution-log-m10-m14.md` 执行日志：每批数字、每个决策、每条归因。
5. 每个检查点一个本地 commit。**不 push、不发布**（push main 会触发 Pages 部署，
   发布时机由用户控制）。

---

# 第二部分：执行 Prompt（以下整段复制给执行者）

你是 MoonCalc 项目的执行工程师。任务：**一次性完成附录 C 的全部剩余缺口
（M10、M11、M12、M13、M14），达成 ADR 0009 承诺的完整符合性终点**。连续推进，
按检查点交付；除「硬停止条件」外不要停下来向用户要确认。所有设计歧义按本 prompt
给出的默认决策执行，并写入执行日志与 ADR。

## 0. 环境与已验证事实（2026-11-23 实测）

- 仓库：`/home/buguoshixc/mooncalc`，分支 main，基线 commit 7c39969。WSL2 Linux。
- MoonBit 工具链：`export PATH="$HOME/.moon/bin:$PATH"`；moon 0.1.20261104。
- Windows 互操作可用：`powershell.exe` **不在 PATH**，完整路径
  `/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe`（5.1）。
  真实桌面 Excel 已注册 COM（`Excel.Application.16`），版本钉死
  **2610 / Build 20527 / 16.0.20527.20196 zh-CN**。历批答案键就是从本 WSL 经
  COM 生成的（见 `corpus/cases/PROVENANCE.md`）。
- 全量门禁：`bash scripts/check.sh`（wasm-gc check/build + native build +
  `moon test` + 零 IO grep 守卫：`src/`、`web/`、`facade.mbt` 禁
  `@fs|@sys|println|extern "C"`）。当前 182 项单测全过。
- 跑分：`bash scripts/run-bench.sh corpus/cases --report corpus/reports/real.json`
  （内部 build native 后调 `cmd/main/main.exe bench`；可用旗标
  `--tol 1e-9 --clock-tol 1e-6 --filter <tag> --fail-under 1.0`）。
  当前基线 **1,603/1,603**：1,583 match + 3 clock-tolerance + 16 excel-precision
  + 1 surrogate-representation。
- 示例：`moon run examples/xlsx-demo --target native -- gen && moon run
  examples/xlsx-demo --target native -- run`（65/65）；`examples/array-demo`
  同款 gen/run（45/45）。playground 冒烟：`node scripts/smoke.mjs`（39 断言，
  需 headless Chromium；先 `bash scripts/build-playground.sh`）。
- 探针运行器：`corpus/probes/run_probes.ps1`（v3，SHA 见 PROVENANCE）。
  TSV 7 列：`id anchor mode rows cols formula setup`；mode =
  `normal|dynamic|cse`（分别走 `Range.Formula`/`Formula2`/`FormulaArray`）；
  setup 形如 `A1=n:1.5;B2=t:abc;C3=b:1;D4=e:#N/A;E5=f:=A1+1;F6=blank`
  （另有 `f2:`/`cse:`）。**只在单表 "Probe" 上工作，不支持多表/名称/迭代/1904/
  外部链接**——这些能力在 VBA 生成器里（见下），或需要你扩展运行器。
  运行命令（在仓库根目录；SpecPath/OutPath 必须是 Windows 路径）：
  ```bash
  PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
  mkdir -p /mnt/c/mooncalc_work5
  cp corpus/probes/<batch>.tsv /mnt/c/mooncalc_work5/
  "$PS" -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes.ps1 \
    -SpecPath 'C:\mooncalc_work5\<batch>.tsv' \
    -OutPath 'C:\mooncalc_work5\<batch>.results.json'
  cp /mnt/c/mooncalc_work5/<batch>.results.json* corpus/probes/
  ```
  输出 results JSON + `<OutPath>.meta.json` 版本指纹 sidecar（excel_version/
  excel_build/输入输出 SHA-256）。运行器 headless（Visible=$false，
  AutomationSecurity=3），结束自动 Quit。
- VBA 生成器：`corpus/excel/generate_corpus.bas` + `generator.xlsm`。支持多表
  （grid 键 `SHEET!A1`）、定义名称（spec 第 7 列）、迭代（第 6 列）、时钟捕获
  （now 列 `capture`）。目录布局必须是 `<工作目录>/excel/generator.xlsm` +
  `<工作目录>/spec/*.tsv` + `<工作目录>/cases/`。入口：`GenerateCorpus`（全量，
  **会覆盖旧 cases，禁用**）与 `GenerateCorpusOne`（写死 `RunCorpus "refs"`）。
  `RunCorpus` 本身按批名参数化——**阶段 0 给它加一个带参数的公开入口**（如
  `Sub GenerateCorpusBatch(ByVal name As String)`），不动旧入口。
  COM 导入 .bas 需要临时置注册表
  `HKCU:\Software\Microsoft\Office\16.0\Excel\Security\AccessVBOM=1`，
  **结束（含出错）必须还原**（历批同款操作，PROVENANCE 有记录）。
  驱动方式照 PROVENANCE M8 批：打开 xlsm → 删旧 `MoonCalcCorpus` 模块 → 导入
  .bas → `Application.Run` → 关闭。Excel 全程 `Visible=$false`、
  `DisplayAlerts=$false`。
- 答案键 schema：`corpus/schema.md`（mooncalc-corpus/1，向后兼容增量扩展）。
  spec TSV 5+2 列：`id formula grid now tags [iter] [names]`；grid 以 `|` 分隔、
  每表地址上限 A1:H20；探针 TSV 与 spec TSV 是两种格式，别混。
  转换器先例：`corpus/probes/arrays_to_corpus.py`、`sequence_to_corpus.py`
  （**只读取** results JSON 转 schema，绝不自己计算期望值）。
- 引擎地图：`src/syntax/`（lexer/parser/ast）、`src/engine/`（eval、registry、
  fn_math/fn_stat/fn_text/fn_logic/fn_lookup/fn_date/fn_dynamic/fn_xlookup/
  fn_batch4、coerce、criteria、incremental、iterative、explain、serial_date、
  text_format）、`src/codec/`（JSON codec）、`src/value/`、`facade.mbt`
  （pub API：recalc / recalc_arrays / recalc_cached / recalc_init / recalc_update /
  recalc_update_report / recalc_iterative / eval_formula(_iterative) /
  eval_at(_key) / explain(_at_key) / dependency_graph；`Grid.names`、
  `EvalOptions.now`）、`cmd/main/`（native CLI）、`web/`（wasm 导出）、
  `playground/`。核心唯一依赖 `moonbitlang/x`。
- 对照适配器：`examples/compare`（mbtexcel 0.3.2，不 import mooncalc，当前只覆盖
  标量答案键）。重跑：`cd examples/compare && moon run --target native . --
  --corpus ../../corpus/cases --report ../../_build/compare.json`。

## 1. 铁律（违反任何一条即返工）

1. **真实 Excel 是唯一裁判**。答案键期望值必须来自钉死版本实机（VBA 生成器或
   COM 探针），不得手写。单测期望可以手写（那是回归层，不是权威层）。
2. **探针先行**：未知语义先在真实 Excel 上跑探针裁定，再实现；探针
   （`corpus/probes/`）与答案键（`corpus/cases/`）分离。
3. **分母纪律**：失败逐条归因→修复→重跑；不得把失败用例静默移出分母。
   Excel 拒录/非稳态用例按既有先例记 skipped/excluded 并写明原因。
4. **版本钉死**：每批生成后核对 meta/COM 指纹 = 2610 / Build 20527。不一致→
   硬停止（见 §8）。
5. **历史不可变**：旧 `corpus/cases/*.json` 字节不动；新批新文件。旧 182 项单测
   必须保持全过（数量只增不减）。`recalc` 旧契约不破坏；新能力走可选字段/侧契约
   （先例：`ArrayLayout`、`Grid.names`、`now` 注入），codec/CLI/wasm 导出同步。
6. **零 IO 内核**：`scripts/check.sh` 守卫必须绿。外部数据一律宿主注入。
7. **与 Excel 一致优先**：不新增「有意分歧」（现存唯一分歧 `SUM (` 是历史用户
   裁定，保留）。Excel 行为哪怕像 bug 也照复刻并记录。
8. **桶纪律**：现有通过桶 match / excel-precision(≤1e-14 相对) /
   clock-tolerance(clock 标签,≤1e-6 天绝对) / surrogate-representation；
   numeric-tolerance 是失败桶。新增桶（如随机性质桶）必须新 ADR + 报告单列披露。
9. **不 push、不 moon publish、不动 CI**（push main 触发 Pages 自动部署）。
   每个检查点本地 commit，风格照 git log（`feat(engine): …` / `fix(engine): …` /
   `docs: …`）。不 amend、不 force、不动 git config。
10. **COM 卫生**：一次只跑一个 Excel 实例；驱动脚本 finally 里 Quit + 释放 +
    还原注册表；生成期间不要并行跑两个批。

## 2. 通用工作循环（每个函数族/语义项都走这个循环）

1. 写探针 TSV → COM 实跑 → 读结果裁定语义（未知边界全部探针覆盖）。
2. 写 spec TSV（每函数 ≥15 条：正常值、边界、强制转换、空单元格、文本型数字、
   错误传播、极值；数组函数另加形状/spill 阻塞/`#` 引用案例）。
3. 生成答案键（VBA 批或探针批）→ 核对版本指纹 → 转换器转 schema →
   新文件入 `corpus/cases/`。
4. `bash scripts/run-bench.sh corpus/cases --report corpus/reports/real.json
   --fail-under 1.0` → 失败逐条归因 → 修引擎 → 重跑直到 100%。
5. 实现/修正引擎 + 新增单测（native 与 wasm-gc 同测）。
6. 文档同步（§7 清单）+ PROVENANCE 新批记录（生成器/规格/结果 SHA-256、
   Excel 指纹、排除项及原因）。
7. `bash scripts/check.sh` 全绿 → 本地 commit → 执行日志记一笔。

## 3. 阶段 0：基建（先做）

- 给 `generate_corpus.bas` 加参数化批入口（不动 `GenerateCorpus`/
  `GenerateCorpusOne` 旧行为）；写 COM 驱动脚本 `corpus/excel/run_batch.ps1`
  （打开 xlsm→删旧模块→导入 .bas→Run 指定批→关闭；AccessVBOM 临时置 1、
  finally 还原）。用 `refs` 批在**临时工作目录**试跑一次，确认输出与入库
  `refs.json` 除时钟类用例外逐条一致（不要覆盖入库文件），证明驱动可用。
- 建 `docs/execution-log-m10-m14.md`：日期、批次、探针/答案键数、决策、归因、
  检查点 commit hash。此后每批必记。
- 需要多表/名称/1904/外部链接的**数组形态**探针时，扩展 `run_probes.ps1` 为 v4
  （或新文件 `run_probes2.ps1`，旧 v3 冻结不动）：新增 setup 语法支持建表、
  工作簿/表级名称、`Date1904`、第二工作簿。新运行器 SHA 记入 PROVENANCE。

## 4. M12：动态数组函数族

范围：**FILTER、SORT、SORTBY、UNIQUE、RANDARRAY + ROWS、COLUMNS**。
（其余数组形态函数如 TAKE/DROP/VSTACK/TOCOL/GROUPBY/LAMBDA 族归 M10 W5。）

- 先探针裁定：省略实参默认值、include 全 FALSE→`#CALC!`、空数组、by_col、
  排序稳定性与类型排序规则、UNIQUE 的 exactly_once、spill 阻塞/`#` 引用交互。
- RANDARRAY 是随机函数：按 D1 性质桶处理（范围 [0,1)/整数区间、形状、行列数、
  多次探针分布性质），新 ADR 披露；不追求精确 match。
- ROWS/COLUMNS 注册后，把 M9.1 被排除的 s12/s21 探针复跑转答案键收回分母。
- 扩展 `examples/array-demo`：加 FILTER/SORT 动态锚点与 `#` 聚合断言。
- 收口判据：新批全过 + 全量 100% + 门禁绿 + demo 断言更新 + 文档同步 +
  PROVENANCE + commit。

## 5. M11：引用完整性

逐项探针→实现→答案键，**解析/求值/增量/explain 四处同步**：

1. **3D 引用 `Sheet1:Sheet3!A1`**：按工作表标签顺序展开；探针裁定哪些函数接受
   3D（SUM/AVERAGE/COUNT 族等）、其余的真实错误行为；网格契约需表达表序。
2. **工作表级定义名称**：按 D2 扩展键空间；探针裁定作用域/遮蔽/与内置函数同名/
   表级环的行为。
3. **其他函数的省略实参**：把 SEQUENCE 专属的空实参/尾随逗号解析推广为通用语法；
   每个函数的省略语义（0/FALSE/空/报错）由探针裁定，随 M10 各波逐函数验证。
4. **外部工作簿链接 `[Book.xlsx]Sheet!A1`**：按 D3 宿主注入外部网格侧契约；
   探针用真实双工作簿（源开/关/缺失）裁定行为；缺外部数据的错误行为照 Excel；
   增量/explain 支持或按 oversized 显式降级披露。
5. **R1C1**：按 D5 默认实现 opt-in 解析模式；答案键经 `FormulaR1C1` 探针生成。
- 增量等价 fuzz 加入新引用形态；收口判据同 §2 循环 + 每项有答案键。

## 6. M10：全部内置函数（长杆，分波）

**W0 目录钉死**：候选清单来自微软官方 Excel 函数目录（support.microsoft.com
「Excel functions (alphabetical)」，用 WebSearch/WebFetch 获取）+ 已知 2024 新增
函数；逐个在钉死版本实机探针 `=NAME()`：返回 `#NAME?` = 未注册（不进分母，
留证据），其余 = 注册。**分母 = 实机注册清单 − 已实现 62**；官方文档与实机
不一致时以实机为准并记录。产出 `corpus/spec/catalog.tsv` + 目录文档。
注意 zh-CN 公式语言用英文函数名。

对每个待补函数先三分（D4）：纯计算 / 可确定性注入（侧契约）/ 书面降级候选。
降级必须逐项 ADR 论证 + 探针证据，汇总进 M14 报告；**不得把难实现的纯计算函数
降级**。

波次（附录 B 语料缺口优先；每波一个检查点）：
- **W1 统计 + 查找余量**（COUNTIFS/AVERAGEIF(S)/STDEV.P 族/LARGE/SMALL/RANK 族/
  XMATCH/INDIRECT/OFFSET/ROW/COLUMN/FORMULATEXT 等）
- **W2 文本 + 逻辑 + 信息余量**（TEXTSPLIT/TEXTBEFORE/TEXTAFTER/NUMBERVALUE/
  CHAR/UNICODE/CLEAN/EXACT/REPT/DOLLAR/FIXED/IS 族/CELL/INFO/TYPE/N/NA/
  ERROR.TYPE/SHEET/SHEETS/ISREF/ISFORMULA 等）
- **W3 数学 + 三角 + 工程余量**（SUMIFS/AGGREGATE/SUBTOTAL/ROUND 族余量/
  MROUND/QUOTIENT/GCD/LCM/COMBIN/PERMUT/三角全族/进制转换/复数/贝塞尔等）
- **W4 日期 + 财务**（DATEVALUE/TIMEVALUE/DATEDIF/EDATE/WORKDAY 族/NETWORKDAYS
  族/WEEKDAY/WEEKNUM/YEARFRAC/全财务族 PMT/FV/PV/RATE/NPV/IRR/XIRR/XNPV/
  DB/DDB/SLN/SYD 等；1904 交互留 M13 复核）
- **W5 数组形态 + LAMBDA 族**（TAKE/DROP/CHOOSEROWS/CHOOSECOLS/EXPAND/VSTACK/
  HSTACK/TOCOL/TOROW/WRAPROWS/WRAPCOLS/SINGLE/GROUPBY/PIVOTBY/PERCENTOF/
  LAMBDA/LET/MAP/REDUCE/SCAN/MAKEARRAY/BYROW/BYCOL/ISOMITTED；
  spill/CSE/`#` 交互案例必配）
- **W6 数据库 + 兼容 + 三分余项**（DSUM/DCOUNT 族、CONCATENATE 等兼容函数、
  D4 注入/降级项落地）

每函数 ≥15 条真实答案键（正常/边界/强制转换/错误/空/文本型数字；随机函数按
D1 性质桶）。波内可再分批生成，但每波收口时矩阵该波函数无「未实现」。

## 7. M13：计算模式与边界

- **1904 日期系统**：选项/网格契约开关（D6），serial_date 偏移，真实 Excel
  `Date1904=true` 探针答案键；与日期族函数交叉复核。
- **locale（钉死 zh-CN）**：TEXT 格式码深挖、NUMBERVALUE/DATEVALUE 分隔符与
  解析、货币/日期格式边界；非 BMP 大小写（UPPER/LOWER/PROPER 代理对行为探针）。
  其他 locale 不属钉死标准，书面说明。
- **迭代 × 易失函数完整交互**、计算模式边界（引擎契约外的 Excel UI 行为书面说明）。
- 收口：答案键 + 文档披露所有剩余差异（对钉死标准应为零）。

## 8. M14：全量复核与收口

- 目录 × 矩阵 × semantics 逐项审计：无未实现项，或每项有书面降级 ADR。
- 全量重跑：`scripts/check.sh`、全量 bench（--fail-under 1.0）、两个 demo、
  smoke、perf  sanity、增量等价 fuzz。
- 文档总同步：README 状态行与全部数字、项目申报书（§2/§5 数字、附录 A 里程碑
  状态、**附录 C 改为「已关闭/书面降级」收口表**、附录 D 数字）、
  support-matrix、semantics、conformance-kit、ADR 0009 状态、PROVENANCE 汇总。
- 可选加分项：扩展 `examples/compare` 适配器数组通道，把 mbtexcel 对照扩到新
  分母（明确标注覆盖范围，不把旧分母数字冒充新分母）。
- 产出最终报告（执行日志尾部）：最终函数数、答案键总数与通过率、各桶计数、
  降级清单及 ADR 链接、全部检查点 commit 列表。

## 9. 检查点文档同步清单（每个里程碑/波次收口必做）

`README.md`、`项目申报书.md`、`docs/support-matrix.md`、`docs/semantics.md`、
`docs/adr/0009-full-conformance-endpoint.md`（里程碑状态）、
`corpus/cases/PROVENANCE.md`（新批 SHA/指纹/排除）、`corpus/schema.md`（若扩展）、
`docs/conformance-kit.md`（数字）、`docs/execution-log-m10-m14.md`。
历史 ADR 与 `docs/复审补充说明.md` 是历史文档，不改写。

## 10. 硬停止条件（仅这些情况停下来找用户）

1. Excel 版本指纹 ≠ 2610 / Build 20527（自动更新漂移）——停批、记录、报告。
2. 需要 push / 发布 / 改 CI 的动作——一律不做，留给用户。
3. 出现无法用「与 Excel 一致」裁定、且默认决策未覆盖的产品级歧义。
4. 需要破坏历史文件/旧契约才能推进的情况。
5. COM 环境失效（Excel 未注册、互操作关闭、对话框阻塞 headless 运行）。

除上述外：**按默认决策连续推进，把决策与理由写进执行日志和 ADR，不要等确认。**

## 11. 开工动作

1. `git status` 确认干净；`export PATH="$HOME/.moon/bin:$PATH"`。
2. 跑一遍基线：`bash scripts/check.sh` + `bash scripts/run-bench.sh corpus/cases
   --report _build/baseline.json`，确认 182 单测与 1,603/1,603（报告写 `_build/`，
   不覆盖入库报告）。
3. 读 `docs/adr/0009-full-conformance-endpoint.md`、`corpus/schema.md`、
   `corpus/cases/PROVENANCE.md`、`docs/semantics.md` 的缺口节。
4. 从阶段 0 开始，按 §4→§5→§6→§7→§8 顺序执行到 M14 收口。