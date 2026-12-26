# M10–M14 执行日志

> **历史记录**：本日志按日期保留 M10–M14 执行过程中的当时数字（包括 377/378 项单测等中间口径）；当前权威数字见根 [README.md](../README.md)（379 项单测、14,872/14,872，含 70 条 `bessel-legacy-approximation` 披露桶）。

本文件按日期记录 [附录 C 执行计划](附录C执行计划.md) 第二部分的实际执行过程：每步做了什么、证据在哪、哪些决定改变了计划。它不是规范，也不是 ADR；规范与决策分别见 `docs/规范/`、`docs/adr/`。

## 2026-11-24 阶段 0：基建与基线

### 基线

- `bash scripts/check.sh`：通过（ALL CHECKS PASS；moon check / build wasm-gc / build native / moon test / 零 IO 守卫）。
- `bash scripts/run-bench.sh corpus/cases --report _build/baseline.json`：1,603/1,603 通过（`match` 1,583、`clock-tolerance` 3、`excel-precision` 16、`surrogate-representation` 1），无差异。
- 基线 commit `7c39969`；工作区仅多出本计划文档（untracked）。

2026-11-24 续做时复核：`scripts/check.sh` 仍通过（182/182 单测），全量 bench 仍为
1,603/1,603，桶计数不变；COM 与 EXCEL.EXE 文件版本均为 `16.0.20625.20108`，
`AccessVBOM` 已恢复为未设置，无残留 EXCEL.EXE 进程。

### 生成器：参数化批入口

`corpus/excel/generate_corpus.bas`

- 新增 `Public Sub GenerateCorpusBatch(ByVal batchName As String)`：空批名报错；内部调用 `RunCorpus batchName, True`。
- `Private Sub RunCorpus(onlyName As String, Optional quiet As Boolean = False)`：`GetSpecFiles` 支持只取 `<onlyName>.tsv`；静默模式下以 `Err.Raise` 结束，不弹 MsgBox。
- 修复退出路径：`Cleanup` 标签处先保存 `runErrNum/runErrDesc`（`DeleteSheet`/`DeleteWorkbookName` 会 `Err.Clear`），再清理，最后按 `quiet` 决定弹窗或抛出。
- 旧入口 `GenerateCorpus`（全量）与 `GenerateCorpusOne`（写死 refs）行为不变：缺省 `quiet=False`，成功仍弹汇总框。

SHA-256：`7f88173ef3fd88164ac5fa38cdde613e4fedbb89482b6aadb7230a2c62d797cd`

### 批驱动：`corpus/excel/run_batch.ps1`

新建，PowerShell 5.1，把「打开 xlsm → 换模块 → 跑指定批 → 关闭」做成一键，且**不改仓库内 cases**：

- 参数：`-Batch`（必填）、`-WorkDir`（必填；布局必须是 `<WorkDir>\excel\generator.xlsm`、`<WorkDir>\spec\<Batch>.tsv`、`<WorkDir>\cases\`）、`-BasPath`（默认 `<WorkDir>\excel\generate_corpus.bas`）、`-AllowOtherExcel`。
- 校验：xlsm / bas / spec 缺一即失败；默认拒绝已有 `EXCEL.EXE` 进程（EXCEL COM 单实例纪律）。
- 打开前临时把 `HKCU:\Software\Microsoft\Office\16.0\Excel\Security\AccessVBOM` 置 1，并记录原值；`finally` 还原（原本不存在则删除键值）。
- Excel：`Visible/DisplayAlerts/ScreenUpdating = false`、`AutomationSecurity = 1`（保持宏启用）、`EnableEvents = false`。
- 删旧 `MoonCalcCorpus` 模块 → `Import` 当前 `.bas` → `$xl.Run("GenerateCorpusBatch", $Batch)`。
- `finally`：关闭工作簿（不保存）、`Quit`、`ReleaseComObject`、GC、还原注册表。失败时仍写 run 记录。
- 写 `<WorkDir>\cases\<Batch>.run.json`：status/failure、spec/bas/output 的 SHA-256、records/skipped、`excel_version`/`excel_build`、起止 UTC 时间。`.skipped.txt` 由生成器按既有约定输出。

SHA-256：`6aea1e63e0379b03e3b673108d7bec6675fe1efa6c51cd24882ab08b41a663b1`

### refs 批核对（阶段 0 验收项）

工作目录 `C:\mooncalc_work_phase0`（`refs.tsv` 一份、`refs` 批）：

- `status = ok`，103 条记录、3 条 skipped（`refs-names-025/026/027` 非法定义名，与历史一致）。
- 与入库 `corpus/cases/refs.json` 的 98 条共有记录逐条比对：`expected`、`grid`、`formula`、`names`、`tags` **全部一致**（0 差异；该批无 `now`）。
- 新跑比入库多 5 条：`refs-missheet-006`、`refs-missheet-007`、`refs-probe-003`、`refs-probe-004`、`refs-probe-006`。它们正是 `PROVENANCE.md` 记录的、按旧「声明子集语义」移出分母的 5 条（`INDIRECT`/`SUMSQ`/`COUNTBLANK` 不在旧 60 函数子集；`refs-probe-004` 为非稳态瞬态）。ADR 0009 已取代该口径；这 5 条是否回分母属于 M10/M11 的范围，本阶段不动历史文件。

结论：阶段 0 驱动与生成器可复用；输出可复现历史批（values 层面）。

## 2026-11-24 硬停止①：Excel 版本指纹漂移

### 现象

| 项 | 钉死标准 | 本次实测 |
| --- | --- | --- |
| 产品版本 | 2610 | 待定（见下） |
| COM `Application.Build` | 20527 | **20625** |
| `Application.Version` | 16.0 | 16.0 |
| EXCEL.EXE FileVersion / ProductVersion | 16.0.20527.20196 | **16.0.20625.20108** |
| 频道 | 当前频道 / Production::CC | Current Channel（`492350f6-…`）/ Production::CC；Home2024Retail |

`HKLM\SOFTWARE\Microsoft\Office\ClickToRun\Configuration\VersionToReport` = `16.0.20625.20108`，`ClientVersionToReport` 同值；`Platform = x64`。按微软月度频道 build 递增节奏（约 +100/月），20527 → 20625 对应版本 2610 → **2611** 的一次月度功能更新。

触发执行计划 §10 硬停止①：版本指纹 ≠ 2610 / Build 20527。已按纪律**停止新答案键批**，只做只读诊断。

### 只读诊断：全量旧批在 20625 上重生成比对

工作目录 `C:\mooncalc_work_phase0_all`，9 个 spec 批全部重跑（输出只在临时目录，未写仓库）：

| 批 | 入库 | 重生成 | 共有 | 差异（除 `now`） |
| --- | --- | --- | --- | --- |
| date | 113 | 113 | 113 | 0（32 条 `now` 捕获时间不同） |
| generic | 237 | 237 | 237 | 0（1 条 `now` 不同） |
| iter | 18 | 18 | 18 | 0 |
| logic | 101 | 101 | 101 | 0 |
| lookup | 135 | 135 | 135 | 0 |
| math | 168 | 168 | 168 | 0 |
| stat | 131 | 131 | 131 | 0 |
| text | 266 | 266 | 266 | 0 |
| refs | 98 | 103 | 98 | 0（另有 5 条历史排除项，见上） |
| **合计** | 1,267 | 1,272 | 1,267 | **0** |

即：旧语料 1,267 条在 2611/20625 上的 `expected`、`grid`、`formula`、`tags`、`names` 逐条完全相同；唯一的差异是 `date-now-*`/`gen-year-0005` 的 `now`（生成时刻捕获值，本就不是稳定期望，判定走 clock-tolerance）。

### 当前状态

- 已覆盖的 1,267 条语义在 2610 与 2611 之间**未见行为漂移**。
- 未覆盖的语义（M10 新函数、M11 的 R1C1/外部链接等、M12 动态数组族）没有任何跨版本证据。
- 按硬停止纪律，等待用户裁定后才继续生成答案键；裁定选项与建议见下。

### 待裁定

| 选项 | 内容 | 影响 |
| --- | --- | --- |
| A（建议） | 重钉目标标准到 2611 / 16.0.20625.20108：新立 ADR 记录漂移与本次诊断证据；旧 9 批与 probe 批保留原文件、PROVENANCE 增补「在 2611 上复现一致」；M10+ 新批全部用 2611 生成 | 标准前移一个月度版本；已覆盖语义有实证，未覆盖语义随新批一起钉在新版本 |
| B | 回退 Office 到 16.0.20527.20196（`OfficeC2RClient /update user updatetoversion=…`，需管理员） | 保持 2610 标准；但当前频道会自动再升级，且回退是系统级变更，需用户亲自操作 |
| C | 暂停一切答案键生成，只做不依赖新答案键的引擎/文档工作 | 不违反钉死纪律；但 M10/M12 的探针先行原则无法满足，会留下大量未验证实现 |
| D | 停止任务，等用户处理版本后再开会话 | 不作为 |

在用户裁定前，本日志只记录到此处；不产生任何新答案键。

### 用户裁定与检查点

- 2026-11-24 用户选择 **A：重钉到 2611 / 16.0.20625.20108**。
- 阶段 0 检查点已本地提交：`d26138f`（`chore(corpus): add parameterized Excel batch infrastructure`）。未 push、未发布、未改 CI。
- 依据与后续版本纪律见 [ADR 0010](adr/0010-excel-2611-version-repin.md)。下文新批次均以 2611 / Build 20625 为实机标准，历史文件不改字节。

## 2026-11-24 M12：动态数组函数族

### 探针与基建

- 新建 v4 运行器 `corpus/probes/run_probes2.ps1`：每条探针新建工作簿，消除 spill/CSE 元数据残留；显式转换 COM 数值/布尔标量；文本用前导单引号写入，避免文本型数字被 Excel 转成数值；记录失败阶段与完整文件版本；逐例及最终 finally 关闭 Excel。
- 编写 `corpus/probes/dynamic.tsv` 140 条，覆盖 FILTER/SORT/SORTBY/UNIQUE/RANDARRAY/ROWS/COLUMNS 的正常、边界、省略、错误、spill、`#` 与 CSE 交互。
- 实机结果：135 条有值，5 条 Excel 拒录；128 条转 `corpus/cases/dynamic.json`。7 条非稳态/后续里程碑探针和 5 条拒录项逐条记入 `dynamic.skipped.txt`。
- s12/s21 的 `ROWS(D4#)` 已由 ro002/ro014 收回；数组 demo 新增 FILTER/SORT 锚点与聚合后 56/56。

### 实现与归因

