# M10–M14 执行日志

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