- 注册 7 个函数；SORT/SORTBY 使用稳定归并排序；UNIQUE 保留类型区别与大小写不敏感文本规则；FILTER 在普通公式中也对参数启用数组上下文。
- ROWS/COLUMNS 识别整列/整行完整维度；并集返回 `#REF!`。
- RANDARRAY 使用核心随机源；按 [ADR 0011](adr/0011-random-property-assertions.md) 新增 `property` 字段与 `random-property` 桶，14 条性质记录单列，不混入 match。
- 首轮 1,714/1,728：13 条 SORTBY 最小参数/键顺序解析问题、1 条 FILTER 普通公式上下文、2 条 TRANSPOSE 超出本里程碑；修正后 1,725/1,728，剩余 3 条 SORTBY 显式 order 校验问题。随后补强 RANDARRAY 文本/布尔/小数整数端点与负区间探针，最终 1,731/1,731。
- 最终桶：match 1,697、random-property 14、clock-tolerance 3、excel-precision 16、surrogate-representation 1；无失败。

### 验证与证据

- `moon test` 191/191（native + wasm-gc）；新增 8 个引擎回归测试与 1 个性质桶 codec 测试。
- `examples/array-demo` formulas=17、checks=56、failures=0；`examples/xlsx-demo` 65/65。
- playground 已成功构建 wasm；headless smoke 起初因现有 Chromium 缺少 `libnspr4/libnss3/libasound` 运行库未能启动。已将 `libnspr4`、`libnss3`、`libasound2t64` 解压到本地 `_build/chrome-libs` 并通过 `LD_LIBRARY_PATH` 加载，39 项 smoke 全部通过；未修改系统配置。
- 探针/结果/转换器/运行器/答案键 SHA-256 与版本指纹见 `corpus/cases/PROVENANCE.md` 的 M12 节。
- 历史 `corpus/cases/*.json` 字节未改；未 push、未发布、未改 CI。
- M12 检查点本地提交：`4aa6e9f`（`feat(engine): complete M12 dynamic array functions`）。

## 2026-11-24 M11：引用完整性

### 探针与契约

- 新建 v5 运行器 `corpus/probes/run_probes3.ps1`，保留 v4 字节不变；新增可选第八列 JSON，支持表序、宿主表、工作簿/表级名称、Date1904、R1C1 与外部工作簿开/关状态。
- `corpus/probes/m11.tsv` 82 条：3D 16、作用域名称 16、省略实参 18、R1C1 15、外部链接 16。81 条有效转 `m11.json`；1 条越界 R1C1 被 Excel 拒录。
- Grid 向后兼容增加 `sheetOrder`、`referenceStyle`、`date1904`；名称键扩展为 `SHEET!NAME`；外部缓存使用 `[Book.xlsx]SHEET!A1` 键，核心零 IO。

### 实现与归因

- 新增 `Sheet3D` AST，按表序展开为多区域并集；标量输出 `#REF!`、缺起止表 `#NAME?`。
- 名称解析改为局部优先、工作簿回退，名称体继承定义表，环守卫包含作用域。
- 外部引用归一为 `[BOOK]SHEET` 命名空间；缺工作簿 `#REF!`，源表缺失按 Excel 回退首个可用表。
- R1C1 在解析期按宿主格转换为 A1；仅 `referenceStyle="r1c1"` 启用，A1 混用返回 `#NAME?`。
- 省略实参解析通用化；已探针函数按 Excel 默认处理，`INDEX(...,1,)` 等显式错误单独修正。
- 首轮 1,803/1,812：8 条 R1C1 被 bench 的 A1 预解析拦截、1 条全空白外部源被转换器省略；修正后 1,812/1,812。
- 增量依赖图覆盖 3D/作用域名称/外部键；R1C1 增量全量回退、explain `oversized`，并在 JSON 响应公开该标记。

### 验证与证据

- `moon test` **202/202**（native + wasm-gc）；新增 10 个引擎回归与 1 个 codec 契约测试。
- 全量 **1,812/1,812**：match 1,778 + random-property 14 + clock-tolerance 3 + excel-precision 16 + surrogate-representation 1。
- 探针/结果/转换器/运行器/答案键 SHA-256 与版本指纹见 `corpus/cases/PROVENANCE.md` 的 M11 节。
- 历史答案键字节未改；未 push、未发布、未改 CI。
- M11 检查点本地提交：`a3fa8c9`（`feat(engine): complete M11 reference semantics`）。

## 2026-11-24 M10 W0：函数目录钉死

- 从 Microsoft Support 官方字母目录提取 520 个函数名，校正页面拼写 `BETA.INVN` → `BETA.INV`。
- 用 v5 运行器在 Excel 2611 逐条执行 `=NAME()`：508 个已注册，12 个未注册；已知函数缺参拒录作为已注册证据。W6 补充探针判定 `TINV` 的有效形式 `=TINV` 返回 `#NAME?`，从分母移除。
- 减去当前 69 个实现，M10 分母 = **439**：W1 113、W2 48、W3 119、W4 73、W5 23、W6 63。
- 初始三分：421 纯计算、2 随机性质、17 降级候选；目录与波次见 `corpus/spec/catalog.tsv` 与 `docs/function-catalog.md`。
- 官方来源：<https://support.microsoft.com/en-us/excel/excel-functions-alphabetical>。
- 探针 520 条，版本指纹 2611 / Build 20625 / 16.0.20625.20108；SHA-256 见目录文档。
- W0 检查点本地提交：`2628a38`（`docs(corpus): pin Excel 2611 function catalog`）。

### W1–W6 实机采集

- 六波共 7,600 条探针（W1 1,735、W2 736、W3 2,628、W4 1,261、W5 440、W6 800），串行在 Excel 2611 上运行，未并发启动 Excel。
- 转答案键 7,506 条（W1 1,696、W2 728、W3 2,614、W4 1,261、W5 438、W6 769）；拒录/排除 94 条，逐条保留在 `wN.skipped.txt`。
- W1 修正 160 条 CSV 引号包裹的公式；W3 因体量分两批运行并合并指纹；W1/W2/W3/W6 的不足 15 条函数已补足。
- W3 的 19 条随机记录改用 ADR 0011 性质断言，2 条非稳态随机分支/空白端点案例转入 skipped。
- TINV 补充探针显示有效形式 `=TINV` 返回 `#NAME?`，目录修正为未注册，M10 分母由 440 调整为 **439**。
- 14 个离线宿主依赖函数按 [ADR 0012](adr/0012-offline-host-function-degradation.md) 书面降级；ENCODEURL/FILTERXML/HYPERLINK 保持本地实现。
- 证据检查点本地提交：`c661362`（`test(corpus): collect M10 real-Excel wave evidence`）。

## 2026-11-25 附录 C 修复会话：R0 保全与审计基线

- 计划文档先行提交 `38adcbf`（`docs: add appendix C remediation plan (audit baseline)`）。
- 工作区 73 个真实 WIP 文件原样保全为 `27d3e1b`（`wip: preserve M10 W1-W6 implementation (gate red)`），共 21,309 行新增、871 行删除；`.qoder/` 明确排除并加入 `.gitignore`。该提交是恢复点，不是通过检查点。
- 未使用 reset/clean/checkout；旧 11 个答案键文件未改。当前 main 起点为 `27d3e1b`，其父提交为 `dcb31f1`。
- COM 预检通过：Excel `Application.Version=16.0`、`Build=20625`，与 ADR 0010 钉死标准一致。
- 带 `ulimit -v 4000000` 与 `timeout 300` 的全量基线在 `w1-w1-areas-010` 物化全网格后 SIGSEGV（exit 139），与独立审计一致；未写入库 `real.json`。
- 用 `_build/r0-batches/<batch>` 单文件隔离目录逐批复跑：旧 11 批、dynamic、m11、w2、w5 全部通过；w1 SIGSEGV；w4 SIGABRT；w3 **2,224/2,614（390 失败）**；w6 **718/769（51 失败）**。报告留在 `_build/r0-*.json`，不作为权威入库报告。
- R1 起点崩溃项：AREAS 全网格/整行、ISOWEEKNUM serial 0、CHOOSECOLS/CHOOSEROWS 负索引；另有 `w1_test.mbt` 的 `println` 违反零 IO 守卫。

### R1 解除崩溃后的新增归因

- AREAS 改为引用几何/并集元数据计数；ISOWEEKNUM serial 0 回到 1900-01-00 的 ISO 周 52；
  CHOOSE 负索引测试 Helper 的 D4 锚点坐标已修正，并补极值回归。
- 引用元数据模式揭示并修复 ROWS/COLUMNS 对空 cells 几何的 panic；`D4#` 在元数据模式保留真实 spill 尺寸。
- 删除 W3 AGGREGATE 调试 `println`；当前 `src/` 零 IO 守卫扫描无命中。
- 崩溃移除后，W1 另有 159 条、W4 另有 317 条历史半成品失败，不能按“仅 w3/w6 失败”假设收口；
  R1 门禁因此包含这些已暴露语义修复，R2 继续逐键归因。
- W3 已收口 ERF/ERFC/PRECISE、AGGREGATE 14–19 与数组形式、COMBINA 引用标量化、ODD/EVEN、
  SQRTPI、SUMX2*、DEC/BIN/OCT/HEX 边界；W6 稳定分母 766/766。
- W1 已修复 beta/Student 正则化、F 分布、LINEST/LOGEST 系数顺序/常量项/统计形状、
  XMATCH/LOOKUP/FREQUENCY/MINA/KURT/Z.TEST 等；ETS 按固定候选表与谱检测实现中。
- 新增宿主侧契约：WEBSERVICE URL 响应映射、GETPIVOTDATA 透视缓存注入；codec/CLI/wasm
  共用网格 JSON，增量服务快照深度复制后变更触发全量回退。

## 2026-11-25 F1：W4 财务族收口

- 起点：W4 1,172/1,261，89 失败；门禁 297/299。逐键归因确认 IPMT/PPMT 参数顺序为
  rate→per→nper→pv，答案键可信，未重生成或修改 W4 键。
- 摊还族：type=1 首期利息为 0，后续利息按 `/ (1+rate)` 时序；CUMIPMT/CUMPRINC 的
  start 向上取整、end 向下取整，type=1 使用独立余额和；per<1、per>nper、布尔 pv 拒录；
  负利率在 `r>-1` 且不溢出的范围合法；长 nper 的 PMT 渐近分支修正符号。
- 债券族：修复 COUPNCD/COUPPCD 在 settlement 越过名义券息日后的 schedule 循环；
  ODDFPRICE/ODDFYIELD 增加长首付息期 schedule，Actual/Actual 的 DSC 按实际券息期
  折算，basis 2/3 使用前一券息日；DURATION/MDURATION 闰年月末 schedule 恢复。
- TIME：负分量与非有限值报 `#NUM!`，h/m/s 分别截断，总秒数超过 32-bit 上限报 `#NUM!`。
- RATE 采用最多 20 次牛顿迭代并拒绝负 guess/布尔 pv/无解；XIRR 拒绝负 guess，日期 0
  与低利率根增加括号回退；IRR 零根归一。实机探针 `f1_finance_clarify`、
  `f1_solver_clarify`、`f1_bond_components` 的 meta 均为 Build 20625 / 16.0.20625.20108。
- 财务迭代答案保留 Excel 的容差内非精确根，bench 新增单列
  `financial-solver-tolerance`（仅七个财务标签、绝对差 ≤1e-8），语义与 schema 已披露。
- 验证：W4 **1,261/1,261**；新增财务回归后 `moon test` **303/303**；全量 **9,598/9,598**。
- TIMEVALUE 的 `ds+frac-ds` 表面像恒等式，但实机答案键保留 serial 加减尾差，按“真实 Excel
  唯一裁判”保留该舍入路径，不做数学化简。

## 2026-11-25 F2：1904 双纪元接通

- `serial_date` 增加纪元实现：1904 serial 0=1904-01-01、无幻影日、上界 2957003，
  与 1900 相差 1462 日；旧 pub API 保留 1900 包装，新增 `*_system` 侧契约。
- DATE/YEAR/MONTH/DAY/EOMONTH、WEEKDAY/ISOWEEKNUM/WEEKNUM/YEARFRAC、EDATE、
  WORKDAY/NETWORKDAYS、TEXT、DATEVALUE/TIMEVALUE 与算术文本日期转换读取
  `Grid.date1904`；codec 既有字段直接接通，旧 `recalc` 契约不变。
- 验证：date1904 **35/35**；旧 date/iter 批无回归；全量 **9,598/9,598**。

## 2026-11-25 F3：zh-CN 日期解析与语义披露

- DATEVALUE 与数值文本转换新增 `YYYY年M月D日`，经当前纪元日期往返校验；
  `DATEVALUE("2024年2月29日")=45351`。
- `docs/semantics.md` 将“其余 locale 一律 #VALUE!”改为钉死 zh-CN 口径，并披露 1904
  支持与财务求解容差桶；`corpus/schema.md` 同步比较策略。
- 验证：locale_zhcn **29/29**、numbervalue_clarify **20/20**；全量 **9,598/9,598**。

## 2026-11-25 F4：PROVENANCE 证据登记补全

- 补齐 date1904/tinv/webservice_offline/getpivotdata_offline/host_evaluate/host_variants
  与 date1904/iter_volatile/locale_zhcn/nonbmp_case/numbervalue_clarify 共 11 个漏登文件。
- F1 三组探针的 spec/results/meta 共 9 个文件一并登记；结果 JSON 与 meta 文件模式从
  Windows 复制带入的 755 归一为 644。
- tinv/host_variants 的 v5 sidecar 与当前 v5.1 字节歧义就地披露，不冒充历史生成字节。
- `python3 scripts/audit-corpus.py`：登记 SHA 全部实测匹配，meta 指纹无错误，coverage_gaps 为空。

## 2026-11-25 F5：M10 对外账目同步

- `corpus/spec/catalog.tsv` 的 422 个已注册未标记项全部翻为 yes；最终 **497 yes＋12 degraded＋11 no**，
  与 registry 的 509 个名字精确一致。`scripts/finalize_catalog.py` 与新增
  `scripts/generate_support_matrix.py` 可复跑三方核对。
- `docs/support-matrix.md` 重建为 509 行函数矩阵（493 普通已实现＋2 宿主注入＋2 随机性质＋12 降级），
  保留引用/数组非函数语义；每行含规格计数、权威语料计数与说明。
- 逐函数 ≥15 复核无缺口；贴线项 T.TEST/MIDB/ERF.PRECISE/RANK 各 15/15；
  GETPIVOTDATA 37/37、WEBSERVICE 19/19 已合并跨文件证据；AVERAGE 22、COUNT 43、IFS 15。
- README、项目申报书、ADR 0009、复审补充说明、demo、conformance-kit、semantics 与
  function-catalog 同步到 509/497/12、9,598/9,598、303/303；历史里程碑数字保留时点标注。
- `corpus/reports/real.json` 由带 `ulimit -v 4000000` 的全量跑分更新：**9,598/9,598**；
  8,669 match + 839 excel-precision + 48 financial-solver-tolerance + 38 random-property +
  3 clock-tolerance + 1 surrogate-representation。
- 验证：`audit-corpus.py` coverage_gaps 为空；目录×registry×矩阵 509 个名字精确相等；
  全量 100%、门禁 303/303（F5 时点；F6 新增参考形态 fuzz 后为 304/304）。

## R2–R8 检查点台账（2026-11-25 最终复核）

| 检查点 | 范围 | 结果 | 提交 |
| --- | --- | --- | --- |
| R2 | W3 数学/工程 390、W6 数据库/兼容 51 失败 | 逐键修复，W3 2,614/2,614、W6 766/766 | `658176c`（历史 WIP 保全提交） |
| R3 | TINV 分母、3 条瞬态键、PHONETIC/RANDBETWEEN/dynamic/refs 证据卫生 | TINV 44 键、瞬态键移出、dynamic 135 键、refs 回收 | `658176c` |
| R4 | 14 个宿主依赖候选复审 | WEBSERVICE/GETPIVOTDATA 改注入实现；12 项书面降级，32 条稳定离线键 | `658176c` |
| R5 | 5 条历史 refs 排除项 | 重探针全部回收，旧 refs/excluded 字节冻结 | `658176c` |
| R6 / F5 | M10 函数广度与对外账目 | 509 注册＝497 已实现＋12 降级；矩阵/目录/registry 一致 | `3ad5e9a` |
| R7 / F2–F3 | M13 1904/locale/Unicode/迭代易失 | date1904 35、locale 29、非 BMP 21、迭代易失 20 全过 | `9326415`、`47c7a95` |
| R8 / F6 | M14 全量复核 | 9,598/9,598、304/304、demo/smoke/fuzz/SHA 全绿 | 本次最终提交 |

R2–R5 的历史修复曾集中保全在 `658176c`，这是已发生的事实；本轮 F1–F6 已拆成独立小提交，
后续不再重复“一锅烩”。执行日志保留历史，不用新提交倒写旧历史。

## 最终报告（M14 收口）

- **函数**：官方候选 520；钉死版本注册 509＝497 已实现＋12 书面降级；未注册 11。
- **答案键**：9,598 条，9,598/9,598（100%）；旧 11 个 cases 文件字节冻结。
- **桶计数**：match 8,669；excel-precision 839；financial-solver-tolerance 48；
  random-property 38；clock-tolerance 3；surrogate-representation 1。
- **门禁**：`bash scripts/check.sh` 全绿，native + wasm-gc 共 304/304，零 IO 守卫通过。
- **端到端**：xlsx-demo 65/65；array-demo 56/56；headless smoke 39 项全过。
- **增量等价 fuzz**：原 300 轮 mixed＋200 轮 fast-path；新增 100 轮参考形态
  （每轮同时验证 3D/作用域名称/外部簿与 R1C1 全量回退），全部与全量重算逐字段一致。
- **证据**：PROVENANCE 新登记 20 个文件 SHA-256 实测匹配；`audit-corpus.py`
  meta 指纹无错误、coverage_gaps 为空；目录×registry×矩阵 509 个名字精确相等。
- **降级清单**：CALL、REGISTER.ID、CUBEKPIMEMBER、CUBEMEMBER、CUBEMEMBERPROPERTY、
  CUBERANKEDMEMBER、CUBESET、CUBESETCOUNT、CUBEVALUE、RTD、IMAGE、STOCKHISTORY。
  WEBSERVICE/GETPIVOTDATA 是宿主注入实现，不计入降级。
- **未注册 11 项**：DETECTLANGUAGE、EUROCONVERT、GROUPBY、JIS、PERCENTOF、PIVOTBY、
  REGEXEXTRACT、REGEXREPLACE、REGEXTEST、TRANSLATE、TRIMRANGE；实机 `=NAME()` 已裁定。

### 审计发现 × 修复提交

| 审计发现 | 修复/收口提交 |
| --- | --- |
| W4 89 失败＋2 单测：摊还时序、布尔 pv、per/负利率、债券 schedule、TIME、求解器 | `e7503ef` |
| date1904 27 失败 | `9326415` |
| zh-CN DATEVALUE 1 失败与语义披露 | `47c7a95` |
| PROVENANCE 漏登 11 文件与 v5/v5.1 字节歧义 | `4bb4bb9` |
| 对外 69/1,812/100% 旧账与 catalog 422 项未翻 | `3ad5e9a` |
| R2–R5 历史数值/证据/降级/refs 缺口 | `658176c` |
| M14 参考形态 fuzz、最终数字与日志 | 本次最终提交 |

### 更正记录：摊还族“假绿”误判已证伪

`IPMT(rate, per, nper, pv)` 的真实参数顺序是 rate→per→nper→pv；
`=IPMT(0.05/12,360,200000,1)` 的极小负值与 `=IPMT(0.05/12,1,360,200000)` 的
-833.33 均由现有答案键和实机探针支持。答案键可信，未重生成 W4 键；修复的是引擎边界、
期初时序、schedule 与迭代精度。TIMEVALUE 的 `ds+frac-ds` 同样按实机舍入尾差保留，
不以数学恒等式覆盖 Excel 行为。

## 2026-11-26 M15：剩余引用与 TEXT 语义缺口

- 词法优先解析后续跟随 `!` 的数字开头表名与 3D 表名，覆盖 `2024Data!A1`、
  `2024!A1`、`1E3!A1`、`2024.5!A1`、中文表名及 `SUM(2024Data:2025Data!A1)`；
  不含 `!` 的数字与科学计数法保持原语义。
- TEXT 新增分数格式的有界连分数近似、分子/分母占位规则、假分数与零分数省略；
  新增 locale/货币前缀、系统日期时间、简中/英文/日文/韩文日期名称，以及条件段
  未命中时的 General 大数/小数表征。
- **宿主 API 裁定**：`Application.Evaluate` 接受 `[Red]` 等颜色码，但单元格
  `Range.Formula`/`Formula2` 返回 `#VALUE!`。引擎契约对应单元格公式，因此保持
  颜色码 `#VALUE!`；差异探针 `m15_text_reference6` 完整留证，未混入主分母。
- 实机探针：六批研究探针 224 条＋独立审查补充批 30 条；最终 normal/dynamic 单元格
  公式批共 254 条，Excel Build 20625 / 16.0.20625.20108。转换得到 **253 条答案键**，
  1 条 `m15-refb-005` 被 Excel 拒绝录入，原因记录在 `m15_cell_text.skipped.txt`。
- 独立审查补充修复：`0` 分母左补零、`#` 占位不补位的无限循环、混合段货币前缀、
  日期填充字符与 AM/PM 大小写/locale；超长 LCID 的回绕行为经实机确认与 Excel 一致。
- 验证：M15 **253/253**；全量 **9,851/9,851**（8,922 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；`scripts/check.sh` **308/308** native + wasm-gc；
  xlsx-demo **65/65**、array-demo **56/56**、headless smoke 通过。
- 目录/registry/矩阵仍为 509＝497＋12；TEXT 权威记录增至 547 条，无函数低于 15 条。

## 2026-11-26 M16a：空工作表与整轴 INDEX

- 实机 48 条探针确认：`Grid.sheet_order` 声明的空表按空白工作表求值；未声明表仍
  `#REF!`。3D 聚合、ISBLANK/ISREF、CELL、整列/整行维度与空表增量更新均纳入验证。
- INDEX 的整列/整行 base 使用完整网格边界，used-range 外空白格返回 0；超过
  1,048,576/16,384 返回 `#REF!`，整轴负索引返回 `#VALUE!`。只物化选中子区域，
  `row=0`/`col=0` 保留 full_height/full_width 元数据，不分配整张空白网格。
- 缺表解析与增量 `grid_sheet_exists` 统一使用“sheet_order 或网格单元格声明存在”。
- 验证：M16 引用批 **48/48**；全量 **9,899/9,899**（8,970 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **310/310** native + wasm-gc。

## 2026-11-26 M16b：CSE/动态锚点拓扑依赖

- 新增 85 条数组答案键，覆盖反向键序、跨表链、普通公式前驱、CSE↔动态互依赖、
  spill follower、嵌套 `INDIRECT`、元数据引用、软依赖假环、硬环与直接自环。
- CSE/动态锚点改为统一依赖图拓扑求值；布局录入顺序决定无依赖溢出冲突胜者。
  软依赖（空白 follower/INDIRECT）只在不会闭合硬依赖环时加入，字面量不产生软依赖。
- 元数据函数 `ROWS/COLUMNS/AREAS/ISREF/CELL("address")` 不制造值依赖；CSE follower
  与锚点一起进入环检测，循环结果 0 且 `circular:true`。循环 CSE 先校验选区边界。
- 独立复审补充批 16 条中 15 条入库；`m16-review-016` 的 CSE 宿主选区超出工作表
  最大列，记入 skipped，不伪装成 Grid 可寻址语义。
- 验证：M16 合计 **133/133**；全量 **9,984/9,984**（9,055 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **313/313** native + wasm-gc。

## 2026-11-26 M17：TEXT 格式审计

- 新增 97 条答案键：常见日期/数字格式、毫秒、era 年、会计格式、德/意/法/俄 locale
  日期名称、货币前缀/后缀与条件段边界。
- 毫秒按 `.0/.00/.000` 精度舍入并处理分/时/日进位；超过 3 位小秒返回 `#VALUE!`。
  `mmmmm` 输出本地化月份首字，`e/ggge` 输出公历年。
- 四段数字格式仅在第四段含 `@` 时合法；会计格式按所选段语法输出括号/空格/零短横线，
  货币前缀只属于该段。locale 名称新增德、意、法、俄，未知 locale 仍回退简中。
- 独立复审补充 20 条探针，17 条入库；3 条不含数字占位符的会计零格式被 Excel 拒录，
  记入 `m17_text_review.skipped.txt`。
- 验证：M17 **97/97**；全量 **10,081/10,081**（9,152 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **317/317** native + wasm-gc。

## 2026-11-26 M18：locale 日期名称扩展

- 用同一 Excel 2611 实例批量采集 16 种 locale ×（12 个月份＋7 个星期）×（全称＋缩写）
  ＝608 条探针，全部转答案键；无拒录。
- 新增西班牙、葡萄牙、荷兰、波兰、瑞典、丹麦、挪威、芬兰、捷克、希腊、土耳其、
  阿拉伯、希伯来、泰文、印尼、乌克兰名称表；`scripts/generate_locale_names.py`
  从实机结果生成 `src/engine/locale_names.mbt`，不手写期望。
- 验证：M18 **608/608**；全量 **10,689/10,689**（9,760 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **318/318** native + wasm-gc。

## 2026-11-26 M19：高级 locale 与 DBNum 格式

- 新增 94 条答案键，覆盖日本 era 分界、`[DBNum1]`–`[DBNum4]` 数字/日期/时间/累计字段、
  零字符、十位中文、字面量数字、混合分段状态与科学/分数/百分比拒绝路径。
- 日本 era 实现明治、大正、昭和、平成、令和分界；DBNum 时间字段按格式宽度输出
  `○/○○`、`零/零零` 或全角数字，日期月份/日期使用中文数十位规则。
- 混合日期/数字分段递归时继承所选段 locale/DBNum/货币前缀，不再丢失状态；DBNum
  科学计数、百分比、分数返回 `#VALUE!`，与实机一致。
- 验证：M19 **94/94**；全量 **10,783/10,783**（9,854 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **320/320** native + wasm-gc。

## 2026-11-26 M20：locale AM/PM 文本

- 对 24 种 locale 分别采集上午、下午、大写与小写格式，共 72 条探针并全部入库。
- 挪威、芬兰、捷克、希腊、土耳其、阿拉伯使用本地时段文本；其余已支持 locale 保持
  `AM/PM`。显式 locale 下小写 `am/pm` 不改变固定大小写，默认 zh-CN 仍输出上午/下午。
- 验证：M20 **72/72**；全量 **10,855/10,855**（9,926 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **321/321** native + wasm-gc。

## 2026-11-26 M21：TEXT 分段与缩放边界

- 新增 50 条答案键，覆盖空四段、零值隐藏、条件段负号、多百分号、连续填充符、
  千分位缩放、转义/引号字面量与 `#/?` 零值占位。
- 空第四段合法；条件正文已有负号时抑制自动负号；重复百分号非法；连续 `*` 填充符
  保留 Excel 的空格占位。其余缩放与转义规则经全量回归确认。
- 验证：M21 **50/50**；全量 **10,905/10,905**（9,976 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **322/322** native + wasm-gc。

## 2026-11-26 M22：locale 名称与 AM/PM 再扩展

- 新增 16 种 locale × 38 条月份/星期名称＝608 条答案键，另加 48 条上午/下午探针，
  全部入库；累计显式 locale 名称覆盖 40 种。
- 新增罗马尼亚、匈牙利、斯洛伐克、斯洛文尼亚、克罗地亚、保加利亚、爱沙尼亚、
  拉脱维亚、立陶宛、越南、马来语、繁中、墨西哥西语、葡萄牙（葡萄牙）、塞尔维亚、
  格鲁吉亚语；`locale_names_extra.mbt` 由实机结果生成。
- 验证：M22 **656/656**；全量 **11,561/11,561**（10,632 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **323/323** native + wasm-gc。

## 2026-11-26 M23：TEXT 确定性差分审计

- 组合 240 组数字、日期、分段、缩放、DBNum 与 locale 格式，全部转答案键。
- 首轮 226/240，14 条差异均为 `0#`/`0?` 整数占位顺序；改为按原始占位符模式渲染，
  非零补零、零值尾空格、`?0` 前导空格，修复后 240/240。
- 验证：M23 **240/240**；全量 **11,801/11,801**（10,872 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **324/324** native + wasm-gc。

## 2026-11-26 M24：深度 TEXT 差分

- 新增 300 条组合探针，覆盖混合整数占位、分组首段、百分比/缩放/科学计数、长日期
  token、条件段与 DBNum/locale 交互，全部入库。
- 首轮 183/300；117 条差异统一归因到整数占位模型。改为“数字右对齐到完整占位符串”，
  未使用 `0` 补零、`?` 补空格、`#` 省略，零值不占数字位；分组多数组逐段渲染首段。
  修复后 300/300，M23 与既有格式回归同时保持全绿。
- 验证：M24 **300/300**；全量 **12,101/12,101**（11,172 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **325/325** native + wasm-gc。

## 2026-11-26 M25：TEXT 舍入与非法格式边界

- 新增 300 条探针，覆盖十进制舍入临界、极大/极小数、日期序列边界、DBNum 日期与
  非法格式拒绝，全部入库。
- 首轮 296/300，4 条均为负数舍入到零的负号处理；普通数字/固定分母省略负号，可选
  分数整体省略时保留负号。修复后 300/300。
- 验证：M25 **300/300**；全量 **12,401/12,401**（11,472 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **326/326** native + wasm-gc。

## 2026-11-26 M26：标量语义差分

- 新增 300 条标量探针，覆盖空白/文本型数字/布尔/错误参与算术、比较、拼接，混合区域
  聚合与 IF/IFERROR/N/T/VALUE/IS*/TYPE/AND/OR 惰性求值，首轮 300/300。
- 本批未修改引擎；作为跨函数类型强制与错误传播的独立回归证据入库。
- 验证：M26 **300/300**；全量 **12,701/12,701**（11,772 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **326/326** native + wasm-gc。

## 2026-11-26 M27：查找/引用/日期差分

- 新增 94 条探针，覆盖 MATCH/XLOOKUP 模式、INDEX 零/负索引、OFFSET/INDIRECT、
  日期序列边界、zh-CN 日期解析与空白/错误查找值。
- 首轮 82/94；修复普通区域 INDEX 负索引 `#REF!→#VALUE!`，精确 VLOOKUP/HLOOKUP
  的空白查找值不再命中空白格或数值 0。日期与其余查找路径首轮即一致。
- 验证：M27 **94/94**；全量 **12,795/12,795**（11,866 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation）；门禁 **327/327** native + wasm-gc。

## 2026-11-26 M28：数学/工程/复数差分

- 新增 253 条探针，覆盖负位舍入、取整符号、MROUND、进制转换、复数运算与条件聚合。
- 修复 `MROUND(0,-1)=0`；非空文本的 `<>x` 条件现在包含空白格。`IMPOWER` 的近零实部
  跨库尾差按 ADR 0013 使用 `complex-precision` 绝对分量桶，仅限 `IM*` 文本。
- 验证：M28 **253/253**（252 match＋1 complex-precision）；全量 **13,048/13,048**
  （12,118 match + 839 excel-precision + 48 financial-solver-tolerance +
  38 random-property + 3 clock-tolerance + 1 surrogate-representation +
  1 complex-precision）；门禁 **328/328** native + wasm-gc。

## 2026-11-26 M29：文本函数差分

- 新增 140 条探针，覆盖 Unicode 大小写、LEN/LENB、TRIM/CLEAN、查找替换、截断、
  文本拼接与 NUMBERVALUE 分隔符边界。
- 修复 LENB 对 ß/€/• 等窄字符的宽度；NUMBERVALUE 的 `%` 可作为十进制分隔符，
  空十进制分隔符下百分号返回 `#VALUE!`。
- 验证：M29 **140/140**；全量 **13,188/13,188**（12,258 match + 839 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation + 1 complex-precision）；门禁 **329/329** native + wasm-gc。

## 2026-11-26 M30：逻辑/信息/数据库差分

- 新增 155 条有效答案键，覆盖逻辑急切/惰性错误、IS*/TYPE/ERROR.TYPE、SHEET/SHEETS、
  FORMULATEXT/CELL 与数据库函数 criteria。
- 首批 19 条因探针 setup 错误被 Excel 拒录；修正表头、criteria 文本和公式等号后
  全部重跑入库，拒录原因保留在 `m30_logic_db.skipped.txt`。
- 本批未修改引擎，155/155 首轮全过；全量 **13,343/13,343**、门禁 **329/329**。

## 2026-11-26 M31：统计函数差分

- 新增 67 条答案键，覆盖矩/分位数/排名/频数、回归与分布函数边界。
- KURT 改为样本标准差标准化四次矩的 Excel 运算顺序；TREND/GROWTH 接受标量新 X；
  BINOM.INV 实现为累积概率首次达到 alpha 的最小 k。
- 验证：M31 **67/67**；全量 **13,410/13,410**（12,470 match + 849 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation + 1 complex-precision）；门禁 **330/330** native + wasm-gc。

## 2026-11-26 M32：日期/时间差分

- 新增 120 条答案键，覆盖 DATE/EDATE/EOMONTH、周类型、YEARFRAC、工作日与时间边界。
- 修复 TIME 分量上限 32767、TIMEVALUE 超限时分秒与多日取模；HOUR/MINUTE/SECOND
  统一按最近秒归一化，半秒并列向下，保留既有 SECOND 答案键。
- 验证：M32 **120/120**；全量 **13,530/13,530**（12,590 match + 849 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation + 1 complex-precision）；门禁 **331/331** native + wasm-gc。

## 2026-11-26 M33：动态数组函数差分

- 新增 82 条答案键，覆盖 CHOOSECOLS/CHOOSEROWS、TAKE/DROP 轴向边界、EXPAND、
  HSTACK/VSTACK、TOCOL/TOROW、WRAPCOLS/WRAPROWS、TRANSPOSE 与 SINGLE 的
  CSE/动态/普通公式交互。
- 修复 TAKE/DROP 在普通公式中先校验轴值再拒绝第三参数；注册 SINGLE，引用先隐式
  交叉，非引用动态数组取首值，17 条实机键满足每函数至少 15 条规则。
- 验证：M33 **82/82**；全量 **13,612/13,612**（12,672 match + 849 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation + 1 complex-precision）；门禁 **332/332** native + wasm-gc。

## 2026-11-26 M34：LAMBDA 回调族差分

- 三批探针共 254 条，200 条转答案键；28 条 Excel 拒录，21 条混合二维/长列向量 MAP
  或超过 512 层原生递归保护的边界另存 skipped，原因逐条保留。
- 修复直接 LAMBDA 调用错参错误、Unicode/单元格形参、定义名称工作簿作用域、LET omitted、
  MAP 1×1 不广播、REDUCE/SCAN 回调标量化、MAKEARRAY 整数维度与 ISBLANK omitted。
- 实机确认递归至少 500 层可计算；原生超过约 1,000 层会爆栈，故设 512 层保护返回 `#NUM!`。
- 验证：M34 **200/200**；全量 **13,812/13,812**（12,872 match + 849 excel-precision +
  48 financial-solver-tolerance + 38 random-property + 3 clock-tolerance +
  1 surrogate-representation + 1 complex-precision）；门禁 **336/336** native + wasm-gc。

## 2026-11-27 Q0：分母守卫基建

- 新增 `scripts/audit-exclusions.py`：扫描 62 个 skipped 文件（195 条）与 6 个非空转换器
  EXCLUDED（32 条），分类 Excel 拒录、非稳态、重复 id、替代证据与引擎限制；校验原因、
  转换器/skipped 一致性及 cases/skipped 重号。重复计数在 skipped 与转换器间按键去重。
- 扩展 `scripts/audit-corpus.py`：校验 M10 汇总行实际 records 数与截断 cases SHA 前缀，
  并检查 w1ttest/w1ttest2 的 results/meta 是否登记；排除审计结果纳入总退出码。
- 守卫自检精确暴露 F1/F2/F3/F6/F7：27 条引擎限制红旗（M34 26、M16 1）、2 条 IFS 缺原因、
  RAND/RANDBETWEEN 证据与转换器原因问题、M10 三处 SHA/条数问题及 4 个 T.TEST 证据漏登。
  自检 JSON 留存 `corpus/reports/q0-audit-exclusions.json` 与 `q0-audit-corpus.json`。
- Q0 按计划豁免零红旗门；`bash scripts/check.sh` **336/336**，带护栏全量 bench
  **13,812/13,812（100%）**，桶计数与 M34 一致。历史 cases JSON 字节未改。

### 更正记录（2026-11-27，追加不改写历史）

- M34 的排除总数是 **26**，不是 21：20 条 MAP 混合形状、5 条递归、1 条 review-007。
  上文 M34 的“21 条”是错误汇总；25 条还原后失败、1 条（review-007）引擎本来可通过。
- 上文“约 1,000 层爆栈”与实机 COUNTX(1000/1024/1025/2000/5000) 均返回原值矛盾；
  以新探针复验结果为准，Q2 将重测边界并追加最终更正。

## 2026-11-27 Q1：MAP 混合形状通用语义

- 首次探针触发 Excel 文件版本硬停止（20108→20142）；用户裁定继续，新立 ADR 0015
  重钉到 16.0.20625.20142。未使用漂移前任何未生成结果。
- 生成 160 条系统形状探针（64 推导 + 64 留出 + 32 类型/模式边界）与 240 条固定种子
  随机差分。整批复跑结果一致；留出集验证通用规则，不按键凑数。
- 裁定 MAP：结果最大行×最大列；有效区域最小行×最小列；有效格按结果行主序扁平索引
  读取各输入，索引越界取输入末值；有效区域外直接 `#N/A` 且不调用回调。首标量按 1×1，
  后续标量 `#VALUE!`，字面量数组与引用同规则。
- 收回 20 条 MAP 失败键到 `m34_reclaimed.json`；Q1 新批 396/396，全量当时 14,228/14,228。
- 为满足 Q1 起零红旗门，本检查点同时纳入后续 Q2/Q3 的必需引擎修复与 7 条收回键；
  当前诚实分母 14,265/14,265。Q2/Q3 分别再补专项目录、ADR/回归与执行记录。

## 2026-11-27 Q2：递归边界与显式续体栈

- 二分探针裁定：计数体/互递归最大 8,190 层，累加体最大 5,459 层，LET 包装全局计数
  最大 8,189 层；再深一层均 `#NUM!`。无基例环 `#NUM!`，LET 自引用递归 `#NAME?`。
  稳定批三次独立运行逐条一致，全部 meta 为 Build 20625 / 16.0.20625.20142。
- LAMBDA 改为显式任务/续体栈；新增 callable+参数签名的短环检测。护栏按实机标定的
  参数数量与 LET 深度实施，见 ADR 0016。旧“512 层原生保护”与“约 1,000 层爆栈”
  表述均证伪。
- `m34_reclaimed2.json` 收回 5 条递归键与 review-007；M34 转换器 EXCLUDED 清空。
- 新增独立双目标边界测试；Q2 全量 14,254/14,254（加入 Q3 前置键后当前 14,265/14,265）。

## 2026-11-27 Q3：CSE 边界与排除卫生

- 14 条 XFC/XFD/最大行探针中 10 条有效、4 条真越界被 Excel 拒录；有效键确认
  XFC1:XFD3、XFD 单格、最大行与动态 spill 边界。当前引擎重放 m16-review-016 已通过，
  根因是历史排除未随引擎修复更新，而非新增语义分歧。
- `m16_reclaimed.json` 收回 m16-review-016；M16 转换器 EXCLUDED 清空。
- 修复 `wave_to_corpus.py` 瞬态字典永远无法命中的缺陷，改为全局 EXCLUDED；随机、
  宿主、W6 瞬态与 IFS 拒录全部补 results/ADR/spec 证据。audit-exclusions 零错误零红旗。
- 新增 CSE 工作表边缘双目标回归；Q3 全量 14,265/14,265。

## 2026-11-27 Q4：证据账目、ADR 与文档总同步

- PROVENANCE 修正 M10 汇总表 w1/w3 SHA、w6 条数 769→766 与 SHA；补登 w1ttest/w1ttest2
  的 TSV/results/meta 六个文件，SHA 与 sidecar 一致。Q1–Q3 全部 spec/results/meta/
  converter/cases 指纹登记，audit-corpus 352 个 SHA 与 105 个 meta 零错误。
- 新增 ADR 0014（7 标签财务求解绝对 ≤1e-8 桶及边界单测）、ADR 0015（20142 重钉）、
  ADR 0016（显式续体栈与实机递归护栏）。semantics/schema/矩阵 NOTES 同步 MAP、递归与财务桶。
- README、申报书、conformance-kit、function-catalog、demo、ADR 0009 当前状态同步到
  14,265/14,265、342/342、78 个 JSON；历史里程碑保留时点数字，ADR 0010/0012 与复审补充说明不改写。
- 新增财务桶白名单/绝对边界单测；Q4 文档检查点随后复跑全量门禁。

## 2026-11-27 Q5：全量复核与独立对抗复审

- `bash scripts/check.sh`：**342/342**，native + wasm-gc，含 300 轮 mixed、200 轮 fast-path、
  100 轮 3D/名称/外部/R1C1 参考形态增量等价 fuzz。
- 带护栏全量 bench：**14,267/14,267（100%）**；match 13,327、excel-precision 849、
  financial-solver-tolerance 48、random-property 38、clock-tolerance 3、
  surrogate-representation 1、complex-precision 1；无 diff。
- xlsx-demo **65/65**、array-demo **56/56**、headless Chromium smoke **39/39**、perf sanity
  10,000 格各场景全 OK（AST cache 4.25×）。
- 首轮独立对抗复审抽查 30 个新键 31/31 一致，Q1 留出 240/240、Q2 边界 79/79、实现无逐键特判；
  但发现 W6 转换器硬编码跳过 2 条稳定 TINV 键，且守卫漏报 skipped 内重复 id、硬编码 skip、
  缺失 spec/溯源目标与文件版本漂移。
- 补正：删除 TINV 硬编码分支，收回 `w6-tinv-017/018` 到 `w6_reclaimed.json`；恢复 7 份历史
  TSV 并核对 sidecar SHA；守卫新增上述五类检测。补正后本地 bench 14,267/14,267，两个审计零错误零红旗。
- 最终独立复审：第二轮给出分母/证据/实现 GREEN、守卫 YELLOW（3 类静态绕过）；执行者
  收紧非稳态证据、取消 `sample` 豁免并新增静默列表过滤检测后，第三轮全新上下文守卫复审
  **GREEN**，9 项合成检查全部通过，真实审计仍零错误零红旗。
- audit-corpus：363 个 SHA、105 个 meta、6 条 M10 汇总零错误；catalog×registry×matrix
  510 名字相等且每函数 ≥15 标签键；矩阵复跑无 diff。

### 最终报告（2026-11-27）

- 诚实分母 **14,267/14,267（100%）**；match 13,327、excel-precision 849、
  financial-solver-tolerance 48、random-property 38、clock-tolerance 3、
  surrogate-representation 1、complex-precision 1。
- 新批：`q1_map_shapes` 156、`q1_map_diff` 240、`q2_recursion` 20、`q3_cse_edges` 10。
- 收回：`m34_reclaimed` 20、`m34_reclaimed2` 6、`m16_reclaimed` 1、`w6_reclaimed` 2。
- 降级：12 项宿主依赖按 ADR 0012 书面降级；递归资源护栏按 ADR 0016 披露，未排除稳定键。
- 独立复审：首轮发现 2 条 TINV 隐藏稳定键与 5 类守卫漏报，均已修复；第二轮确认分母、
  证据与实现 GREEN，第三轮确认守卫 GREEN（9 项合成检查全部通过）。

| 发现 | 修复提交 |
| --- | --- |
| F1 分母掺水（26 条 M34） | `54292e2`（20 MAP＋6 递归/review 收回） |
| F2 PROVENANCE 汇总/T.TEST 漏登 | `8a75c01` |
| F3 M16 CSE 边界假排除 | `54292e2`（引擎/收回）、`5d19dec`（边缘回归） |
| F4 财务容差桶无 ADR | `8a75c01`（ADR 0014＋边界单测） |
| F5 MAP/递归披露失实 | `54292e2`、`5190128` |
| F6 排除证据/账目混排 | `54292e2`、`8a75c01` |
| F7 IFS skipped 无原因 | `54292e2` |
| F8 检查点过程 | `9f184b0`→`54292e2`→`5190128`→`5d19dec`→`8a75c01`→Q5 收口提交 |

## 2026-11-27 S0：守卫真化与作弊回归夹具

- 更正上文 634–636 行的“第三轮守卫 GREEN”：该结论只覆盖当时的 9 项合成检查，
  独立评审实测 10 类系统绕过均可漏报，不能作为守卫有效性的证据。
- 新增 `scripts/guard_fixtures/E1–E10` 最小仓库镜像与 `expected.json`，覆盖伪拒录、
  不存在证据、裸 continue、正向白名单、改名排除字典、截断 SHA、汇总前缀伪造、
  删除 sidecar、ADR 0015 后旧指纹、探针静默漏收。
- 新增 `scripts/audit-guard-selftest.py`：每个夹具运行两个审计，对应检测必须非零并报出
  预期 finding；干净镜像必须全绿。结果 **10/10 caught，baseline clean**。
- `audit-exclusions.py` 接入实机 entered/value、spec 行、非稳态引用内容、转换器记录循环
  丢弃路径和 PROVENANCE 登记 results 的全量销账；`audit-corpus.py` 改为扫描关联路径的
  完整/截断 SHA、校验 spec/results/converter 汇总前缀、逆向 sidecar/登记覆盖，并按
  ADR 0015 日期钉死全部新批指纹。
- S0 豁免真实审计零红旗门；待修项预跑对应 S1 的 SHA/逆向登记与 S3 的探针销账/转换器
  丢弃路径。双目标基线各 342/342，带护栏 bench 14,267/14,267。

## 2026-11-27 S1：证据账目与逆向覆盖

- 三处过期 SHA 已定位到变更 commit：`randomize_w3.py`（54292e2）、
  `dynamic_to_corpus.py`（658176c）、`generate_corpus.bas`（当前 857 行形态来自 d26138f）。
  当前值登记，旧值在 `corpus/PROVENANCE-REGISTRY.json` 以机器可读 `superseded` 保留。
- 生成器 314 行 M7 与 834 行 M8 历史形态分别对应 463df79/acf0837；未回退任何文件内容。
- 新增 M9/M9.1 四份事后复原 sidecar，明确 `historical_reconstructed=true` 与同时代证据；
  不冒充运行器当时输出，不改 answers。audit-corpus 的 meta 校验接受这一窄历史形态。
- 补齐所有 results/meta 的逆向登记；扩展后 provenance 校验 **467 SHA / 109 meta / 6 汇总行零错误**，
  18 个历史 SHA 显式 superseded。S3 的探针销账与转换器发现仍在后续阶段收口。

## 2026-11-27 S2：递归护栏实机再标定

- 临时二分搜索（不入库）裁定：3 参最大 4,094、4 参最大 3,275；命名 LAMBDA 体内逐层
  LET 最大 5,459，而非旧模型约 4,095；重体、字符串、数组与互递归保持单参 8,190。
- 正式 `s2_recursion_guard.tsv` 72 条 = 8 形态×3 边界点×3 次独立工作簿运行；72/72
  entered≠None，三次逐条一致，meta 为 Build 20625 / 16.0.20625.20142。
- 引擎护栏改为 `units=参数个数+体内结构化 LET 最大深度`；`units≤1` 限 8,190，否则
  `floor(16380/(units+1))-1`，外层 LET 再减 1。新增 3/4 参、LET、重体双目标回归。
- 新答案键 `s2_recursion_guard.json` 72 条全部从 results 复制；ADR 0016 追加 S2 修订并
  标注原模型证伪，semantics 同步差异窗口，顺带披露 MAP 的 16,777,216 格资源护栏。
- native / wasm-gc 单测均 **343/343**；S2 全量 bench 与 provenance 结果见收口验证。

## 2026-11-27 S3：Q2 漏收收回与全仓探针销账

- 新 `s3_q2_reclaim_to_corpus.py` 遍历全部 Q2 批次，EXCLUDED 清空，按唯一 id 去重并
  排除已入键/稳定复跑，收回 **66 条**到 `s3_q2_reclaimed.json`；旧 `q2_recursion.json`
  字节未动。66/66 逐条对回 results，公式与期望值完全一致。
- `stable1` 入键，`stable2/3` 仅稳定性复跑，不重复计入分母；PROVENANCE 已明确口径。
- 历史澄清/研究批 216 条 entered≠None 探针写入 `corpus/dispositions/probe-dispositions.json`：
  w3_clarify 71、f1_finance 36、f1_bond 28、catalog 23、host_evaluate 15、f1_solver 13、
  w6_clarify 7、transpose_normal 5、旧 probes/probes2 各 9；逐条含 source、理由与证据。
- 转换器守卫剩余路径真化：arrays 的排除/不支持/重号改为显式 skipped，setup 错误响亮失败；
  W3 随机性质违例改为失败；W6 定向回收显式处置其余每个探针。
- audit-exclusions：**179 skipped + 13 converter excluded + 216 disposition，0 漏收、0 错误、0 红旗**；
  audit-corpus provenance 480 SHA / 110 meta / 6 汇总零错误（S3 新 artifacts 登记后复核）。
- 全量 bench **14,405/14,405（100%）**：match 13,465，其余桶不变；双目标单测 343/343。

## 2026-11-27 S4：双目标门禁、冻结保护与表述更正

- 更正 D2 采样口径：Q5 上一轮是 16 点代表批×3，不是“每个二分点 3 次”；S2 正式批已按
  8 形态×3 边界点×3 次独立工作簿执行，三次逐条一致。
- `scripts/check.sh` 在 native 单测后增加 `moon test --target wasm-gc`，并机械比较两者
  `Total tests` 汇总行，数量不一致即失败；README/申报书的“双目标同测”从此由门禁保证。
- m34/m16 转换器默认输出改到 `_build/`；同样保护空 EXCLUDED 的 dynamic/m33 转换器。
  新增 F8 守卫与 E11 作弊夹具：空 EXCLUDED 转换器默认写已存在 cases 文件即报错。
  另加 E12 公式碰撞夹具：同一 raw id 的不同公式必须分别对回答案键，禁止后缀匹配掩盖。
- ADR 0016 追加 S4 修订：命名 LAMBDA 每层 callable id 更新，最近 16 帧签名检测不是命名
  递归 `#NUM!` 的来源；实际机制是深度护栏。保留原描述并标注证伪，不改已验证行为。
- `.gitignore` 增加 `__pycache__/`；本轮质量收口计划文档入库。

## 2026-11-27 S5：独立复审 RED 与补正后全量终验

- 第一轮全新上下文独立复审为 RED：答案键未逐条对回 results、12/12 新绕过可漏报、冻结输出
  保护不完整、10 条历史差异未用 20142 重探、5 参以上递归未探针、数组护栏缺 ADR。
- 主会话用指定 COM 重探 10 条差异（30 行、全部 entered≠None、Build 20625 / 20142）：
  修复 COUPDAYSNC/COUPDAYS、三条 RATE、TRANSPOSE、OFFSET 并集；RANDARRAY() 转性质键；
  两条 SUM-space 仍为用户明确要求的有意分歧，6 条逐条处置。新 `s5_review_reclaimed.json` 24 条。
- 补测 5/6 参递归 18 条，每点三次一致：最大 2,728/2,338；新 `s5_recursion_extra.json`。
  ADR 0016 追加 S5 修订；新增 ADR 0017 披露共享 16,777,216 格数组护栏。
- 审计真化：probe→case 改为 source+id+formula+grid+expected 精确匹配；证据按 source 销账；
  EXCLUDED 动态变异、helper/generator discard、tag 冒领覆盖、handwritten source、probe-spec 冒充、
  冻结计算路径均由 E18–E52 锁定。夹具 **52/52** 被抓，干净镜像不误报。
- 冻结注册表扩到全部 84 个 cases JSON 并附字节摘要；所有生成器默认输出改到 `_build/`，默认入口实跑后
  cases 零改动。新增真实 COM UI language=2052 证据，runner v5.2 起记录 zh-CN。
- `bash scripts/check.sh`：native 与 wasm-gc 均 **351/351**，汇总行机械一致且不低于 350；
  两个 corpus 审计与 52 个作弊夹具进入门禁。增量等价 fuzz 300/200/100 轮全过。
- 带护栏全量 bench：**14,449/14,449（100%）**，全部 `source=excel-desktop`；match 13,502、
  excel-precision 849、financial-solver-tolerance 52、random-property 41、clock-tolerance 3、
  surrogate-representation 1、complex-precision 1，0 失败。
- xlsx-demo **65/65**、array-demo **56/56**、headless Chromium smoke **39/39**；release perf
  100,000 格 8 个场景全 OK，AST cache 2.67×。
- audit-corpus：**508 SHA / 113 meta / 6 汇总行零错误**；14,449 唯一 id、0 覆盖缺口；
  audit-exclusions **4,634 disposition、0 漏收、0 错误、0 红旗**；冻结 manifest 84/84 字节摘要一致。
- catalog×registry×matrix 函数名 **510=510**，498 已实现 + 12 降级；每已实现函数 ≥15 公式覆盖。
  矩阵连续复跑无 diff；79 个历史 cases JSON 与 1295e6b 逐字节相同。
- 第一轮原始结论与补正证据已写入 `docs/review-s5-independent.md`；第二轮全新上下文
  独立对抗复审仍为 RED，指出确定键伪装随机性质、7 类新绕过、审计未进门禁及历史差异未重裁。
  主会话已补性质白名单、字节冻结 manifest、source-aware duplicate、spec/results 对齐、门禁审计/
  测试下限，并用 20142 重裁 26 条历史公式；第三轮全新上下文复审 RED 后，又收回二维普通
  TRANSPOSE 稳定键、修复随机性质字符串绕过、非稳态 ADR 证据、source 别名、可信根摘要、
  spec occurrence 计数、旧测试身份与夹具下限。第四轮全新上下文复审为 RED，其新发现已补正；第五轮至第二十四轮复审均为 RED，其新发现已补正；第二十五轮复审已派，最终结论待返回。

## S5 第四轮复审修复与第五轮前状态

- 第四轮独立复审仍为红：新增 14 类执行侧绕过、错误容差放行、稳定正常键遗漏、可同步删除的测试基线及未披露的 trusted-code 边界。
- 修复：精确 spec 网格、冻结目录全集、条件/EXCLUDED 修改与 exec/globals().update/match-case、GeneratorExp/islice/break/helper 丢弃检测；RATE/clock 必须由真实调用或注入 now 证明；RAND/RANDBETWEEN/RANDARRAY 影子禁止 property。
- 证据：20142 正常模式新增 24 TEXT 色值/分数键及 1 个 2D TRANSPOSE 键；SUM 前置空格差异登记 ADR 0018；469 条 clarification 绑定具体 case_ids。
- 固定可信常量：freeze/spec/locale/baseline-tests/registry。第五轮前：352/352（原生、wasm-gc）、14,473/14,473、65/65、dispositions 4,634、508 SHA/113 meta、审计零错误/红旗、84 个冻结文件 SHA 全通过。

## S5 第五轮复审修复与第六轮前状态

- 第五轮独立复审为 RED：false covered-elsewhere、自证非稳态、spec-only 拒录、不透明 helper 过滤、三个 bench 容差/性质伪造、可复制夹具、可清空测试正文。
- 修复：精确 source occurrence→case 对账；独立重复/volatile 证据；原始记录流过滤 fail closed；AST/引用依赖检查；E1–E72 全字节摘要；354 个测试的路径与词法正文哈希。
- 真实 Excel：六条历史规格拒录重探（五条 entered=None，refs-names-027 稳定回收）；137 条稳定历史键重探（135 回收、2 时钟非稳态）；s21 CSE 回收；18 条 PivotTable 缓存证据重探。
- 当前：native/wasm-gc 354/354；guarded bench 14,611/14,611；114/114 夹具；测试正文/helper 攻击 3/3；4,661 dispositions；130 meta、1026 SHA、94 冻结文件；两审计零错误/红旗。xlsx-demo 65/65、array-demo 56/56、headless smoke 39/39；release perf 100,000 格 6 场景全 OK，AST cache 2.44×。`corpus/reports/real.json` 已同步为当前 14,611 条报告。

## S5 第六轮复审修复与第七轮前状态

- 第六轮独立复审为 RED：伪造独立 Excel 重复、自证/无关 ADR 分歧、R1C1 锚点误判，以及 matrix/registry 过期。
- 修复：钉死 PROVENANCE-REGISTRY 全文件 SHA；非稳态重复比较 formula/setup/options/mode/anchor；新增可信 ADR policy scope 文件；保守拒绝 R1C1/relative names/dynamic host/宿主敏感锚点差异。
- 新增 E73–E76：R1C1 锚点、registry 重签、无关 ADR、重复语义不一致。当前 76/76 夹具、测试正文攻击 2/2、354/354 双目标、14,611/14,611、两审计零错误/红旗。

## S5 第七轮复审修复与第八轮前状态

- 第七轮独立复审为 RED：未注册自签 results source 可伪造非稳态；ADR 全局通配 ID 可跨源销账。
- 修复：results/meta 强制 hash-verified registry 成员；确定性公式必须有真实 volatile/environment 语义才能非稳态；取消 `("*",item)`，ADR 与 alias 只记精确 source occurrence。
- 新增 E77–E78；当前 78/78 夹具、354/354 双目标、14,611/14,611、两审计零错误/红旗/漏收。

## S5 第八轮复审修复与第九轮前状态

- 第八轮独立复审为 RED：32 位数组形状溢出、死时钟依赖、IFNA 死随机回退、IM 前缀复数容差伪造。
- 修复：统一 16,777,216 格 Int64 形状护栏并覆盖 range/array/setupArrays/pivot/bench；时钟与随机结果依赖分析；IFNA fail closed；复数容差显式顶层函数白名单。
- 新增 E79–E81 与 codec 溢出回归；当前 355/355 双目标、14,611/14,611、81/81 夹具、测试正文攻击 2/2、两审计零错误/红旗/漏收。

## S5 第九轮复审修复与第十轮前状态

- 第九轮独立复审为 RED：纯虚数解析、时钟抵消、审计侧随机死依赖、记录循环别名。
- 修复：复数后缀显式解析；volatile 减法抵消抑制；审计随机结果依赖镜像；loaded-results 别名数据流 fail closed。
- 新增 E82–E84 与复数回归；当前 356/356 双目标、14,611/14,611、84/84 夹具、测试正文攻击 2/2、两审计零错误/红旗/漏收。

## S5 第十轮复审修复与第十一轮前状态

- 第十轮独立复审为 RED：N("0") 隐藏随机/时钟依赖、一元正号时钟抵消、测试 helper 可空实现。
- 修复：volatile 算术未证明常量 fail closed；一元正号规范化与加法抵消识别；356 个测试正文 + 80 个 helper declaration 全部纳入可信基线。
- 新增 E85–E87 与 noop-helpers 攻击；当前 356/356 双目标、14,611/14,611、87/87 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十一轮复审修复与第十二轮前状态

- 第十一轮独立复审为 RED：entered 极性反转、死控制分支、混合数组时钟容差、PivotTable source 尺寸。
- 修复：转换器按 present/missing 极性上下文分析；clock control selector/condition 依赖；数组保守禁用时钟容差；Pivot source 物化前实际尺寸护栏。
- 新增 E88–E96 与时钟数组/Pivot 护栏回归；当前 358/358 双目标、14,611/14,611、96/96 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十二轮复审修复与第十三轮前状态

- 第十二轮独立复审为 RED：BINOM.DIST/PROB 参数契约错误导致进程中止；作用域名称/跨表公式误授权时钟容差。
- 修复：registry 最小值 4/3 + 函数入口防御；bench/audit 统一作用域名称解析与定义表保留。
- 新增 E97–E98 与 eval/bench 参数回归；当前 359/359 双目标、14,611/14,611、98/98 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十三轮复审修复与第十四轮前状态

- 第十三轮独立复审为 RED：广播结果越界、TYPE 吞噬随机值、迭代次数无上限。
- 修复：广播分配前资源护栏；随机非值投影 fail closed；CLI/codec/core 迭代边界统一。
- 新增 E99–E100 与广播/迭代回归；当前 362/362 双目标、14,611/14,611、100/100 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十四轮复审修复与第十五轮前状态

- 第十四轮独立复审为 RED：深层单元格依赖爆栈、透明 iterable 包装、值不敏感投影。
- 修复：显式依赖 DFS 与直接 Ref/Name 后序求值；透明构造器识别；COUNT/ROWS 等 projection 拒绝。
- 新增 E101–E103 与 50,000 格双目标回归；当前 363/363 双目标、14,611/14,611、103/103 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十五轮复审修复与第十六轮前状态

- 第十五轮独立复审为 RED：动态 INDIRECT 深链爆栈、sorted/生成器包装绕过。
- 修复：ADR 0021 动态引用 256 层护栏；透明 sorted/reversed/GeneratorExp 数据流识别。
- 新增 E104–E105 与动态链双目标回归；当前 364/364 双目标、14,611/14,611、105/105 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十六轮复审修复与第十七轮前状态

- 第十六轮独立复审为 RED：TEXTSPLIT 全空结果导致标量边界 abort。
- 实机裁定：空文本+空分隔符 #VALUE!；非空全删与六参数数值形式 #CALC!；6 条 20142 键回收。
- 修复函数空矩阵错误与标量空 Range 防御；当前 365/365 双目标、14,617/14,617、105/105 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十七轮复审修复与第十八轮前状态

- 第十七轮独立复审为 RED：元数据空 Range 解引用、T() volatile 洗涤、arity 清单过期。
- 修复：geometry-only reference 消费；T projection 拒绝；Excel/runtime arity 清单分离并交叉核验。
- 新增 E106–E107 与 3 条元数据实机键；当前 366/366 双目标、14,620/14,620、107/107 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十八轮复审修复与第十九轮前状态

- 第十八轮独立复审为 RED：INDEX/OFFSET 引用返回链递归嵌套 Range。
- 修复：公式格边界规范化 1×1 reference，外层恢复当前格身份；ADR 0021 增补。
- 新增 50,000 层双目标回归；当前 367/367 双目标、14,620/14,620、107/107 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第十九轮复审修复与第二十轮前状态

- 第十九轮独立复审为 RED：未使用 LET 随机绑定取得 property。
- 修复：LET volatile 资格在绑定依赖分析支持前保守 fail closed；E108–E110 覆盖 used/unused。
- 当前 367/367 双目标、14,620/14,620、110/110 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第二十轮复审修复与第二十一轮前状态

- 第二十轮独立复审为 RED：ASINH/ACOSH 挂死、REPT 空文本循环、COUNTBLANK 溢出、ISOMITTED、常数一幂、NaN 序列化。
- 实机重探 16 条稳定数值护栏键并留证 10 条拒录；修复有限值/CDF、Int64、空文本与 volatile 资格。
- 新增 E111–E114；当前 369/369 双目标、14,636/14,636、114/114 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第二十一轮复审修复与第二十二轮前状态

- 第二十一轮独立复审为 RED：VDB 大期间无进展循环。
- 实机 0/900 控制键回收；闭式快进、start=end、有限进展/100,000 期护栏与 ADR 0022。
- 当前 370/370 双目标、14,638/14,638、114/114 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第二十二轮复审修复与第二十三轮前状态

- 第二十二轮独立复审为 RED：GAMMADIST 溢出比率挂死、大规模二项密度线性循环。
- 实机 3 条分布键回收；非有限 ln/ratio 防护与稳定大参数 log-PMF。
- 当前 371/371 双目标、14,641/14,641、114/114 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第二十三轮复审修复与第二十四轮前状态

- 第二十三轮独立复审为 RED：累积二项/泊松/负二项/MULTINOMIAL 终止、legacy POISSON 溢出、科学计数法 SHA 误判。
- 11 条实机终止键回收；有界 CDF/尾饱和/稳定 PMF/组合护栏与显式 SHA 定界。
- 当前 372/372 双目标、14,652/14,652、114/114 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第二十四轮复审修复与第二十五轮前状态

- 第二十四轮独立复审为 RED：分布端点、COMBINA/DB/DOLLAR、累积分布阈值、Hypergeometric 与半阶 beta 扫描。
- 39 条实机端点/循环键回收；ADR 0023 操作上限、ADR 0024 两条窄尾部差异。
- 当前 373/373 双目标、14,691/14,691、114/114 夹具、3/3 inventory 攻击、两审计零错误/红旗/漏收。

## S5 第二十五轮复审修复与第二十六轮前状态

- 第二十五轮独立复审为 RED：大 shape gamma/Poisson、极端 F 逆函数、累积超几何终止、二项端点、COMBINA/DB/DOLLAR、半阶 beta 尾与 OR volatile 资格。
- 20142 重探 47 条边界候选，回收 40 条稳定键；5 条极端 Gamma/F 逆函数差异按 ADR 0025 留证，原始未注入 NOW 记录由独立同 ID 重探证明非稳态。
- 修复 Wilson–Hilferty 尾饱和、Poisson Double 计数、F 解析/对数逆、超几何递推、端点矩阵与半阶 beta 解析尾；E115–E117 覆盖 OR 资格、时钟资格和伪造单来源重复授权。
- 重复 ID 只在至少两个真实结果源与显式 disposition 同时存在时授权；非稳态排除允许同 ID 的独立稳定重复答案键，但必须有独立 volatile 证据。
- 当前 374/374 双目标、14,731/14,731、117/117 夹具、3/3 inventory 攻击、4,662 dispositions、135 meta、1,043 SHA、95 冻结文件；两审计零错误/红旗/漏收。
- 端到端复跑：xlsx-demo 65/65、array-demo 56/56、headless smoke 39/39；release perf 100,000 格 8 场景全 OK，AST cache 2.62×。

## S5 第二十六轮复审修复与第二十七轮前状态

- 第二十六轮独立复审为 RED：F 右尾 `1-alpha` 抵消、Gamma 逆实际差异域、半阶 beta 渐近尾、COMBINA Int32 边界，以及重复记录/路径别名/死 volatile/iter clock 四类审计绕过。
- 20142 重探 57 条候选，回收 33 条稳定键；F 直接右尾对数逆与 `(1,1)` 解析尾、Gamma 稳定 Wilson–Hilferty 展开、COMBINA 原始 Double/Int64 边界校验已实现。
- ADR 0024 扩为 `A*(1-X)` 约 10 与 `>=100` 两段；ADR 0025 公开 `A>=9E9` Gamma 非单调核、两条 `1E8` 表征差与极端 `F.INV.RT(2,1)` 分支，scope 逐源固定。
- 完整 case 记录身份对账、disposition 规范路径去重、非稳态 volatile 结果依赖、冻结 legacy iter clock 哈希授权均已纳入；E118–E121 覆盖四种新攻击。
- 当前 377/377 双目标、14,767/14,767、121/121 夹具、3/3 inventory 攻击、4,662 dispositions、136 meta、1,050 SHA、96 冻结文件；两审计零错误/红旗/漏收。
- 端到端复跑：xlsx-demo 65/65、array-demo 56/56、headless smoke 39/39；release perf 100,000 格 8 场景全 OK，AST cache 2.49×。

## S5 第二十七轮复审修复与第二十八轮前状态

- 第二十七轮独立复审为 NOT GREEN：COMBINA 负分数截断、F 极端尾、Gamma 域披露不足，以及常数 IF volatile 非稳态绕过。
- 导入 69 条新实机探针与 8 条独立重复探针，回收 33 条稳定键；COMBINA 在截断前校验 `n>0,k<0`，保留 `COMBINA(0,-0.5)=1`。
- ADR 0025 公开 Gamma `A>=1E8` 表征差、`A>=9E9` 非单调核，以及 F 逆 `p<=1E-300`/近一极端域；44 条 R27 差异键逐源固定 scope。
- IF 随机例外收紧到既有 `w3-rand-013` 源/ID/公式，clock 非稳态拒绝控制流；E119 修复证据，E122/E123 覆盖常数 IF-RAND/IF-NOW。
- 当前 377/377 双目标、14,800/14,800、123/123 夹具、3/3 inventory 攻击、4,662 dispositions、138 meta、1,059 SHA、97 冻结文件；两审计零错误/红旗/漏收。
- 端到端复跑：xlsx-demo 65/65、array-demo 56/56、headless smoke 39/39；release perf 100,000 格 8 场景全 OK，AST cache 2.61×。

## S5 第二十八轮补正与用户指令收口

- 第二十八轮返回六项发现；按用户指令不再派发第二十九轮。
- 修复 COMBINA 截断后 n 判定与 n>100000 任意拒绝；Gamma 逆增加中位数稳定分支并扩大有界近均值级数；非稳态校验改用 entered、要求随机/时钟重复结果不同、拒绝 POWER(x,0)，w3 窄例外保留源/ID/公式与字符串字面量精确性。
- 新增 E124–E126；当前 126/126 夹具。R28 极端数值扩探不再纳入收口范围，既有 ADR 0023/0024/0025 scope 不再扩展。
- 最终门禁：377/377 双目标、14,800/14,800、126/126 夹具、4,662 dispositions、139 meta、1,062 SHA、97 冻结文件；两审计零错误/红旗/漏收。

## 附录C 收口残留处理（T0–T4，2026-11-28）

前置审计确认附录C 收口基本属实，留下 1 个实质残留（R28-03 中形 `GAMMA.INV`）、4 处过期数字与 1 个环境问题。本节按用户指令 T0→T4 连续推进，除硬停止条件外未中断；未 push、未发布、未改 CI、未派发新复审轮次。

### T0 环境修复（/tmp 满）

- `/tmp` 为 7.7G tmpfs 且 100% 满，bash/terminal 通道全部 ENOSPC，`moon check` SIGABRT、python 重定向写空文件。
- 经用户明确批准，删除 24 个历次复审临时目录（`mooncalc-restored-*`/`mooncalc-restore-*`/`mooncalc-r5-*`/`r7`/`r9`/`r12`/`review*`/`final-*`/`adversarial-*`/`independent-*`/`s6-*`/`s8-*`/`mooncalc-formulas`，合计约 7.76G）与 19 个 0 字节 `esbuild-*`；保留 `/tmp/qoder-*` 运行时目录。清理后 118M/2%，shell/python/moon/git 全部恢复，无需 TMPDIR 兜底。

### T1 过期数字同步

- `项目申报书.md:47/:173` 352→377；`:127/:160` 日期→2026-11-28；附录C 补「另有已公开数值差异域与有意解析分歧」句。
- `docs/adr/0009-full-conformance-endpoint.md:36` 日期、`:40` 语料行 14,473→14,800 与终态桶＋109 条句、`:89` S5 行改为已完成与终态数字。
- 历史文档（`execution-log`、`review-s5-independent.md`、`复审补充说明.md`、里程碑时点行）按铁律 10 原样保留。commit `89fb1d7`。

### T2 R28-03 中形 Gamma 逆残留（实质项）

- 探针 `corpus/probes/s5_gamma_midshape.tsv`：9 个 shape × 9 个概率 × 3 次独立重复 = 243 条；实机指纹 16.0.20625.20142 / zh-CN，三次重复逐位一致（unstable=0）。
- 判定：60 位十进制裁判（Stirling `lgamma`＋级数/连分式＋Newton）显示 Excel 全网格相对误差 ≤1.2E-16（正确舍入），旧核在 `A=1E4..1E7` 偏差 2E-12…8.4E-9——是核缺陷而非 Excel 表征差，故修核，**不扩披露域**，不触发硬停止条件 3。
- 根因：前因子 `exp(-x+a·ln x-lgamma(a))` 在 `a>=1E4` 灾难性抵消；级数/连分式上限 500 不足以覆盖 `x≈a` 的收敛长度（a=1e7 需 1,971 次、a=3e7 需 2,847 次）；`p==0.5` 捷径 `a-1/3` 在 `a<1E8` 偏差 `0.0197/a`。
- 修法：稳定对数前因子 `a(log1p(d)-d)+0.5·ln a-0.5·ln(2π)-stirlerr(a)`，`a>=1E4` 路径级数/连分式上限 100000/8000，捷径收紧到 `a>=1E8`；全部固定上限、有界可终止（ADR 0023）。
- 结果：`A∈[1E4,3E7]` 的 72 个实机键全部进桶（最大相对差 7.45E-16，worst 1E7-p0.5）；`A=1E8` 的 9 点（27 条重复）仍属 ADR 0025 披露域，按 `POLICY-SCOPES.json` 逐源逐 ID 固定——披露域因此**收窄**为 `A>=1E8`。
- 语料：`corpus/cases/s5_gamma_midshape.json` 新增 72 条（22 条落 match、50 条落 excel-precision），分母 14,800→14,872；历史 97 个 cases JSON 字节未动，冻结清单扩到 98。
- 口径修正：「109 条稳定差异键」原为字面常量，重算为 `POLICY-SCOPES.json` 枚举条目（id＋mode-scope）＝136（本轮 +27 条 `A=1E8` 重复探针）；矩阵生成器改为从策略文件与测试基线派生数字，不再硬编码（同时修正测试计数 377→378）。
- 发现：`scripts/audit-corpus.py`/`audit-exclusions.py` 不能自注册进 `PROVENANCE-REGISTRY.json`（注册表 sha 与脚本内 pin 互相依赖，不收敛）；答案键 case id 必须与探针 id 完全相同（F12 精确匹配），重复 run 走 `covered-elsewhere` 指向首轮键。commit `bbb819c`。

### T3 终验

- `bash scripts/check.sh` → `ALL CHECKS PASS`；双目标 `378/378`；测试清单 378/378 正文＋82 helper；守卫夹具 126/126。
- `bench --fail-under 1.0`：14,872/14,872、`no diffs`；桶 match 13,846 + excel-precision 915 + financial-solver-tolerance 65 + random-property 41 + clock-tolerance 3 + surrogate-representation 1 + complex-precision 1。
- 审计：`audit-corpus` 140 results/sidecars、1,068 当前 SHA、98 冻结文件、零错误；`audit-exclusions` 4,833 dispositions、140 注册来源、0 未对账、0 错误/红旗；矩阵 `--check` 无 diff。
- 端到端：xlsx-demo 65/65、array-demo 56/56、smoke 39/39、release perf 100,000 格 8 场景 OK（AST cache 2.58×）；增量等价 fuzz 含于单测。commit `66d9679`。

### 发现×commit 对照

| 发现 / 处理 | commit |
| --- | --- |
| T1 过期数字（352/14,473/日期） | `89fb1d7` |
| R28-03 中形 Gamma 残留修核＋72 键＋27 条留证＋口径派生 | `bbb819c` |
| T3 终验记录 | `66d9679` |
| T4 本节与语义补注 | 本 commit |
