# 权威语料回传记录（provenance）

本目录 `corpus/cases/*.json` 由真实桌面 Excel 计算生成，来源可复现。

## 当前汇总（2026-11-28）

- 诚实分母 **14,872/14,872（100%）**，98 个 JSON 文件；所有历史 cases JSON 字节保持冻结。
- S5 累计新增 395 条复审补正键：68 条语义/递归/历史重探、2 条排除重裁、135 条第五轮
  精确对账回收、1 条 CSE spill 回收、43 条第二十五轮统计边界键、33 条第二十六轮数值/审计边界键与 33 条第二十七轮边界键；另有 18 条 PivotTable 20142 重探补全原始缓存证据。
- 当前桶：match 13,846、excel-precision 915、financial-solver-tolerance 65、
  random-property 41、clock-tolerance 3、surrogate-representation 1、complex-precision 1。
- 目标环境：历史 2610；M10–M34 为 2611 / 16.0.20625.20108；Q1 起为 2611 /
  16.0.20625.20142（ADR 0015）。新批 spec/results/meta/converter/cases SHA 见文末 Q1–S5 节。

## 生成环境

| 项 | 值 |
| --- | --- |
| 生成日期 | 2026-11-15 17:08–17:09 (Asia/Shanghai)；同一配置连续运行两次，采用第二次（17:09:31–17:09:36）输出 |
| Excel 版本（文件 → 帐户 → 关于 Excel） | Microsoft® Excel® 2024 MSO（Microsoft Office 家庭版 2024 / Home2024Retail；zh-CN） |
| 完整版本号 | 版本 2610；Build 16.0.20527.20196（64 位；Click-to-Run 即点即用；当前频道 / Production::CC） |
| COM 报告 | `Application.Version` 16.0 / `Build` 20527 / `OperatingSystem` Windows (64-bit) NT 10.00 |
| 生成器 | `corpus/excel/generate_corpus.bas`（`GenerateCorpus`，含按用例迭代设置支持；11,315 bytes / 314 行模块；SHA-256 `dc4eae007f0d6032f904a26afb6b73124fd2df8219939b66314850bd9272e74b`） |
| 生成工作簿 | `corpus/excel/generator.xlsm`（新建工作簿 → 另存为启用宏工作簿 → 导入上述 .bas；34,393 bytes；SHA-256 `1668180a6460d4872fed6b7f8a4a6563e5b38fc587818dcfce6f3328026fe856`） |
| 生成方式 | 桌面 Excel COM 自动化：新建工作簿 → `SaveAs(.xlsm)` → 导入 .bas → `Application.Run "GenerateCorpus"`（等价于手动 Alt+F11 导入 + Alt+F8 运行；导入 VBA 模块临时开启 Excel「信任对 VBA 工程对象模型的访问」，生成后已还原为未设置） |
| 规格输入 | `corpus/spec/*.tsv`（8 文件 / 1,171 条：date 113、generic 237、iter 18、logic 103、lookup 135、math 168、stat 131、text 266） |
| 结果 | 导出 1,169/1,171 条；2 条被 Excel 拒绝录入（见下节，`logic.skipped.txt`） |
| 计算模式 | 宏内临时改为手动计算、逐条强制重算；带 `iter` 规格的用例在填写/读取期间临时启用 `Application.Iteration` 并设置 `MaxIterations`/`MaxChange`，读取后立即还原（默认关闭），下一用例不受上一用例设置影响 |
| 弹窗 | 仅宏结束时出现一次「Corpus generation complete: 8 spec file(s).」；无循环引用弹窗（迭代先于填充启用 + `DisplayAlerts=false`） |
| 确定性 | 两次运行（17:08 与 17:09）除 `NOW()` 捕获值外逐条一致；`iter.json` 两次 SHA-256 相同（`49c146b3…`） |
| 生成证据 | Windows 工作目录 `C:\mooncalc_work3\`（`run.log`、`watcher.log`、`spec/`、`cases/`、`excel/generator.xlsm`） |

## 文件清单（SHA-256 / 条数）

| 文件 | 条数 | SHA-256 |
| --- | --- | --- |
| `date.json` | 113 | `f408050cc8dd02a2a4adf50e2375d743f935825e48e8aa6331d823816820b9b4` |
| `generic.json` | 237 | `e7ee6fb5244a6d85f0eb4a8eba43698b5bede45d46e18a1d4e105badd04df88b` |
| `iter.json` | 18 | `49c146b317177457c039059ad3115381468eb9e2776d72106aa520fac1e4d4f9` |
| `logic.json` | 101 | `c47adef20a1e1ed3af850a5c0d16451060221bf43b38a0d2a2b715f9bf08c99e` |
| `lookup.json` | 135 | `cc01ec452a429e9b3063a8f2e8b097242e243a64a454f688e3cc47379c14f47b` |
| `math.json` | 168 | `0418ab5950e31d63f96760c7e0601a7bac0c96768c01de48b947ce1f66813196` |
| `stat.json` | 131 | `33b268f6924a43ffc9de3656c8c2150e57fe1f595b6165a6219363b0e7ad5465` |
| `text.json` | 266 | `53cb234ed7670ccf57de134517e91cf7e7f6aea6083abc0d04fab1d0797532ce` |
| **合计** | **1,169** | — |
| `logic.skipped.txt` | 2 | `e532f1360da46197c6675a0171a7ee8d79d35fd08947d52fa11e7714757986ff` |

## 基准结果

- `corpus/reports/real.json` 仍是上一版 1,001 条基准（1,001/1,001），**本版未覆盖**。（2026-11-15 更新：裁定修正后已重跑并覆盖为 1,169/1,169，见提交 390eb26、dc14323。）
- 本版首次 bench 预览（`scripts/run-bench.sh corpus/cases`，只读、未写报告）：**1,153/1,169（98.6%）**；桶计数 match 1,135、clock-tolerance 3、excel-precision 15、type-mismatch 2、value-mismatch 13、numeric-tolerance 1。
- 16 条失败均来自本轮新增答案键对临时语义的裁定点（见下节），尚无引擎修正；裁定并修正后重跑 bench、更新 `real.json` 与 `docs/`。

### M7 待裁定失败（首次 bench，16 条）

| 组 | 用例 | Excel 答案键 | 引擎当前 | 说明 |
| --- | --- | --- | --- | --- |
| 迭代 | 12 条（`iter-*`） | 见 `iter.json` | 差 1 轮 / 迭代序 / 判停细节 | 围栏：Excel 在 N 轮后仍多一次求值（100→101、32767→32768）；收敛判停与迭代序（`self-converge-0002`/`two-converge-0018` 1.9990234375 vs 2，`mutual-0003` 403 vs 399，`maxchange-0004` 0.001 vs 0.05，`single-0005` 2 vs 1）；文本环 "0xx" vs "0xxxxx"；`max_change=1000` 语义（2 vs 100）；迭代关闭对照 1 vs 0；`tight-tol-0012` 尾差 3.2e-11 落 numeric-tolerance |
| FLOOR | `math-floor-0006` `=FLOOR(5,0)`、`math-floor-0007` `=FLOOR(-5,0)` | `#DIV/0!` | `0` | Excel 对 FLOOR 的 sig=0 返回 `#DIV/0!`；CEILING(x,0) 的 Excel 答案为 0，与临时语义一致（`zero-significance` 其余 2 条通过） |
| 文本 | `text-proper-0011` `=PROPER("ßeta")` | `"ßeta"` | `"ßEta"` | Excel 视 ß 为有大小写字母（词内不切分）；引擎词边界规则使后一字母大写 |
| 文本 | `text-replace-0006` `=REPLACE("😀abc",2,1,"X")` | `"�Xabc"`（U+FFFD） | 含孤立代理项 | 语料把 Excel 半代理对结果记为 U+FFFD（`EF BF BD`；VBA→ADODB UTF-8 序列化观察值，单元格内部可能是孤立代理项）；引擎按 UTF-16 码元切割后产生孤立高代理项 D83D，无法以 JSON 文本表达 |

### 工具问题（裁定前需处理）

- 孤立代理项无法 UTF-8 编码：`mooncalc bench --report` 写报告时 panic（`invalid surrogate pair`，`cmd/main/main.mbt:152` → `@fs.write_string_to_file`）；默认 stdout 在首个孤立代理项处截断（`text-replace-0006` 的 FAIL 明细及其后的 `text-proper-0011` 未出现在输出中）。裁定该用例前需先决定文本表示（U+FFFD 归一，或显式不可表示并跳过），并修 `Json` 序列化 / 报告输出路径。

## 与上一版（1,001 条）的差异

- 上一版 1,001 条用例 id 全部保留；其中 990 条 `expected` 完全一致（0 处行为差异；含 16 条 `TODAY` 用例仅 `now` 更新、同日 `expected` 不变）。
- 11 条 `NOW()` 派生用例因生成时刻从 11:14 变为 17:09 更新了 `now`/`expected`：`date-now-0001/0002/0005/0006/0007/0008/0011/0012/0014/0015/0016`；bench 按 `--clock-tol` 判定。
- 新增导出 168 条：150 条 M7 新函数答案键（logic 15、lookup 15、math 30、stat 45、text 45）+ 18 条迭代计算（新文件 `iter.json`）。
- 2 条奇数参数 IFS 仍被拒绝，`logic.skipped.txt` 不变。
- 逐文件条数变化：logic 86→101（+15）、lookup 120→135（+15）、math 138→168（+30）、stat 86→131（+45）、text 221→266（+45）、iter 0→18（新）、date 113 与 generic 237 不变。

## 迭代计算答案键（`iter.json`，18 条）

- 17 条带 `iter` 字段，1 条（`iter-off-control-0016`）不带 → 覆盖「迭代关闭」对照（其前面的用例已启用迭代，用于验证设置已还原）。
- 设置组合：`100:0.001` ×11、`1:0.001`、`5:0.001`、`6:0.001`、`100:1e-10`、`32767:0.001`、`100:1000` 各 1。
- Excel 2024 实测要点：`max_iterations=100` 的发散环（`A1=A1+1`）答案为 101，上限用例（32767）为 32768（Excel 在 N 轮后仍多一次求值/读取）；文本环得到 `"0xx"`，布尔环 FALSE，错误环 `#DIV/0!`；迭代关闭对照（`=A1`，A1=A1+1）为 1；收敛环（100 轮）为 1.9990234375。期望值类型：number 15、text 1、bool 1、error 1。
- 这些值是对 `docs/semantics.md`「迭代计算（opt-in）」中围栏 / 迭代序 / 收敛细节的直接裁定依据；引擎对齐属后续任务。

## 跳过用例（Excel 拒绝录入，spec 标记 `subset-out`）

| 用例 | 公式 | 原因 |
| --- | --- | --- |
| `logic-ifs-0005` | `=IFS(TRUE,1,FALSE)` | IFS 参数个数为奇数（缺少成对的值参数），Excel 拒绝录入（VBA 设置 `Formula` 返回 1004 错误） |
| `logic-ifs-0015` | `=IFS(A1>0,IFS(A1>5,"big","mid"),TRUE,"neg")` | 内层 IFS 参数个数为奇数，同上 |

Excel 无法为「奇数参数 IFS」产生任何答案值，因此该行为不可复现；引擎按 `docs/semantics.md` 返回 `#VALUE!`；这是 Excel 拒录的非法输入，不是标准语义，spec 已加 `subset-out` 标签，不进入基准分母。

## 已知注意

- **`text-textjoin-0021`（`=LEN(TEXTJOIN("",TRUE,A1:B1))`，A1/B1 各 20,000 字符）**：真实 Excel 返回 `#CALC!`（VBA 错误码 2050）；生成器 `ErrName` 已显式映射 `2050 → #CALC!`，引擎 `XlError` 亦新增 `Calc` 变体，基准按错误值精确比对通过。
- 文件为 UTF-8 带 BOM（VBA `ADODB.Stream` 行为）；`logic.skipped.txt` 同样带 BOM（首行 id 前有 U+FEFF，读时按 UTF-8-sig 处理）。CLI 读取时会剥除 BOM（`@codec.strip_utf8_bom`）。
- 数值由 VBA `CStr` 输出，有效数字上限 15 位；bench 对这类表征差单独计入 `excel-precision` 桶（相对差 ≤1e-14，通过并披露），不掩盖真实行为差异。
- `now` 字段：宏在写入答案公式的**同一次重算**里，把 `=NOW()` 写进辅助格 `ZY1`，`Application.Calculate` 后读回该格序列值（15 位十进制）。因此 `now` 与答案格的 `NOW()`/`TODAY()` 是同一计算时刻的同一 double 值，而不是 VBA `Now`（整秒截断）。
- 含 `TODAY`/`NOW` 的用例若与答案格仍有 <1e-6 天的差（例如派生比较产生的尾差），bench 按 `clock_tol`（绝对天数）判定并单列 `clock-tolerance` 桶。
- 日期系统固定为 1900（含 Lotus 幻影日 serial 60）；1904 日期系统不在子集内。
- 迭代设置：`Application.Iteration` 仅在存在打开工作簿时可设置（无工作簿时 COM 抛 `0x800A03EC`），生成器在填写前启用、读取后还原；Excel 上限 `MaxIterations=32767` 实测可用（约 0.3 s/用例）。
- 文本代理项：Excel 的 UTF-16 半代理对结果经 VBA→ADODB UTF-8 序列化后记录为 U+FFFD，见上文「M7 待裁定失败」；对含孤立代理项的引擎结果，JSON 报告与 stdout 当前均不可用。
- 生成证据留存于 Windows 工作目录 `C:\mooncalc_work3\`（`run.log`、`watcher.log`、`spec/`、`cases/`、`excel/generator.xlsm`）。

## M7 裁定记录（2026-11-15）

- 本批 1,169 条（含 M7 新增 150 函数 + 18 迭代）接入 bench：1,168/1,169（99.9%）。
- 迭代语义裁定：初始 1 轮 + 至多 N 轮、每轮后查收敛、非数值变化不阻止收敛
  （引擎据此修正围栏与 delta 解包，12 条迭代差异全部修复）。
- FLOOR(x,0)=#DIV/0!（与 CEILING(x,0)=0 不对称）、PROPER 视 ß 为字母，均已按答案键修正。
- REPLACE 半代理对（text-replace-0006）：VBA 将孤代理对序列化为 U+FFFD，单列
  surrogate-representation 桶披露通过；引擎保留原始 UTF-16 码元。
- iter-off-control-0016：迭代刚关闭时 VBA 单步 Application.Calculate 对自增环返回
  瞬态 1（非稳态语义）。spec 改为非环控制（=A1*2, A1=5）后于 17:33 重新生成，通过。
- 最终：**1,169/1,169（100%）**，1,149 match + 3 clock-tolerance + 16 excel-precision
  + 1 surrogate-representation，无未归因失败。

> 以下是 M8 时点的历史记录；其中“声明子集”“移出验收分母”是当时口径，已被 ADR 0009 的完整符合性终点取代。当前分母与 1,603/1,603 结果见文末 M9/M9.1/SEQUENCE 节。

## M8 refs 批（2026-11-17）

| 项 | 值 |
| --- | --- |
| 生成日期 | 2026-11-17 22:15 (Asia/Shanghai；spec 于 22:14 更新后重生成) |
| Excel 版本 | 版本 2610；Build 16.0.20527.20196（64 位；Home2024Retail；zh-CN） |
| COM 报告 | `Application.Version` 16.0 / `Build` 20527 / `OperatingSystem` Windows (64-bit) NT 10.00 |
| 生成器 | `corpus/excel/generate_corpus.bas`（834 行；SHA-256 `f45fc1eb4a961f6de556e28655871a7cdf99565206d680065b4acc8805eb8340`；模块 `MoonCalcCorpus` 833 行） |
| 生成工作簿 | `corpus/excel/generator.xlsm`（61,505 bytes；SHA-256 `E2B1DCDED523380317FB57774A06DA4BC6E48DAEDA30435487A51AC47187D4D2`；旧 314 行模块已删除并导入上述 .bas） |
| 规格输入 | `corpus/spec/refs.tsv`（106 条，7 列：id/formula/grid/now/tags/iter/names） |
| 生成方式 | 桌面 Excel COM：打开工作簿 → 删除旧 `MoonCalcCorpus` → 导入 .bas → `Application.Run "GenerateCorpusOne"`；临时开启 VBA 工程访问，结束后还原注册表 |
| 计算模式 | 手动计算、逐条强制重算；迭代关闭（无 `iter` 规格）；`DisplayAlerts=false`，未出现循环引用弹窗 |
| 结果 | 导出 103/106 条；3 条被跳过（`refs.skipped.txt`） |
| 弹窗 | 仅结束提示「Corpus generation complete: 1 spec file(s).」 |
| 生成证据 | Windows 工作目录 `C:\mooncalc_work4\`（`run_refs.log`、`watcher_refs.log`、`vbe_check.log`、`spec/`、`cases/`、`excel/`） |

### 本批输出（SHA-256）

| 文件 | 条数 | SHA-256 |
| --- | --- | --- |
| `refs.json` | 103 | `70E5FBD7178BA6A39AEDB6A3856200E2B74240E302E6988A4D01EA1088CAB196` |
| `refs.skipped.txt` | 3 | `44082735afd56d294aedd39fe03e41f9213575229aab436373e8a742731190f4` |

### 跳过用例（Excel 拒绝录入）

| 用例 | 原因 |
| --- | --- |
| `refs-names-025` | 定义名称 `A1` 是单元格引用形，非法 |
| `refs-names-026` | 定义名称含空格，非法 |
| `refs-names-027` | 定义名称 `Rate` 与已有 `rate` 大小写重复 |

### 生成器修复（导入前修正的两处 .bas 缺陷）

1. `EvalCase` 内局部变量 `namesJson` 与 `Private Function NamesJson` 同名（VBA 不区分大小写），在 `NamesJson = NamesJson(namesSpec)` 处被编译为字符串下标 → 编译错误「缺少数组」。已把局部变量改名为 `namesField`（第 155/160/223/235 行）。
2. `NamesJson` 起始片段原为 `out = """,""names"":{`，生成 JSON 时多出一个前导 `"`，使含 `names` 的记录在 `}","names"` 处非法。已改为 `out = ",""names"":{`（第 744 行）。

两处修复同时进入 `corpus/excel/generate_corpus.bas` 与工作簿内 `MoonCalcCorpus` 模块；编译检查通过后重新生成。

### 边界观察（供 M8 裁定）

- `refs-probe-004`（`=A1`，A1 为 `=A1+1`，迭代关闭）Excel 返回 `1`。与 M7 记录的「迭代刚关闭时单步重算对自增环返回瞬态 1」一致；原 `iter-off-control` 因该瞬态已改为非环控制，本用例再次覆盖该行为，需在 M8 裁定中明确。
- `refs-probe-008`（`=H5`）Excel 返回 `200`：主表链自 `A1=Data!H20+1=161` 起、至 `H5=200`；`Data!H5` 为 `40`。该用例验证裸 `H5` 绑定主表而非 Data 表，spec 于 22:14 由 `=Data!H5` 改为 `=H5` 并重生成。
- `refs-names-011/012`（成环/自环定义名称）Excel 返回 `#NAME?`，不是 `#REF!`。
- 7 条 `missheet` 用例均返回 `#REF!`。
- `refs-names-021` 为 `COUNT` 类聚合，返回 `3`（非 `SUM` 的 6）。

### 与 W3 的关系

`corpus/reports/mbtexcel.json`（2026-11-17 22:05，mbtexcel 0.3.2）覆盖的是旧 8 个文件 / 1,169 条；本批 `refs.json` 未进入该报告。若 bench 以 `corpus/cases` 目录整体为输入重跑，需注意新增 `refs.json` 会被纳入。

## M8 裁定（2026-11-17，Lead）

generator 已按上表产出 103 条；随后按“声明子集语义”裁定，5 条移出验收分母，最终 **98 条**进入 L1/L2 验收。

| 项 | 值 |
| --- | --- |
| 裁定后 `refs.json` | 98 条，26,946 B；SHA-256 `1415B4DA47BA0E7F197717F9636B2760EF85B6F92A437F6678E6467D82903EB7` |
| 移出文件 | `corpus/excluded/refs-out-of-subset.json`，5 条，2,130 B；SHA-256 `11B6B0C57CE0C5E16F789696233CCAC483FE577A586EF48364EB7B0EA67B5608` |

移出理由（答案键保留，不伪造、不计分）：

| 用例 | 理由 |
| --- | --- |
| `refs-missheet-006/007` | 公式用 `INDIRECT`，该函数不在 60 函数声明子集内；“缺表 → `#REF!`”已由 5 条直接引用答案键（`refs-missheet-001..005`）验证，无需转述路径 |
| `refs-probe-003` | `SUMSQ` 不在声明子集内（文本忽略语义由 `SUM` 探针覆盖） |
| `refs-probe-006` | `COUNTBLANK` 不在声明子集内 |
| `refs-probe-004` | 迭代关闭下自增环的单趟值（Excel 得 1）属非稳态语义，当前契约按“环 = 0 + `circular`”明示披露，不把该瞬态纳入权威答案键 |

裁定结果与代码动作：

- 名称环：`=LoopA` / `=SelfLoop` → Excel 得 `#NAME?`，不是 0、不是 `#REF!`。`src/engine/eval.mbt` 的 `eval_name` 环分支据此改为返回 `Err(XlError::Name)`（不再返回 0，也不再打 `circular` 标），`src/engine/m8_test.mbt`、`docs/adr/0008-m8-reference-semantics.md`、`docs/semantics.md` 同步。
- 缺表：`=NoSheet!A1`、`=SUM(NoSheet!A1:A3)`、混合引用均得 `#REF!`，与实现一致（`refs-missheet-001..005` 通过）。
- `refs-probe-008`（200 格跨表链，答案 `=H5` → 200）通过，验证裸引用绑定主表。
- 全语料（1,169 + 98 = **1,267 条**）MoonCalc 重跑：**1,267/1,267**（`match` 1,247 + `clock-tolerance` 3 + `excel-precision` 16 + `surrogate-representation` 1），无失败。

## 数组 / 交集 / 并集 / 隐式交集 / spill 引用批（`arrays.json`，2026-11-21）

| 项 | 值 |
| --- | --- |
| 生成日期 | M9 批 2026-11-21 01:17；spill 引用批 2026-11-21（同日，见 M9.1） |
| Excel 版本 | 版本 2610；Build 16.0.20527.20196（64 位；Home2024Retail；zh-CN）；`Application.Version` 16.0 / `Build` 20527 |
| 生成器 | `corpus/probes/run_probes.ps1`（PowerShell COM；数据驱动；按 `mode` 用 `Range.Formula`（normal）/ `Range.Formula2`（dynamic）/ `Range.FormulaArray`（CSE）写入并重算；读取标量或选区二维值）。M9 批由 v1 生成（SHA-256 `1bb754fa8f31cc814f9e4f1e68caf16bdc64420a2eb8e69d32c043be6fc3b8fe`）；M9.1 批由 v2 生成，新增 `cse:` setup 分支（SHA-256 `c63feac0a6bd4c239627a6aaa5631725f7ea2c6ccf303d6e2612540b97c96bc6`） |
| 规格输入 | M9：`corpus/probes/arrays.tsv`（238 条，7 列；SHA-256 `09831d1b802dd8aa83a5559c4f0638a35f36e040f145651380c2b74f2567052c`）；M9.1：`corpus/probes/spill_ref.tsv`（25 条；SHA-256 `7aa2e6c7ebd1337e68f708fd5a925ee0ec07d29dfd7bbdf382729bc1587be69c`） |
| 原始答案键 | M9：`arrays.results.json`（238/238 成功，0 条录入失败；SHA-256 `5fde606afa4ea9375bc51e83664bb8db4decc38c40d940689c665e5613b6a078`）；M9.1：`spill_ref.results.json`（25/25 成功，0 条录入失败；SHA-256 `f1a64bf01a27a6299f314ebf5bfd87828926e96f28d2946d722104efc445ca6d`） |
| 转换器 | `corpus/probes/arrays_to_corpus.py`（只复制结果 JSON 的答案值，不计算期望值；双来源、支持 `setupArrays`；SHA-256 `f2d1623d4b3e90704b5c9450f208ad4aeafca4c040228dc2f0f11e3f3716c1dc`） |
| 输出 | `arrays.json` **261 条**（M9 238 + M9.1 23）；SHA-256 `6119c6fca8c17b7693c6d54580b07e8d120e39c1c5c673e024714f3553fb9471` |
| 生成命令 | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes.ps1 -SpecPath <TSV 的 Windows 路径> -OutPath <results JSON 的 Windows 路径>`；随后 `python3 corpus/probes/arrays_to_corpus.py` |
| 计算模式 | 每条新建临时工作簿/临时表，写入 setup 网格与公式，`Application.Calculate` 后读取；CSE 用 `Range.FormulaArray` 选中多格；dynamic 用 `Range.Formula2`；normal 用 `Range.Formula`；不启用迭代计算 |
| 基准结果 | M9.1 时点 `corpus/cases` 全量 **1,528/1,528**：`match` 1,508 + `clock-tolerance` 3 + `excel-precision` 16 + `surrogate-representation` 1；无失败。加入 SEQUENCE 批后当前为 1,603/1,603（见下节） |

### 收录与排除

- M9 批 238 条从探针结果中收录；覆盖：空/单格/多格交集（`#NULL!`）、并集聚合与并集拒绝、`@` 显式交集、隐式交集（行/列/二维/整列整行）、数组字面量与逐元素广播、数组 `IF`、CSE 选区分发（截断/广播/`#N/A`/标量填充）、动态 spill、spill 阻塞 `#SPILL!`、`INDEX` `area_num`。
- 排除 `p014`/`p015`（`=SUM (A1:A2)` / `=SUM  (A1:A2)`）：真实 Excel 返回 `#NAME?`；引擎按用户要求把 `Ident + 空白 + (` 继续识别为函数调用（`SUM (A1)` 合法），属于**有意记录的分歧**，不进入权威分母。见 `docs/semantics.md` 的「有意分歧」节（本节曾误写成「函数调用与空白」，2026-11-21 修正悬空引用）。
- 排除 `p126`（dynamic `=INDEX(A1:C3,0,0)` 写在 C3）：公式覆盖了自身引用区域，Excel 缓存 0 是循环/覆盖瞬态，不是稳定语义；不作为答案键。
- `p074`（`=D4#` 写在 F1，D4=`SEQUENCE(3)`）在 M9 时点因 `SEQUENCE` 未注册不进入本批；其 `#` 语义当时由 M9.1 的字面量版 `s01`（`D4=f2:={1;2;3}` → `#VALUE!`）替代覆盖。**2026-11-21 SEQUENCE 注册后，p071–p079 已用 v3 重跑并收入 `sequence.json`**；原探针记录保留在 `probes.results.json`，不手改历史结果。
- `SEQUENCE`/`OFFSET`/`INDIRECT` 相关探针在 M9 时点均不进入本批：当时这三个函数尚未注册。SEQUENCE 已于 2026-11-21 注册并另立 `sequence.json`（75 条）；`OFFSET`/`INDIRECT` 仍未注册，继续按 `docs/adr/0009` 公开缺口处理，不以答案键伪装覆盖。
- M9 时点回放记录：239 条有效探针中引擎 **236/239** 通过；未过的 3 条即 p014、p015（有意分歧）与 p126（不稳定覆盖探针），理由同上。该回放是上一轮历史数字，不随 M9.1 改变。

### 说明

- 本批答案键来自与既有 1,267 条相同的桌面 Excel 版本，但由独立 COM 探针生成器产生；`arrays.json` 的 `array`/`anchor`/`setupArrays` 字段是 corpus schema 的扩展（见 `corpus/schema.md`），用于表达 CSE 选区、动态 spill 锚点、多数组 setup 与普通公式宿主格。
- 本批不包含手写期望值；`arrays_to_corpus.py` 只做结构与类型转换。
- 历史探针文件 `probes.results.json`（p072）与 `probes2.results.json`（q022/q023）中的 `#ERRCODE-2146826243!` 是**错误名映射修复前**的旧脚本产物（非当前引擎行为），按冻结口径不手改结果值；权威数组批 `arrays.results.json`/`spill_ref.results.json` 不含该值。

### M9.1 spill 引用批（`D4#`，2026-11-21）

| 项 | 值 |
| --- | --- |
| 探针 | `corpus/probes/spill_ref.tsv` 25 条（s01–s25），真实 Excel 2610 逐条生成，`spill_ref.results.json` 25/25、0 录入错误 |
| 入库 | 23 条（`s01`–`s11`、`s13`–`s20`、`s22`–`s25`）；`s12`/`s21` 使用未注册的 `ROWS`，**不收录**，属公开函数缺口；几何覆盖由 `s23`/`s24` 的 `COUNT(D4#)` 与 `s02`/`s20` 承担 |
| 裁定摘要 | `D4#` 是**引用通道**：普通公式按宿主格隐式交集（`s02` 行内=2、`s03` 列对齐但行外 `#VALUE!`、`s17` 单行按列）；聚合展开（`SUM(D4#)`=6/52、`COUNT`=3）；`@D4#` 仍显式交集（`s06`）；CSE/动态模式保留区域（`s07`/`s18`）；锚点无 spill 时传播锚点错误（`s09` `#SPILL!`、`s13` `#DIV/0!`）否则 `#REF!`（`s08`）；CSE 锚点（`s10`/`s20`/`s22`）与 1×1 动态锚点（`s11`）都构成可引用区域 |
| 引擎配套 | `eval_spill` 返回 `RangeValue::reference`；动态 1×1 锚点登记 `spill_ranges`；CSE 公式直接引用的动态锚点在 CSE 阶段前预求值（`recalc_arrays` 步骤 0）；动态锚点之间仍按键顺序、不做拓扑排序（公开限制） |
| 验证 | M9.1 时点：`moon test` 171/171（native + wasm-gc）；`examples/array-demo` 39/39；全量 1,528/1,528。当前（SEQUENCE 批后）：182/182、45/45、1,603/1,603 |


## SEQUENCE 批（`sequence.json`，2026-11-21）

| 项 | 值 |
| --- | --- |
| 生成日期 | 2026-11-21 11:30 (Asia/Shanghai)；`generated_at_utc` `2026-11-21T03:30:38Z` |
| Excel 版本 | 版本 2610；Build 16.0.20527.20196（64 位；Home2024Retail；zh-CN）；`Application.Version` 16.0 / `Build` 20527 / `OperatingSystem` Windows (64-bit) NT 10.00 |
| 生成器 | `corpus/probes/run_probes.ps1` **v3**（SHA-256 `6c0f849de7f0e8d7925dec5f088b723b3f61977e0601498deb393aac8f09de44`）。v3 在原有 TSV→JSON 行为外写 `<OutPath>.meta.json` 版本指纹 sidecar，并修正错误名映射（`-2146826238`→`#CALC!`、`-2146826182`→`#CONNECT!`）。M9/M9.1 历史批仍由 v1/v2 生成；本批指纹独立记录。 |
| 规格输入 | `corpus/probes/sequence.tsv` **75 条**（SHA-256 `a17a127634b5ddeba676c435584e9911d1cd8aba8cfde45b20f222a0966ddcd7`）：sq001–sq064 新探针 + 复跑原 `probes.tsv` 的 p071–p079 与 `probes2.tsv` 的 q003/q004（保留原 id，便于对照）。 |
| 原始答案键 | `corpus/probes/sequence.results.json`（75/75 成功，0 条录入失败；SHA-256 `7bda9408a906616b96e65a837e5ad4e85391ba551c1b2fc1af9a49fdf70b1638`）；`sequence.results.json.meta.json`（SHA-256 `a306589b6804161cfbe77caac7ea8884e40aed34637efc4235cbacc1ddc81f94`） |
| 转换器 | `corpus/probes/sequence_to_corpus.py`（只复制结果 JSON 的答案值，不计算期望值；`setup` 中 `f2:` 一律 dynamic、`cse:` 一律 CSE；id 前缀 `seq-`；SHA-256 `c53d307971c410bf39bce873b3ba54e46479657ef030638788089a14d4442dea`） |
| 输出 | `corpus/cases/sequence.json` **75 条**；SHA-256 `e490fe012068be584cab61a57a747c9e4320010369b86cfc12db8bdfe8aa2abf` |
| 生成命令 | `powershell.exe -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes.ps1 -SpecPath <TSV 的 Windows 路径> -OutPath <results JSON 的 Windows 路径>`；随后 `python3 corpus/probes/sequence_to_corpus.py` |
| 计算模式 | 每条新建临时工作簿/临时表，写入 setup 网格与公式，`Application.Calculate` 后读取；normal 用 `Range.Formula`、dynamic 用 `Range.Formula2`、CSE 用 `Range.FormulaArray`；不启用迭代计算 |
| 基准结果 | `corpus/cases` 全量 **1,603/1,603**：`match` 1,583 + `clock-tolerance` 3 + `excel-precision` 16 + `surrogate-representation` 1；无失败 |

### 语义裁定（全部来自真实 Excel 2610）

- **形状与行主序**：`SEQUENCE(rows,[columns],[start],[step])` 生成 rows×columns，格值 `start+(r*columns+c)*step`（sq003/sq012/sq014 验证 2×3、2×2、3×2 的行主序）。
- **默认与省略**：`columns=1`、`start=1`、`step=1`；Excel 接受省略实参与尾随逗号（sq030–sq033/sq056），因此解析器为 `SEQUENCE` 新增最小空实参支持：省略以 `Lit(Blank)` 表示，与空白单元格引用（`Range(Blank)`→`to_number` 0）区分。
- **强制转换**：文本型数字 `"3"`→3（sq009）、`TRUE`→1（sq010/sq064）、`"10"`/`"2"` 作 start/step（sq063）；非数字文本→`#VALUE!`（sq022）；错误值传播（sq023 `#DIV/0!`）。
- **维度与错误**：非负参数先截断（2.9→2，sq008）；截断后为 0→`#CALC!`（sq024/sq026/sq059/sq062）；原始负值→`#VALUE!`（sq025/sq027/sq060/sq061，含 -0.5/-1.9）；rows>1,048,576→`#VALUE!`（sq028/sq055）；cols 不预先按 16,384 拒绝：`SUM(SEQUENCE(1,16385))`=134242305（sq057/sq058）可生成，dynamic 锚点因越界得 `#SPILL!`（sq054）。`SEQUENCE(TRUE)` 为 1×1，不产生 spill（sq010）。
- **普通公式标量化**：`Range.Formula` 录入的普通公式取数组左上角（sq015–sq018/sq021），`SUM(SEQUENCE(3))`=6、`SUM(SEQUENCE(2,3))`=21（sq019/sq020）；与 q003/q004 一致，不因新函数而改变普通公式契约。
- **动态 spill**：锚点（如 D4）用 `Formula2` 写入，`SEQUENCE(3)` spill D4:D6；目标格被占用→`#SPILL!`（sq036/sq037）；锚点右/下越界→`#SPILL!`（sq038/sq039）；spill 格可被 `=D5`、`SUM(D4:D6)` 引用，`D4#` 走 M9.1 引用通道（sq040–sq045；p073–p079 同语义）。
- **CSE**：`FormulaArray` 选区按 M9 CSE 规则填充/截断/广播/`#N/A`（sq046–sq053）；现有 `cse_fill_value` 无需改动。
- **p071–p079/q003/q004 回放**：p071 `[1;2;3]`、p072 `#SPILL!`、p073 `=D5`→2、p074 `=D4#`@F1→`#VALUE!`、p075 `SUM(D4#)`→6、p076 `SUM(D4:D6)`→6、p077 `=D4:D6`@E1→`#VALUE!`、p078 @E5→2、p079 dynamic `=D4:D6`→`[1;2;3]`；q003/q004 普通公式均→1。这些探针重新进入权威分母。
- **引擎资源护栏（非 Excel 语义）**：`sequence_max_cells = 16,777,216`；超过时返回 `#VALUE!`，避免一次分配失控。该阈值是本引擎的资源限制，已在 `docs/semantics.md` 披露，不声称是 Excel 行为。

### 收录与排除

- 75/75 全部收录，无排除项；p071–p079/q003/q004 的旧排除理由（SEQUENCE 未注册）已消失。
- `OFFSET`/`INDIRECT` 仍未注册，相关探针继续书面排除；其余动态数组函数（FILTER/SORT/SORTBY/UNIQUE/RANDARRAY）仍是公开缺口（ADR 0009 M12）。
- 本批不包含手写期望值；`sequence_to_corpus.py` 只做结构与类型转换。
- 验证：`moon test` **182/182**（native + wasm-gc）；`examples/array-demo` **45/45**（formulas=13）；全量 **1,603/1,603**。

## M12 动态数组批（`dynamic.json`，2026-11-24）

| 项 | 值 |
| --- | --- |
| 生成日期 | 2026-11-24；`generated_at_utc` `2026-11-24T10:21:12Z` |
| Excel 版本 | 版本 2611；Build 20625；文件/产品版本 16.0.20625.20108（64 位；Home2024Retail；zh-CN） |
| 生成器 | `corpus/probes/run_probes2.ps1` **v4**（SHA-256 `8507d8085e3cddd01aecea3c026b100ce9ea2cea6aafb62ed59a90ba0e8170fa`）：每条探针新建工作簿，显式转换 COM 标量类型，文本用前导单引号写入以保留文本型数字；成功/失败均关闭工作簿，最终写完整版本指纹 |
| 规格输入 | `corpus/probes/dynamic.tsv` **140 条**；SHA-256 `2f7dbfc58e140796a1832134be02653f242978927bad0a917f15c6659f58ec49` |
| 原始答案键 | `corpus/probes/dynamic.results.json`（140 条，135 条有值、5 条 Excel 拒录）；SHA-256 `995aef51399445acbdad5cf76fdb24aad5811a86b6de6fcd52aeba18a5a0387f` |
| 版本指纹 | `dynamic.results.json.meta.json`；SHA-256 `ef26c985fa8dfe7e9efa62c480c96e680ba5477a9f72048fe24e7a1077b109c0` |
| 转换器 | `corpus/probes/dynamic_to_corpus.py`（只复制 Excel 结果；随机函数使用显式性质断言）；SHA-256 `811bef40b583a6c99c671277d5ce748a585bd8b457c62b555965e6aa893a49b8` |
| 输出 | `corpus/cases/dynamic.json` **128 条**；SHA-256 `12f507308cbbcf6542892c0e23d9f45f40724ac772ea4277d30aaab8b8e31a54` |
| 排除记录 | `corpus/cases/dynamic.skipped.txt` **12 条**；SHA-256 `744290db17a34cd435f6b00428b73c4cc24759d44d1056b36c02cce67435dcfc` |
| 基准结果 | 全量 **1,731/1,731**：match 1,697 + random-property 14 + clock-tolerance 3 + excel-precision 16 + surrogate-representation 1；无失败 |

### 语义裁定与排除

- FILTER 24、SORT 18、SORTBY 17、UNIQUE 17、RANDARRAY 22、ROWS 15、COLUMNS 15，共 128 条；每函数至少 15 条。
- RANDARRAY 的 14 条成功性质记录检查实际形状、区间开闭、整数性；100 格样本另检查均值 `[0.4,0.6]` 与至少 90 个不同值。错误/阻塞/COUNT 聚合仍为精确答案键。见 ADR 0011。
- `s12`/`s21` 的 `ROWS(D4#)` 语义已由本批 `ro002`/`ro014` 收回，CSE 与动态 spill 均为 3 行。
- Excel 拒录 5 条：`so013`/`un018` 使用空数组常量 `{}`，`sb003` 为水平 SORTBY，
  `ro004`/`co004` 缺少必填参数；均保留原始错误记录。
- Formula2 内联数组常量 5 条（`so009`、`un007`、`un008`、`un011`、`un013`）返回输入原样，
  属于非稳态 COM 探针产物；同类语义由网格范围探针覆盖，故本批不转答案键。
- `ro015`/`co014` 涉及 TRANSPOSE 在普通公式中的隐式交集，留到 M10 W5 与 TRANSPOSE 同批实现；
  本批 ROWS/COLUMNS 各用 15 条其他实机案例满足函数级覆盖。
- 旧 `corpus/cases/*.json` 字节未改；本批全部期望值来自 Excel 2611，不含手写精确随机值。

### 验证

- `moon test` **191/191**（native + wasm-gc）。
- `examples/array-demo` **56/56**（formulas=17）：新增 FILTER/SORT 动态锚点及 `#` 聚合。
- 全量 bench **1,731/1,731**；`bash scripts/check.sh` 与两个 demo 在检查点提交前复跑。

## M11 引用完整性批（`m11.json`，2026-11-24）

| 项 | 值 |
| --- | --- |
| 生成日期 | 2026-11-24；`generated_at_utc` `2026-11-24T10:49:38Z` |
| Excel 版本 | 版本 2611；Build 20625；文件/产品版本 16.0.20625.20108（64 位；zh-CN） |
| 生成器 | `corpus/probes/run_probes3.ps1` **v5**（SHA-256 `68ba5d48e940858ac7774e42073590f7428e1bd651e7ce34d99824f0d3003dd7`）：每条新建工作簿；支持表序、宿主表、工作簿/表级名称、Date1904、FormulaR1C1 与外部工作簿开/关状态；外部源与主表保存在同一临时目录 |
| 规格输入 | `corpus/probes/m11.tsv` **82 条**；SHA-256 `f801586d232b2f6c35366bfcec2fc3686363b96d7ac93349fe54b1bb75e9c5fb` |
| 原始答案键 | `corpus/probes/m11.results.json`（82 条，81 条有值、1 条 Excel 拒录）；SHA-256 `423a0f77373336f783bdcb07126a68bc6a2d38f00dc4a223c67ffe97f5cb3aee` |
| 版本指纹 | `m11.results.json.meta.json`；SHA-256 `73a2bb63707a2dd34e0c0939678dff722ce8c58125081601f841dba04c15bec7` |
| 转换器 | `corpus/probes/m11_to_corpus.py`（只复制 Excel 结果，生成网格/名称/表序/引用风格契约）；SHA-256 `8d838ea8fa463e332ee4553d2122b373da06c0a8a66ace09b11b59ca4e976ecd` |
| 输出 | `corpus/cases/m11.json` **81 条**；SHA-256 `589c85833350248dd7b3627d0957e1b836fdca4120d16aed8267b1bd4c454f99` |
| 排除记录 | `corpus/cases/m11.skipped.txt` **1 条**；SHA-256 `205ddec9f82918c0b3968953e53510ecc96142c949b0b7188b5a3ac409d24bbe` |
| 基准结果 | 全量 **1,812/1,812**：match 1,778 + random-property 14 + clock-tolerance 3 + excel-precision 16 + surrogate-representation 1；无失败 |

### 语义裁定

- 3D 16 条：按标签顺序展开、反向等价、区域/整列聚合、标量 `#REF!`、缺起止表 `#NAME?`。
- 作用域名称 16 条：局部优先、工作簿回退、显式跨表名称、遮蔽、链、自环/成环 `#NAME?`、常量名称。
- 省略实参 18 条：通用解析语法；逐函数默认值/错误（含 `LEFT(...,)=""`、`INDEX(...,1,)=#VALUE!`）。
- R1C1 15 条：绝对/相对/当前格、行列、范围、跨表、A1 混用 `#NAME?`；1 条越界引用被 Excel 拒录。
- 外部链接 16 条：开/关源工作簿、缺工作簿 `#REF!`、公式缓存、错误/空白/文本、双工作簿、源表缺失回退。
- 增量依赖图覆盖 3D、作用域名称与外部键；R1C1 因宿主相关 AST 显式全量回退，explain 标记 `oversized`。
- 历史 `corpus/cases/*.json` 字节未改；本批不含手写期望值。

### 验证

- `moon test` **202/202**（native + wasm-gc）；新增 M11 引擎/codec/增量/explain 回归。
- 全量 bench **1,812/1,812**；`bash scripts/check.sh` 在检查点提交前复跑。

## M10 W1–W6 探针与答案键（2026-11-24）

全部批次由 `run_probes3.ps1` v5 在 Excel 2611 / Build 20625 / 16.0.20625.20108 生成。
期望值只从 results JSON 复制；W3 随机采样按 ADR 0011 转为性质断言。每个已注册且未实现的
函数至少有 15 条有效答案键；降级候选按 ADR 0012 保留 3 条缺失资源证据。

| 波次 | 函数 | 探针 | 答案键 | 主要 SHA-256 |
| --- | ---: | ---: | ---: | --- |
| W1 统计/查找 | 113 | 1,735 | 1,696 | spec `3b09af7f…`；results `ab93facc…`；cases `5dbc10f8…` |
| W2 文本/逻辑/信息 | 48 | 736 | 728 | spec `73b8b935…`；results `1e689e77…`；cases `4801448d…` |
| W3 数学/工程 | 119 | 2,628 | 2,614 | spec `9e4a183a…`；results `74c82726…`；cases `3c2fc146…` |
| W4 日期/财务 | 73 | 1,261 | 1,261 | spec `62369c0a…`；results `cedf787f…`；cases `ee2bd17c…` |
| W5 数组/Lambda | 23 | 440 | 438 | spec `8190c7a6…`；results `0a05e353…`；cases `fa4c3746…` |
| W6 数据库/兼容 | 63 | 800 | 766 | spec `5ec3d94e…`；results `385bc81c…`；cases `8451597b…` |

- W1 规格修正了生成器多余的 CSV 引号；最终 1,735 条含补足探针，39 条拒录。`T.TEST` 在 COM 中需 `_xlfn.T.TEST` 前缀且必须传 4 个参数，15 条有效答案键均保留该前缀。
- W2 最终 736 条含 PHONETIC/MIDB/ISFORMULA 补足探针，8 条拒录。
- W3 分 `w3a`/`w3b` 两批串行运行后合并，另有 1 条 ERF.PRECISE 补足；12 条拒录，2 条随机非稳态案例转入 skipped。
- W4 1,261 条全部有效；W5 438 条有效、2 条拒录。
- W6 含 RANK/ENCODEURL/FILTERXML/HYPERLINK 补足；31 条拒录/排除，其中 TINV 的有效形式 `=TINV` 返回 `#NAME?`，已从目录分母移除。
- `wave_to_corpus.py` SHA-256 `be11b445…`；`randomize_w3.py` SHA-256 `1be70520…`。
- 各 results sidecar 保留 Excel 完整文件版本；W3 sidecar 另列分批 SHA-256。

### W1 T.TEST 补足证据（2026-11-24，2026-11-27 补登）

- `w1ttest`/`w1ttest2` 各 15 条，共支撑 W1 的 15 条 `_xlfn.T.TEST` 四参数答案键。
  两份 TSV 从历史 Windows 工作目录恢复，SHA-256 与 sidecar 的 `spec_sha256` 一致。
- 指纹：Excel 2611 / Build 20625 / 16.0.20625.20108；runner v5。

| 文件 | SHA-256 |
| --- | --- |
| `w1ttest.tsv` | `2ca0f9f995faaacc1f040163ad944bf2d949e6737292b4d3aed662bd1881a80e` |
| `w1ttest.results.json` | `404c628cea4149ac362529a591395efe5e4f6a07365a98ac0786cde71a89a6be` |
| `w1ttest.results.json.meta.json` | `4ced824100337ecff776ba530d341f50cfc87c667d2e03abcd1573133c53d5b2` |
| `w1ttest2.tsv` | `95dc76c6672a38f0a32188cf7a61ea277859779c467d3898d2b588199e2dcf45` |
| `w1ttest2.results.json` | `a359678f8c6edac61cf9e28a4ee75af8bf2d59ea54ea8c2a3fb23239b76b3550` |
| `w1ttest2.results.json.meta.json` | `eb666ab7395092ca7beee41b1062a65a9e2c9c492c6e4f52921a30fa546d3abb` |

## 2026-11-25 附录 C 修复会话：证据卫生与宿主侧契约

新批次全部由真实桌面 Excel 2024 / 2611 / Build 20625 / 16.0.20625.20108（zh-CN）串行生成，
未并发启动 Excel。历史 11 个 cases 文件字节不变；W1–W6、dynamic 等非冻结批按本节的明确
修正重新生成。所有期望值只从 results JSON 复制，随机值按 ADR 0011 转性质断言。

### R3 分母与采集修正

- **TINV**：`=TINV` 是名称而非函数调用，不能据此判未注册。新增 24 条有效两参数探针
  （`tinv.tsv`），全部转 `tinv.json`；另加 20 条尾部/反射澄清探针，共 44 条。实机确认
  `TINV(0.5,10)=0.6998120613124317`，且 `TINV` 与 `T.INV.2T` 在已探尾部一致。
  目录改为 registered/implemented，M10 分母 440（W6 64）。
- **W6 瞬态键**：保留历史 results，重新生成 `w6.json` 为 766 条；`w6-stockhistory-001`
  的 `#GETTING_DATA` 与 `w6-image-001/002` 的 `#BLOCKED!`/环境冲突分支移入 skipped。
  `w6.skipped.txt` 34 条，含 18 条错误三参数 TINV 历史探针；有效 TINV 已由新文件承载。
- **PHONETIC 重号**：`w2-phonetic-015` 的答案记录 `=TYPE(PHONETIC(A1))` 保留；同 id 的
  `=PHONETIC("hello")` 补探针被 Excel 拒录，skipped 原因已改为重号说明。
- **RANDBETWEEN 边界**：原 “blank upper endpoint” 是账目错误。v5.1 重探针 3 次均为
  `[2,10]` 整数，转 `w3-random-reclaimed.json` 的 ADR 0011 性质键。
- **dynamic Formula2 内联数组**：v5.1 重跑 140 条，5 条原被误判为“输入原样”的内联数组
  全部取得正确 spill 值，转 `dynamic.json` 135 条；ro015/co014 的 TRANSPOSE 普通模式键
  同时收回。skipped 从 12 条降为 5 条 Excel 拒录。
- **FORMULATEXT 错误源**：探针 setup 的 `e:#N/A` 在 Excel 中是公式 `=#N/A`；修正转换后
  以公式网格编码保留，答案值不变。
- **W3 重号**：`w3-w3-erf.precise-020` 的两个不同探针拆为 `...-020` 与 `...-020-topup`。
- **refs 回收**：5 条历史排除项在 v5.1 重跑三次，结果逐条一致（循环关闭单趟为 0），
  全部收入 `refs-reclaimed.json`；旧 `refs.json` 与 excluded 文件保持冻结。

### 运行器与原始错误码

- `run_probes3.ps1` 当前字节版本为 **v5.1**，新增 `evaluate` 模式与 `iter` 选项；
  SHA-256 `155208e43b191768ae1fd29dadc9efdd1381d1f441ef47680a60252a1ceb1959`。
  M11/W1–W6 历史 sidecar 的 v5 标签对应旧字节；旧字节已被后续修改覆盖，不能拿当前
  v5.1 文件冒充历史生成字节，故保留历史标签、SHA 和本节说明。
- `wave_to_corpus.py` 将原始 `#ERRCODE-2146826237!` 归一为 `#BLOCKED!`，将
  `#ERRCODE-2146826241!` 归一为 `#GETTING_DATA`；其他原始错误码不猜测、不静默改名。
- `transpose_normal.results.json` 是 2026-11-24 的 5 条普通模式补充探针，
  SHA-256 `b3ad4f0c71315a4be33bab28f4965ca3d5dac2eecfabe93bc6ff3bf538d938c2`；
  已被 v5.1 `dynamic_recheck` 的 ro015/co014 取代，只作历史证据登记，不重复计入分母。

### R4 宿主函数证据

- `host_offline1..3.results.json` 三次字节完全一致；12 个降级项保留 32 条稳定离线键。
  CALL/REGISTER.ID/CUBEMEMBERPROPERTY 在 `Range.Formula` 被拒录，v5.1 `Application.Evaluate`
  在新建工作簿上下文稳定返回 `#VALUE!`，据此纠正推断的 `#NAME?`。
- WEBSERVICE 离线 16 条、GETPIVOTDATA 普通网格 16 条；活透视表由 `probe_pivot.ps1`
  创建真实 PivotTable 生成 18 条，再转成确定性 `pivotCaches` 注入契约。
- 当前 `iter.json` 入库字节 SHA-256 为
  `e98782af9c0090c7de44b462e4c1ddf6a1ab0a052338bf7f74d350815ca68d9e`；上表旧 SHA 是
  历史生成记录。当前 `refs.json` SHA-256 为
  `1415b4da47ba0e7f197717f9636b2760ef85b6f92a437f6678e6467d82903eb7`。

### 本轮 SHA-256 清单

| 文件 | SHA-256 |
| --- | --- |
| `iter.json` | `e98782af9c0090c7de44b462e4c1ddf6a1ab0a052338bf7f74d350815ca68d9e` |
| `refs.json` | `1415b4da47ba0e7f197717f9636b2760ef85b6f92a437f6678e6467d82903eb7` |
| `tinv.json` | `85c506c42693ec2571e9b71fa9d4b6873914186c53062df2f6ea1be4e213ddd4` |
| `product-topup.json` | `c46b791f05bc596566a3f90ab4efb3e868cddd70b1893937f237b296d8e9e930` |
| `w6.json` | `8451597bffd702dfef45a7de4fb87cc2bef720390bca324f6c3121237090c723` |
| `w6.skipped.txt` | `035c447630777170d3ffd61aceb593929f1284fc1b0ca3e360641a3234df3aa5` |
| `dynamic.json` | `274dde4e04d43249bf1ee4819c772376af3d5509c54af81ea40cd41e4291af18` |
| `dynamic.skipped.txt` | `314fb7a720c71442964ed1a6ceca99f9c4c38e0ee76b92f452f38fd41daa459a` |
| `w3-random-reclaimed.json` | `c57ba7fb399245f00c599862bd1206d40c234291394fd19a4abaea09c6ccb52a` |
| `refs-reclaimed.json` | `6d557906d3ad514de9708d67c63aa46f0517bb8ae749865e50fb8b86c1e07617` |
| `host-offline.json` | `6ee1630e79950b0e53324d46193d20ab86669c4150a8d7433caea069250763f6` |
| `webservice.json` | `7d664c51c7980099294e914fd3a5c6eeabf1fd54c42aabef59931ceccac4d50a` |
| `getpivotdata.json` | `c5c522e7a39d2b4e185431ef9b303b1dbbb2d8b239df5fd2a740dad50c0099c8` |
| `pivot-live.json` | `add6fb0ff8f10400dfef8169deb0396c10c4d1b775bb171fc692f762a3bf144e` |
| `dynamic_recheck.results.json` | `64153a610892d054356d4e0e706fa95c648beb52374ea22f4ff553440ce679b9` |
| `w3_random_reclaim.results.json` | `fe3ce2f608ce21ba0261e9163c936a361f47983cfa7da02ca53321746ebe945a` |
| `refs_reclaim1/2/3.results.json` | 三次均 `ba2a92b8efd61cce329ee838ef908d36620170fd279c45c2ded1a36628fd01c8` |
| `host_offline1/2/3.results.json` | 三次均 `e6b92cee625ad17f59cc9e7adf4c521931868010cb811055d16daa619da282af` |
| `pivot_live.results.json` | `d98bbb28b1d7ac8d37eb352484b080252429f09fb0017e30c8298591c04d740c` |
| `w6_clarify.results.json` | `e059563d1793b6538e7d892df9309068307f6a844f6aa7c50ab8a4aa21d8e9c8` |
| `tinv_clarify.results.json` | `44af5f67b6ab35546067dbd658f3cf4da553fec81bcff563b30b15949a268da9` |
| `product_topup.results.json` | `11b88cc1ee76fde6532204852bf148b4f176d40452cf5dd771c7249bc094bb3c` |

### F4 漏登证据补全（2026-11-25）

- M11/M13/R3/R4 的 11 个漏登文件补齐如下；F1 新探针一并登记，全部 SHA-256 由
  `sha256sum`/Python `hashlib.sha256` 对当前磁盘字节实测。
- `tinv.results.json` 与 `host_variants.results.json` 的 sidecar 仍标 runner v5；生成后
  v5.1 运行器字节已覆盖旧 v5，且结果文件在后续批次中重写，故只能登记当前字节与 meta，
  不能从当前磁盘反推历史精确生成字节。该歧义与上文 v5/v5.1 说明一致。

| 文件 | SHA-256 |
| --- | --- |
| `probes/date1904.results.json` | `ac76c0792cd9b425ee8413ac1b694c1733db6dfd52774593147a9436dc088d2c` |
| `probes/tinv.results.json` | `3b5e85ba341a3e6b474ee1156cf524fcae553290e42af31c73ddd3b8c2a75e3e` |
| `probes/webservice_offline.results.json` | `7ab73d2f0045488c56150c47f2837845bbb8110bec434d8520bc5da804e6cdf7` |
| `probes/getpivotdata_offline.results.json` | `ac5f8a32ccc392252290e07f41e6645605deb43f8720c93d7f992f75d64199ca` |
| `probes/host_evaluate.results.json` | `09a9f66d7b32aa31ffbce316f4bd31f82a2755d806d686728265fd84793e127b` |
| `probes/host_variants.results.json` | `a4ad2c0f207998c708bf2a4dfe2dca55d767d5ce82405e5cd5f12941aee94331` |
| `cases/date1904.json` | `59d96b12de1e525df1276b74ce5abc6f8aa1780e973fa295e82a33e6fa4c094f` |
| `cases/iter_volatile.json` | `3f733c72814eed528c53795634d54f71d269c56a12099276f4689c025f3d1844` |
| `cases/locale_zhcn.json` | `7ad6115883083219a764a4f88c001a4833b5a27f1b9db8123e10613984695fdc` |
| `cases/nonbmp_case.json` | `c44708310694fb0f93b94514079613ed8338e0f60e0fb230b4bf86a3e18dc3dd` |
| `cases/numbervalue_clarify.json` | `2d54d6120d6db3c775df430c7623e4cc6bcfe4aee8318c9d9a010e511ef161f6` |
| `probes/f1_bond_components.results.json` | `f7c0f63404186a39ef7d01af1b55f23469dab97923e67c61a5ac67a9c379022c` |
| `probes/f1_bond_components.results.json.meta.json` | `d7ae8c9211717209b7ae8a2be399091a2ae6f03ddb986b967063ae37502c40e2` |
| `probes/f1_bond_components.tsv` | `0e9df9b33e361cb2bf8626c485e4382149694c0a6ec6240f868cce4b515f5184` |
| `probes/f1_finance_clarify.results.json` | `913a1834e77eeee3e3f3e2336def7302a4a1178e050d075c42e11398af56df8b` |
| `probes/f1_finance_clarify.results.json.meta.json` | `6704aa092ec90f5a5d47ba4d92b8a21155150b1a62ba30662e4fd0da3a853f14` |
| `probes/f1_finance_clarify.tsv` | `0bc4f8ac39f793e14f74570ef8708cd6887504a714005fca3b5c4b3f5817b43e` |
| `probes/f1_solver_clarify.results.json` | `b1c464345d87672e5452837021609660fe49ca75cb5458127abd71925ef717d3` |
| `probes/f1_solver_clarify.results.json.meta.json` | `fe3b1cad4c3382cd03812aed245bf1f962dbef68710278e286f63ec112a5f10a` |
| `probes/f1_solver_clarify.tsv` | `4962a5687e8c69ef9686f2af338391dbf1744db1015b359c194f80e90a134315` |

### M15 引用/TEXT 单元格公式批（2026-11-26）

- 运行器 `run_probes3.ps1 v5.1`；全部 meta 实测为 Excel Build 20625 /
  16.0.20625.20108。最终 `m15_cell_text` 批 224 条探针，223 条转答案键，1 条拒录；
  独立审查补充 `m15_review` 批 30 条全部转答案键。
- 研究批 1–5 使用 `evaluate` 模式裁定边界；批 6 发现颜色码在 `Application.Evaluate`
  与单元格 `Formula/Formula2` 间行为不同。最终主分母只收 normal/dynamic 单元格公式批，
  研究结果保留但不重复计入分母。
- `m15-refb-005`（`=2024 Data!A1`）被 Excel 以 `0x800A03EC` 拒绝，见
  `m15_cell_text.skipped.txt`；未静默移出任何已产生答案值的探针。

| 文件 | SHA-256 |
| --- | --- |
| `m15_text_reference.tsv` | `e61a723aeddcf8de8246faa09ae86be51fe0b1931d8524e6d3d8e6268a27b66d` |
| `m15_text_reference.results.json` | `975c9bb60e0911392fa4413787ca879fd8cd4c9db2b193da41a9e8c176ec9b8f` |
| `m15_text_reference.results.json.meta.json` | `530937b1e8cb7bd7da72fcc0103bd8ed5a6ebffaf9ef84285cb01fa3c3e4f6cb` |
| `m15_text_reference2.tsv` | `29c26207bd6167541d5021ea967bdb725e4eb58c1c41ab0a91ba6832cbfc484f` |
| `m15_text_reference2.results.json` | `5b0e986729566b85d22f79a374c4cc5fa05b904bb71ca61fa1800b57d746e20c` |
| `m15_text_reference2.results.json.meta.json` | `d983adc1543bf0bb19762730758cee9d348736ffd298165959b111114cc11e42` |
| `m15_text_reference3.tsv` | `18f101fd33bd4f54ef2fbbe20b281f6688685914518792526ee05a7a266ea9de` |
| `m15_text_reference3.results.json` | `dbedc470a806596eca3e17e8fc282a7710ebf6b6f97e36de639605dc825ac8d5` |
| `m15_text_reference3.results.json.meta.json` | `f8222070c47683e2e7eb04e46fcc1003c737c3d78b37b57ab35d514c9febd42f` |
| `m15_text_reference4.tsv` | `fcb88613c632e82bb4e6069751ab8a7d649c46afa4a6e6792a0bb8d880a62641` |
| `m15_text_reference4.results.json` | `b47621d4c7cdf5d13636d5a630200d2a1b9865d8a86d08eab780ece4ac654887` |
| `m15_text_reference4.results.json.meta.json` | `c91df0aefaa5a31c2d6d9fe38ce2684219beb1943088c0eeaf8e5f3b9375ba8e` |
| `m15_text_reference5.tsv` | `bef7c41055650584ac1ba8eb1b7f526626bc3d334847807580929b6a8bc12728` |
| `m15_text_reference5.results.json` | `ece26db2d06b75af4ac6a952d06fa5c2cd2b85d011a598c512b2573c626e5198` |
| `m15_text_reference5.results.json.meta.json` | `273363bf8a33994894a9e46fc8ae6c91429366624ddccee4f22bb52efc2d55c3` |
| `m15_text_reference6.tsv` | `e551472a664a2a2e69d44156434e0eec95c88598e41da9b2ba720401f8c45cda` |
| `m15_text_reference6.results.json` | `adeb9b1850f07ba37318f28851c49b2d12611275c5978402b43299aee0937677` |
| `m15_text_reference6.results.json.meta.json` | `eb17368452116712cf5e261d4ad2dc4ad461df0ce7c64ff235657cabc79090dc` |
| `m15_cell_text.tsv` | `79d345da82b184e5bae3cdf2401245f2ccfd0413df0c0de595560ebec3a4eed0` |
| `m15_cell_text.results.json` | `e35de199b11834d3ccdd39d657cbdb18793dd59342ce3aefa04a72fb9c346140` |
| `m15_cell_text.results.json.meta.json` | `14eb26ec69fbabdd730acb27557d5f17af2bda0d2a0fb959f155ec139286c03e` |
| `m15_to_corpus.py` | `9154d84ff0a570379534c825a594163a39ca9b6ce8ef1a2da0a9a4dc7f54e410` |
| `m15_cell_text.json` | `ab493cc55b5af9bf718ad68a5d39402189330c104c2b631f40c87724cedc4171` |
| `m15_cell_text.skipped.txt` | `dacfc9a587fb1cc8968c53d076f57ca9b9733559a60bf822095de8413c306a1e` |
| `m15_review.tsv` | `afe97f770ed2e94a81c57140b69996786737d306e437ef65d0a32afdfb50fac9` |
| `m15_review.results.json` | `ac0f0184c4ee8233a33626aa62eeef4a9a78d1cec0f18e8c4aa83ecea3487aaf` |
| `m15_review.results.json.meta.json` | `6b2e9ae5508bbda717f5c4bc61c98f58be418103275ce24a472d2809ea99b220` |
| `m15_review.json` | `e2ca6c92e3947b1f76e7c596b92271e1e3b50ce433207b9ae997063bb5495db0` |
| `m15_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M16 空工作表与整轴 INDEX 批（2026-11-26）

- 运行器 `run_probes3.ps1 v5.1`；Excel Build 20625 / 16.0.20625.20108。
  48 条 normal 单元格公式探针全部转答案键，无拒录。

| 文件 | SHA-256 |
| --- | --- |
| `m16_reference.tsv` | `0a4863fdf2102394b8c506f90ebdaf9446bf481e96656c8847d66dfd517c348c` |
| `m16_reference.results.json` | `8f29e0755a404b9fff4b240a2131d35e81ee7a384dc2d38decde8c904da69a7c` |
| `m16_reference.results.json.meta.json` | `8b5cf5d204bc888683c4139de43f2f75b7e3dc0addc62069a9d82f9daa78499c` |
| `m16_to_corpus.py` | `76b8a066358850faa7318fe28daed32c9db182e4a1fcd48e498df6e612458925` |
| `m16_reference.json` | `5afe611532c3598300ea416196c7e3be968066d21cd1c76999f3ea04fe76a5e3` |
| `m16_reference.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M16 CSE/动态拓扑依赖批（2026-11-26）

- 五批探针共 85 条答案键；独立复审补充批 16 条中 15 条入库，1 条超出 Grid 地址契约
  的 CSE 宿主选区记入 `m16_array_review.skipped.txt`。全部 meta 为 Build 20625 /
  16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m16_array_order.tsv` | `c533a396d20110e5688fede50d4776a31f3ca190688b0d73dba9215b84a5c92a` |
| `m16_array_order.results.json` | `b69924f0e4e9fce4765d4f0d0a61a7bffe11df19d864f78eda5264fa70d4327b` |
| `m16_array_order.results.json.meta.json` | `ad3ddbac000a7b183803ec921125972c94cc87a887635d246999e5e60caebdc6` |
| `m16_array_order2.tsv` | `e5a99037c604ae1daf0d976510619d1b2ce7431345c732ee2bcc3d661348871d` |
| `m16_array_order2.results.json` | `47492dd10d79bcce52531b21bd0bad89bf27db92b2493e1f9ef84ce2a0d9ca0b` |
| `m16_array_order2.results.json.meta.json` | `e1639674fa90edd8ee1fda748d59bc63e8ce15247a9978e49e46eedb6f9075e2` |
| `m16_array_order3.tsv` | `7817174ff6ac93a5db67497f0d91e1be0f276c0360554cc88ab3093f67f4402d` |
| `m16_array_order3.results.json` | `0737abd91832ae4d149e3aec562831e446e1e443243ae98ab828903a68bbafc9` |
| `m16_array_order3.results.json.meta.json` | `cbf72d641243671f38e06e3529597d1b66060f3f216d4aabd66404f214242620` |
| `m16_array_order4.tsv` | `66b35a340978387437df70112facb0733fceb71375b28918f2ea8ec98793e611` |
| `m16_array_order4.results.json` | `61cc2f23d699aad63130e63063ab7002e85ca2a1429bb4864ac25a50b5868fb0` |
| `m16_array_order4.results.json.meta.json` | `acce1a94e6ed81f172c4d47889f37d6920741660738a096a1c07ab5e2425f8e7` |
| `m16_array_review.tsv` | `348b22bd3d683365013b87b91e8b5979a21131012b946801e54cab6e8fd14ffa` |
| `m16_array_review.results.json` | `7380f8c6aea2022a9c33941f3bedea38c1d6d03122a8f924caad13748565b069` |
| `m16_array_review.results.json.meta.json` | `d0615d17826c1fb6cd635860e8f24d57e7fcbd4705a0a8184a86774ce53a223c` |
| `m16_array_order.json` | `c4ffef34bdcbc8e4f127951c1f99b8b199e3deac827cd60d42db2e780773a846` |
| `m16_array_order.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m16_array_order2.json` | `c9916622b5779e43c5c8f324544a2d78dae1e613a3a34e718d6aa589c1b1dd11` |
| `m16_array_order2.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m16_array_order3.json` | `07103ee3aa93648bc0a1654ae6134695c05f8e1b75bac7188c2859ece2d41223` |
| `m16_array_order3.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m16_array_order4.json` | `51eb34950912d5a411445c5117d37ea5d252f632fff52c76595205e606e9b52f` |
| `m16_array_order4.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m16_array_review.json` | `bea787ae70d521bfaf902b7c6ca4ac696af76acfe45fba4fefe860ae8dc28a0d` |
| `m16_array_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M17 TEXT 格式审计批（2026-11-26）

- 主批 80 条全部入库；独立复审批 20 条中 17 条入库，3 条被 Excel 拒录的会计零格式
  记入 skipped。全部 meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m17_text_formats.tsv` | `b99dbf4f851f6c0ddb819c010287f524066c7b0ad00f5a0215cb7ff0ea9d59d7` |
| `m17_text_formats.results.json` | `d26973e7b15c2a2acda8ee4ecbe4e605b36df5600478e142237241bf96d59002` |
| `m17_text_formats.results.json.meta.json` | `774052b934c4244476881ddc4103cb336a417d3da9eb920505acbb7b80ef2268` |
| `m17_text_review.tsv` | `9beacb2e9362ad549d4000b339fce0db2954de876e4c8d2d528b543e5c1b1b7d` |
| `m17_text_review.results.json` | `a80d53904b16eace77cfb22e1cf244441bedf52c7987c3cb65c495ec774cb35c` |
| `m17_text_review.results.json.meta.json` | `3c060d3a7a92059989cf61ee0135480765d2dbaedf08cc096b25a90640cd1b57` |
| `m17_to_corpus.py` | `128c93e8b24b22f72410fb909610aeaf8cdbb1d75c3f356d9ff18c003aeb8e06` |
| `m17_text_formats.json` | `ece2295e23db22fdb88ab2e34991b043eec039a4489eb25c3187334ada207b01` |
| `m17_text_formats.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m17_text_review.json` | `68cf8405cc527e8598209ff33eab3c89f7aebdd91491df75bcd63d954fc72ce8` |
| `m17_text_review.skipped.txt` | `644ab1961a51e01cfe40de10e937d920b0a2a14397c01864deff4ef723593db2` |

### M18 locale 日期名称批（2026-11-26）

- 608 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。
  生成器只读取实机结果，不计算月份或星期名称。

| 文件 | SHA-256 |
| --- | --- |
| `m18_locale_names.tsv` | `1c15514b1465974b42e75446c10e90c4350bff5de53abe5df9e8f5ad77798408` |
| `m18_locale_names.results.json` | `261efe207f5159b46c00412bcb17416901530bd9a91fa40498db33612f9010ea` |
| `m18_locale_names.results.json.meta.json` | `d4356bf00507813e91ec83041f82dc96d18f119852611240f2b3156d0b19a099` |
| `m18_to_corpus.py` | `e5be05a0f1f57295ae69897b436fcfe54355de8fdf5b5b5fd47d7a3786b9b67b` |
| `scripts/generate_locale_names.py` | `516d0a1f9a4c765859cd758affddda478f2c52825d235d3fc075db7e01f0b2f9` |
| `src/engine/locale_names.mbt` | `8eb4817635ef9060ddcb948430a0b1b579deb11342e109937669e5d46c97df38` |
| `m18_locale_names.json` | `d7f64e37b657cdb3b099c2e54bc5a089769dd962128eca6dca034cdb7f1a6036` |
| `m18_locale_names.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M19 高级 locale/DBNum 格式批（2026-11-26）

- 四批探针共 94 条全部转答案键；meta 均为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m19_advanced_formats.tsv` | `ef17e5de5dcac4c12e6bd5d67a8c30d782030499fd21abc841fd3deb22e120f2` |
| `m19_advanced_formats.results.json` | `b75352445607350c44eb5abcc7013f1ee325e611816af4c92695fcac92d96b59` |
| `m19_advanced_formats.results.json.meta.json` | `9cbdf74083f925b5fbcf25ee80f9b090213a02e3f982fa9139f417073840e948` |
| `m19_zeros.tsv` | `f73c6ab7acc672d7932f5dbb01235a128bd54f301e3d721d469657155c1b23cb` |
| `m19_zeros.results.json` | `0be85498f3881f3208d4ced01c373f023147942ef7a077e40fd19a7573ebad72` |
| `m19_zeros.results.json.meta.json` | `61621edaa1b638864c0d54ae3c549636009d6b97b8e2b26557ab16e6645fa359` |
| `m19_review.tsv` | `c7540596364dbcdc14a956f34005b0520dbb0ce43c3d4c6ed1392083b03c7f62` |
| `m19_review.results.json` | `edcc81df2d7d407e0fd593b4d0797ed3d87b07aaeb3e267972222eb069afda7c` |
| `m19_review.results.json.meta.json` | `288265484460c73d231d600b7c40bb6fa8e2c36af6d167264387c6a54bf4e344` |
| `m19_review2.tsv` | `bacf272043996d7f2a5fd82daf968e2296466fcd5ccbb86d16bc958c58485269` |
| `m19_review2.results.json` | `a345f838c9a0ef9d535ad2d24581599c955b5dcf359dec37dcf3f6ea4807aede` |
| `m19_review2.results.json.meta.json` | `ddfb77a5b5b4534b1b559c90cf9fdb2760880cef0a6c939f102c793d8c8f43ac` |
| `m19_to_corpus.py` | `dd7fb676b3cfecd243c59299ab06959d55cc180524889d2af3f26106742b1614` |
| `m19_advanced_formats.json` | `aaf2f8d6451b3aaf297ace6e54eeb7a8d79778861e66877ddfe58d88952914f7` |
| `m19_advanced_formats.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m19_zeros.json` | `48d764dc142d6d617caa3e2e65f300c5d62f803ceef39f862f2c8891420e53a3` |
| `m19_zeros.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m19_review.json` | `f1f2c55cddb376dd8d61dc5c084b21f0fe9034addee27cbe24bb434fa56cb597` |
| `m19_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m19_review2.json` | `489dd26064e0a2253eee19e5f128dedd7f7d9f38cdd479d84110145072d15b83` |
| `m19_review2.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M20 locale AM/PM 批（2026-11-26）

- 两批探针共 72 条全部转答案键；meta 均为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m20_ampm.tsv` | `7eb781961e9f5c91ba7bb6dc1404af206e37ea9deab04b21581484964afbf39c` |
| `m20_ampm.results.json` | `373b058fbff794d5772432a9d6782e63286ea85d0c809c255c6670d85a861429` |
| `m20_ampm.results.json.meta.json` | `9624f61b1792798848987f915869054c5923857abcb66f8298e125d1e97fdb15` |
| `m20_ampm_am.tsv` | `edb281f66a2e608b028bca09bf45f4ed28386863694e5216c29555252e23bcaf` |
| `m20_ampm_am.results.json` | `f0c84066efe7c201ca9970fc2a511abe8f5327953810eca8e648bf795535f9ef` |
| `m20_ampm_am.results.json.meta.json` | `b6fc0f50d6fd7e313120b2b436b831e09f6ad529bf47eed464f3fb19fb389dc1` |
| `m20_to_corpus.py` | `95562baa141db48aae91550d3dcd208f37caf128f544447c1c305a058d583b23` |
| `m20_ampm.json` | `02df4c92a9879e68f0deab8db43fb66b1772653a7755ef21f4dc50bf424dd507` |
| `m20_ampm.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m20_ampm_am.json` | `37db2381c28bc20080eaa3c9a59392354832db5822e7e5b8877f8e6f68635ca2` |
| `m20_ampm_am.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M21 TEXT 分段边界批（2026-11-26）

- 50 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m21_sections.tsv` | `1e2bc336f94a6c90a64a5c7ab611de7505096b13d987f71dcdacbbbf5cad6a11` |
| `m21_sections.results.json` | `c6b994be715d05e5f8b5a7bb6a336d9e211b9a9abab545544d043b1b180378dd` |
| `m21_sections.results.json.meta.json` | `d2c2c0f6ed37bbe24a2cd4eb021b2dc253ace2b878a35899b3116f2c01b0ccbc` |
| `m21_to_corpus.py` | `3e38be9214eb8d928e604276202f71213680fda63e90018172189cb48a92efb3` |
| `m21_sections.json` | `ea20b0b870e8ec81e3a4b133382dd7f4d4d6eb1cbe19847df5ea7a11270c4b53` |
| `m21_sections.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M22 locale 名称与 AM/PM 扩展批（2026-11-26）

- 608 条名称探针与 48 条 AM/PM 探针全部入库；meta 均为 Build 20625 /
  16.0.20625.20108。M18 的 `locale_names.mbt` 仅将入口改名以组合第二批名称表，
  当前字节哈希已在上文更新。

| 文件 | SHA-256 |
| --- | --- |
| `m22_locale_names.tsv` | `c6ee271613a2603d1937389b164e3fdc49a5fb9283fa80434c2f94880823d468` |
| `m22_locale_names.results.json` | `708550255f757571e1c3552eb2b0a4be9bcf768193b1a30b65cbf8db2925d224` |
| `m22_locale_names.results.json.meta.json` | `cc4aab257e667966045ec60674cb314846f360909c7d03019e91a8f54f4e9b43` |
| `m22_ampm.tsv` | `68b1683a914c6abfb1220d30e63ebdc012927af0df9e37b45371fd4400ce00e4` |
| `m22_ampm.results.json` | `70610fb96069a4d5d6f163dd002b73f2c8c1bfe607d71d28252284b33ad80438` |
| `m22_ampm.results.json.meta.json` | `6dc23dff02892444ed0a50875a35814a9e3a1edc8733d65ed2b05a6e403b597e` |
| `m22_to_corpus.py` | `fe780b5bc6aa95acc9cd5f71b3ebff1c44c37082eca0c672b5e669a6ef233d4f` |
| `scripts/generate_locale_names_extra.py` | `258f6214e50f2be92d5b6fac2e0cb363069fbebe80b60bb136f05e953b824e2f` |
| `src/engine/locale_names_extra.mbt` | `a71e1a90bc89d71157a1126a5bdbaef3cbe674805e89e86bec732765c90edf47` |
| `m22_locale_names.json` | `0a2a1e165cc39d79b7b7e1470f90b2aadcfbea696d0b38ed36544d79d205e52e` |
| `m22_locale_names.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m22_ampm.json` | `986ccd09ee40734ee6b0871517bab3331999663f6fbb56545e99eb047600c413` |
| `m22_ampm.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M23 TEXT 确定性差分批（2026-11-26）

- 240 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m23_text_diff.tsv` | `cb18e996b56d3020d6f2f01058620379a4c66c5399df4b3ff472075f167ac7b1` |
| `m23_text_diff.results.json` | `a303eeaaa4be4dd86013fd0d77010cb695f3907b062a2c33109ab7863d6c7213` |
| `m23_text_diff.results.json.meta.json` | `624c9e50b12614e705b91932a73d4bc489ad54e299ec16b5bdd310e3b3c2fd46` |
| `m23_to_corpus.py` | `81859b4c02263f3bbb546eecc75e12407b8d7161ce1a3cdfd2e16745a35fc23b` |
| `m23_text_diff.json` | `46fe8f386c4042c7c11e0c8c0ea4cd570fa01b8759f35fa3230c5c593f6dd069` |
| `m23_text_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M24 深度 TEXT 差分批（2026-11-26）

- 300 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m24_text_diff.tsv` | `3f0a15b665ab66eea2e891ef30531a29930baab12b714726cd08780690159701` |
| `m24_text_diff.results.json` | `5fb899dec11277d735df31ee25a75d6577a291317df194928b89eca5f80343af` |
| `m24_text_diff.results.json.meta.json` | `f71920d71afdcce11383871232ff7f8b34fd1ce65c6b04e2a4283cebf24dfdbd` |
| `m24_to_corpus.py` | `6db0f3c1e9c9b1a2b0985f8258b3769e65b5ae346503d9a6123ea4c429d3590f` |
| `m24_text_diff.json` | `68977fc074af7399996ed43dae1a69fed7bf3da5e62561b27a803c44488e1283` |
| `m24_text_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M25 TEXT 边界差分批（2026-11-26）

- 300 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m25_text_edges.tsv` | `b4c6651e2aa460d1e5f611550dbf2d707f5dfd8f73de8f6fde2062ec825974ee` |
| `m25_text_edges.results.json` | `3c0960d50283bdf116d960a86aba131cfc022fdf8a4b99ae55b5b4e19a885b54` |
| `m25_text_edges.results.json.meta.json` | `770a717bb5794c5e9f582a8cdd4027142109190c57a83305ea46044c0c2a2e0e` |
| `m25_to_corpus.py` | `4f535e3fe64e9fbc8957c14fcced79830705b32e3856b09a64541c1800f9a690` |
| `m25_text_edges.json` | `0b5cff85930abaa08fb5984d2b3f0ef40ef96d26e8f211db6538db3228ef430b` |
| `m25_text_edges.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M26 标量语义差分批（2026-11-26）

- 300 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m26_scalar_diff.tsv` | `c0ea3e7c01a7ff8884b21d92fb64592b76009bb4a9927d64f00fa4fa40bfbe27` |
| `m26_scalar_diff.results.json` | `f8405ef1181912010d1a1763b8cc48388c869c76a1ec98704d79eda456240942` |
| `m26_scalar_diff.results.json.meta.json` | `bbdf22eada39295679e8950d83425929960cedbde65f059bf742b68eeda9cfec` |
| `m26_to_corpus.py` | `ebaa2e578410595b4a4aedaeb75840cb30786869f8fec67fc9cfe2b34aaffaad` |
| `m26_scalar_diff.json` | `ef857a17ef69607d5f76770a87c9374ae3e2a01da88c105f4b274e331de35c4f` |
| `m26_scalar_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M27 查找/日期差分批（2026-11-26）

- 94 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m27_lookup_date.tsv` | `fb61130b6f88fa674dc717508ec2e12412307a1c4d0d55a2dea447f32f36ab43` |
| `m27_lookup_date.results.json` | `6a4b7eb93654ad7ce8fb993ecc2524a407a4956a13b817620454acad856f319a` |
| `m27_lookup_date.results.json.meta.json` | `d59118aef8a81a9b912fcbe001e80e787361ce260ccabb6a6032a51e7f72d4d8` |
| `m27_to_corpus.py` | `dea56ce31f5f21e0d25e91c1dbeacd65a4e016c432342f61558adc405466075d` |
| `m27_lookup_date.json` | `9f2796a7d0017a74492683d2175f7260f36b63095fb84982fc79e9f32bac8a90` |
| `m27_lookup_date.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M28 数学/工程/复数差分批（2026-11-26）

- 253 条 normal 探针全部转答案键；meta 为 Build 20625 / 16.0.20625.20108。
- `IMPOWER("1+1i",2)` 的近零实部尾差按 ADR 0013 单列 `complex-precision`，不混入 match。

| 文件 | SHA-256 |
| --- | --- |
| `m28_math_diff.tsv` | `066b73ec852c6ee0cf093b544543bca6fd36d051f2ab7501de37fd3b3bfd2a6c` |
| `m28_math_diff.results.json` | `4b923e2398f2fc9e60515ae47a9ca78f25af659d11ca64f143b766304dda26c4` |
| `m28_math_diff.results.json.meta.json` | `fdfbcd473858faaf4f39c23bb909f2e3e059c75c9b77a78d5b4967ae8bee6b26` |
| `m28_to_corpus.py` | `916583be055459755866bb30e417663b7684b3c8842b496c4a1bf789b78abbea` |
| `m28_math_diff.json` | `8429d755842eec7f270ee171675c86166dcb9046801be1cb2b70658ff8570335` |
| `m28_math_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `docs/adr/0013-complex-precision-bucket.md` | `56e0a29f22a67abfecab346ff415a028edd5c7b8a798c2c964ea26c388856081` |

### M29 文本函数差分批（2026-11-26）

- 两批探针共 140 条全部转答案键；meta 均为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m29_text_diff.tsv` | `cbce03fe4cbc1a8fc274c89c550d45db75618bd9e36c562d13c5b59ba34bd01f` |
| `m29_text_diff.results.json` | `f564176ba46320313492df85d4f6ad7afb3a00150e37c95a4ac8a799e14e7c47` |
| `m29_text_diff.results.json.meta.json` | `a613ec45c4f4d41e3ca3eddc0277e295e18a1816d156becd1a6e5323221236f4` |
| `m29_text_review.tsv` | `9819d648cbcbb409b4c8733a915183f072e378fc4ee2a2d01f13c42e9c4af0e4` |
| `m29_text_review.results.json` | `f5741359d75bee87e5e1a092efb054a0e431032ea4a119072f609238fbb9a2cd` |
| `m29_text_review.results.json.meta.json` | `60bbcb7986c21fefc40423f27d2c1039b700cdba9449d7ff66d96148b6e91daf` |
| `m29_to_corpus.py` | `fd50b2032957d434daf63abdd707f0b53db3419ee33b4b725b58e83b60746505` |
| `m29_text_diff.json` | `e6cf86c51094182cde684eda198980af5d80bafeb40efea3a87c316070678638` |
| `m29_text_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m29_text_review.json` | `64d3b1598b3efcf5a75a6232a7557826330ecf2db81f948506e918483980e28d` |
| `m29_text_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M30 逻辑/数据库差分批（2026-11-26）

- 主批 135 条有效记录，19 条探针 setup 错误拒录并保留；修正后复跑 20 条全部入库。
  meta 均为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m30_logic_db.tsv` | `e7ba4345f97ac07b2c98857a648a3f41c34f9f7f897ec773eaf86fa1c0a9671d` |
| `m30_logic_db.results.json` | `c2bb066487242b14230c57113dab26bcee507eb7cff60fd12ad78567a5715145` |
| `m30_logic_db.results.json.meta.json` | `97f6bfba47b1fafcda9bd35ccca31c3f44d5cd6c4982b90a6caef3c29a4cb3d2` |
| `m30_review.tsv` | `25fa57f78af276b9c7e971502f328886c15675580d910de53b9cbdbd78bd3ed4` |
| `m30_review.results.json` | `a059c11f0deecefda8ce11f7ebd641d8995347e239f5542472c7790a0d149119` |
| `m30_review.results.json.meta.json` | `b3f14ff270dcf87d81b4e4330bd18aff3d568ae4a1aaa3c16f24fd99535d1471` |
| `m30_to_corpus.py` | `d484634b7bbf15ef31827a24cc3ca4da646d62194d10c945beec412243072a2d` |
| `m30_logic_db.json` | `2a628335684a277b30bdbb2c36afce1da4899d9c4c7a9a3ec9997b1e9cad21b5` |
| `m30_logic_db.skipped.txt` | `f140c90df8fa48b1e8a1eb665be9b6ca331ff174ba5cb16c8f0f805b840bac70` |
| `m30_review.json` | `cb7d2701b45977b42c936fa609ac1f3c7482e1f997647065b0dc8f0c05884bab` |
| `m30_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M31 统计函数差分批（2026-11-26）

- 67 条有效答案键，1 条 `MODE.MULT` 普通标量探针被 Excel 拒录并保留；meta 为
  Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m31_stat_diff.tsv` | `e8ae1ca4a7c6b9cf211efaf5bb0f5b079311482a4ad84a707ebe1845d518654d` |
| `m31_stat_diff.results.json` | `9fefda2c59069283a99bac298df9d6f8372f67900a5b2ea0538398a0d902a382` |
| `m31_stat_diff.results.json.meta.json` | `3c05ef41a4e3329b05eb5e0b07dc45be3db173e889a406b58f8ef0c040c0b7f4` |
| `m31_to_corpus.py` | `77fd57e83a12cf0049e0a98d054cbeadfbe0d45ec405371e303e30f6c5fe521e` |
| `m31_stat_diff.json` | `4693c98de450c0b11b473d4a995f4c5deda79ca260e0914ae620477cbf2598b6` |
| `m31_stat_diff.skipped.txt` | `32de6030053c66d6f77a24186701cdbda31a9a2e86543ab6ffadd94ba7202a1a` |

### M32 日期/时间差分批（2026-11-26）

- 三批探针共 120 条全部转答案键；meta 均为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m32_date_diff.tsv` | `da2555c3e1bdd0b316efbd38294457e2cdf68a45898e0dd76f35fe0976edf42d` |
| `m32_date_diff.results.json` | `37d1cd1fa02d21eebce61cb3439626fc4b30232e5167af965d89a0aef577f7b3` |
| `m32_date_diff.results.json.meta.json` | `09b4dc0b2bf336fe81b8056e7341d89f1f09c8aa147d21870386489efe8e3033` |
| `m32_time_review.tsv` | `ab306b37d98886ea3d325db15c86d5f365078fe86a63828037644006f00b3e21` |
| `m32_time_review.results.json` | `d0cc5ae6547acd85fb4ca33e3b29deb7814a87ced7de6272b42a85314b7eaed9` |
| `m32_time_review.results.json.meta.json` | `476946858cd0d6bf87de888bdb2253b34c0505592d4e23e0ed210e78fd58d2e8` |
| `m32_time_limits.tsv` | `32ce1dae1e77d59d958b3c0e5d40262717a7d012dad636443b4462b0cff9cb93` |
| `m32_time_limits.results.json` | `69d4cbcce69669c2dd643626933af40c1de61fef696a11a44dc06b4e53f3f69e` |
| `m32_time_limits.results.json.meta.json` | `1b50b254bcae72dd107069fb496225dd48ee4b063e825f4ba895c41027f80569` |
| `m32_to_corpus.py` | `0ea9644f13777b57043ed7ce37a1945ce0ebde1e19cbabb3e8eda35591c09d36` |
| `m32_date_diff.json` | `4f3fbddd1bcf0b2356e4a983155d1930178e89a389cfeeecf056293c712af4ab` |
| `m32_date_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m32_time_review.json` | `f50aa7f1e924bbfff910537463335d0363c3fd1e2e0397ab63019558ce2236a7` |
| `m32_time_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m32_time_limits.json` | `0ed03b42c3037095eb99a64e171600ec73dbcc933c4f1ea2ab9576c32a1acd42` |
| `m32_time_limits.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M33 动态数组函数差分批（2026-11-26）

- 两批探针共 82 条全部转答案键；meta 均为 Build 20625 / 16.0.20625.20108。
- 覆盖数组形态函数与 SINGLE；SINGLE 获得 17 条答案键，满足每个已实现函数至少 15 条。

| 文件 | SHA-256 |
| --- | --- |
| `m33_array_diff.tsv` | `792553674963bc55c5a03c7f361da1930372273fc9e07db91a1f047044ed4f6b` |
| `m33_array_diff.results.json` | `04205f29a9b7f41b7b79a9f472dad3bb17eee8941d3877dacce6e8e4c108d1ab` |
| `m33_array_diff.results.json.meta.json` | `9555be1267d7841a2bf635f9c9e385da9bf87386d5e1a007f2122f8d7d7bd575` |
| `m33_array_review.tsv` | `a2489b10a3a1d3d828eed865b5d802369b3c4ebd0c82e113937593ca620513cc` |
| `m33_array_review.results.json` | `1ded6beee7c1213e8cb7990075731834fb5050e3be921975264c91da01c5015a` |
| `m33_array_review.results.json.meta.json` | `8965ca187268003a40dc5a968edc2e4fe803e370e4a3f9575b1354f9382855f9` |
| `m33_to_corpus.py` | `2b194c23f6f116be5b548a777666c3c9ff8a842eae02a1ba631b477d4284d5f5` |
| `m33_array_diff.json` | `9d454c7f6a261fa78ea756eaea9b044bd5a76f8ee0c5f7875c540d560f210595` |
| `m33_array_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `m33_array_review.json` | `b2ad3ca24fa4914914e594cb355ef61860e440a523c0b3f0639980761dfc3392` |
| `m33_array_review.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### M34 LAMBDA 回调族差分批（2026-11-26）

- 三批探针共 254 条，200 条转答案键；28 条 Excel 拒录，21 条混合二维/长列向量 MAP
  或超过 512 层原生递归保护的边界另存 skipped。meta 均为 Build 20625 / 16.0.20625.20108。

| 文件 | SHA-256 |
| --- | --- |
| `m34_lambda_diff.tsv` | `d2c1c40b5828ec749ee6a1ecca4dc9eafaffd4712d1d7dfb8c4f494dc4cdd005` |
| `m34_lambda_diff.results.json` | `497fc0957bfd517d32c43ad3f0ea853da40a5e9960595da4bf0c0e7972068be9` |
| `m34_lambda_diff.results.json.meta.json` | `2895d677fcee0ac2271bf0a4d43a2f8063d4bc61c774da0a3cd3ac9e49760abf` |
| `m34_lambda_review.tsv` | `14845241825c950d014ea5a92fe1f79ff029a8ae5d7245a78c7e15657b6f53e2` |
| `m34_lambda_review.results.json` | `01d2243e45a8acb6936408fb0f8c6e1115c3947cc71beaab25e344ca727ef26a` |
| `m34_lambda_review.results.json.meta.json` | `a73858d30e9137663c8f0394b31b88b8391eb494e15d0a2eeefcc6a6ef6fb205` |
| `m34_map_shapes.tsv` | `fdd274b7d97ec0d78abe5869688f2e1e227262fbc77fd58102055b7c14df934f` |
| `m34_map_shapes.results.json` | `0a8da7190465bb0bf63d6f75675072945ce3df90aad1deb1d51f556f297dcede` |
| `m34_map_shapes.results.json.meta.json` | `81315873728f7849ec3b960e9048c1b7618bd7aec3a13468bc3e22025103a20e` |
| `m34_to_corpus.py` | `7bb467e30390baeb388061d2e5b29ab5f117934c5ba874ae08f5c94f62ee5fbc` |
| `m34_lambda_diff.json` | `8e32313e877e7d920fd2cab7b859a28c4936eadc8b60f5f460a58c79068ad694` |
| `m34_lambda_diff.skipped.txt` | `2663325775f6fb478527fc5cde681b77c3a753f059ffd93a88966e1c311f532a` |
| `m34_lambda_review.json` | `6be255ea216299a9be04112dd5272c850bcd50f8d8dd832abcee8febc9684f08` |
| `m34_lambda_review.skipped.txt` | `40aa83e4a49448d0260581d9b9fd18519d015b890dbd6d419baefa2115107f52` |
| `m34_map_shapes.json` | `d5d5208388a140b019744892ddbdcc3d9694715e45633738caf6394690f0cfb4` |
| `m34_map_shapes.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |

### Q1 MAP 混合形状与递归前置版本重钉（2026-11-27）

- 用户在 Q1 首次探针发现文件版本漂移后裁定继续；新批目标重钉为 Excel 2024 / 2611 /
  Build 20625 / **16.0.20625.20142**（zh-CN），见 ADR 0015。历史 20108 文件保持原指纹。
- `q1_map_shapes` 160 条探针中 156 条有效、4 条空数组被 Excel 拒录；整批复跑结果 JSON
  字节一致。`q1_map_diff` 240 条固定种子探针全部有效，作为规则推导后的留出验证集。
- MAP 裁定：结果形状取各输入最大行×最大列；有效区域取各输入最小行×最小列；有效格内
  按结果行主序扁平索引读取各输入，索引超过输入长度时取该输入末值；有效区域外直接
  返回 `#N/A` 且不调用回调。1×1 不广播；首实参可为标量，后续标量返回 `#VALUE!`。
- `m34_reclaimed.json` 从原 M34 results 收回 20 条 MAP 失败键；review-007 与 5 条递归键
  留到 Q2 的 `m34_reclaimed2.json`。所有期望值只从实机 results 复制。

| 文件 | SHA-256 |
| --- | --- |
| `probes/q1_map_shapes.tsv` | `a50693ec8ab27f009ea900678011f139696da33e96c13ba91529e69db605814b` |
| `probes/q1_map_shapes.results.json` | `460d0f91edf183df8b5a44a34dc7f2306412053d25bd36de6709a01e09f53cd9` |
| `probes/q1_map_shapes.results.json.meta.json` | `c65a60ca2ab3900bf76ce1f170eaea17bf53bfc75f254b7c793958bd2036bd16` |
| `probes/q1_map_shapes_repeat.results.json` | `460d0f91edf183df8b5a44a34dc7f2306412053d25bd36de6709a01e09f53cd9` |
| `probes/q1_map_shapes_repeat.results.json.meta.json` | `8884fc1c375e25d0a67dfad280be3732360b0b8f9f1a48f0097565af23e8f659` |
| `probes/q1_map_diff.tsv` | `96e4497f024c5ba21e746dd091d6a06dd5a9791979754d234982d055323aa3db` |
| `probes/q1_map_diff.results.json` | `951863dc267b04aad511d07098e975740d1973da77e27ec796f9525ac47655ad` |
| `probes/q1_map_diff.results.json.meta.json` | `b3b79e3ab868cea3024ff13e3a1aa5e4dd01ec8e70ae7a67730139f25bedfb2c` |
| `probes/gen_q1_map_diff.py` | `5bec6e0352434c047b682655a0d0ce8a36a05d3536529426bc8ed9f63239eb09` |
| `probes/q1_to_corpus.py` | `178bb7a1456277ff5b385d6365d525caa1a9eae0f1b545e2516330907889899f` |
| `probes/m34_reclaim_to_corpus.py` | `5b1f6cdac0f341532f0a1928d3290c78dd57547247ef2d6e0870572600c012c1` |
| `probes/m34_to_corpus.py` | `7bb467e30390baeb388061d2e5b29ab5f117934c5ba874ae08f5c94f62ee5fbc` |
| `cases/q1_map_shapes.json` | `ff603af0d5aa525ee628bd50624b2925deb8045e359f1a0bca85c6a03721058d` |
| `cases/q1_map_shapes.skipped.txt` | `cc5f630add36904dc1d7ca951469e4f5ea3915baa0b250658b348e97963400c6` |
| `cases/q1_map_diff.json` | `a971440fde94d3f1abfba894d5a1c12c4a7d7f5b0db8612611635390a87f7323` |
| `cases/q1_map_diff.skipped.txt` | `e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855` |
| `cases/m34_reclaimed.json` | `5a669be3a883282fd07f96537423e3fb86bdce9221f943cd5cc17a3b5c400bd5` |

### Q2 LAMBDA 递归边界与显式栈（2026-11-27）

- 全部探针指纹为 Excel 2611 / Build 20625 / 16.0.20625.20142。计数体与互递归最大
  8,190 层，累加体最大 5,459 层，再深一层返回 `#NUM!`；LET 包装全局计数上限 8,189。
  无基例环返回 `#NUM!`；LET 自引用递归返回 `#NAME?`。稳定批三次独立运行结果完全一致。
- 引擎改为显式续体栈，LAMBDA 调用不消耗原生调用栈；护栏按实机标定的参数数量/LET 深度
  实施，见 ADR 0016。`m34_reclaimed2.json` 收回 5 条递归键与 review-007。

| 文件 | SHA-256 |
| --- | --- |
| `probes/q2_recursion.tsv` | `f8f7e03837302eea6e1160f199fb284efd5c559cb4c9f3ff3df35e20d3489fd9` |
| `probes/q2_recursion.results.json` | `37f46ccb71f52f8289b9bbfa270abf0cad25cc73f6ef3a3952e13f5276e16a98` |
| `probes/q2_recursion.results.json.meta.json` | `0a0ffa94a948d982c5a0309040cb2c03ac7bf6bbec4506a3888e989c9d7a8291` |
| `probes/q2_recursion_bisect.tsv` | `11ecc950bdac5a88f01987618d45693e520321b9c1c2be94116d0e65df004397` |
| `probes/q2_recursion_bisect.results.json` | `1603f2f5644c743960e4d980e7b61e92243790393be009c418ad44e4fd70bdff` |
| `probes/q2_recursion_bisect.results.json.meta.json` | `b4bb0c96c6ae4035028c94b87e10e19b0e5782d268d3e75a8ca66ad3fa0ea527` |
| `probes/q2_recursion_bisect2.tsv` | `fa95c2e5ef3c1b85a70c26cd670f785823146cddaf82301047035548df1ba9d2` |
| `probes/q2_recursion_bisect2.results.json` | `72f9b401b20c6697de6d2fdc70b9a62d4924eff35fd318161940e50b9246407b` |
| `probes/q2_recursion_bisect2.results.json.meta.json` | `831fef374e4511bcbbb11e8a672e15b8ea850fbc6e1e71ebc7399bc5cb13b2bc` |
| `probes/q2_recursion_bisect3.tsv` | `c298b8a3d6151e0671dcff0c777cdabd0c07accfff48f711542d5451ac714a58` |
| `probes/q2_recursion_bisect3.results.json` | `d2e3b03da30c12e52ae1e6d9d779622cdc805adec09ec4d385c5afdd854ead19` |
| `probes/q2_recursion_bisect3.results.json.meta.json` | `52dc22052bfdb02b158c0c984d2b4588c7d4147fa221791036f5763d148d0053` |
| `probes/q2_recursion_bisect4.tsv` | `e55529e781ce28955a415a2535fa4305eb526ec775f09502ac3b7c009300eff4` |
| `probes/q2_recursion_bisect4.results.json` | `299a9d1b94431c699ab0d67656d93c3169a169211ee1f98b39afa8f18d7f907b` |
| `probes/q2_recursion_bisect4.results.json.meta.json` | `d1d5e743896906e0e86f09eb1d25d75dba18d9b250e56b28d40d1b490fc1b53f` |
| `probes/q2_recursion_boundary.tsv` | `648b2882227de7c0602096a706d804e5b50d5107ac83a826dfce9a14f59064b6` |
| `probes/q2_recursion_boundary.results.json` | `fbcce80a8ea16852d7163679933728e6fa98bb420b3ec1ea6bc943c6d2879126` |
| `probes/q2_recursion_boundary.results.json.meta.json` | `d3d9c017142e0defbf491f87f4b72a0318b1cb2e87c1ee0e9921856131b2ffdf` |
| `probes/q2_recursion_stable.tsv` | `a15426014c7b745a49f1cd6452c6973e26c561b544a8a4b163d97079c4a24a4e` |
| `probes/q2_recursion_stable1.results.json` | `d89752afc8f93dd11738d808842588aae4be48e02c457b6c6380576df0f28e25` |
| `probes/q2_recursion_stable1.results.json.meta.json` | `3eec6908fe30b99910aef49ce31e8742939bb1c66edc0ada3192d907367eb44b` |
| `probes/q2_recursion_stable2.results.json` | `d89752afc8f93dd11738d808842588aae4be48e02c457b6c6380576df0f28e25` |
| `probes/q2_recursion_stable2.results.json.meta.json` | `8abcf5de907b0d1a6388bbd44d64889a43eb14fa4c5a04582e50086b258f06ea` |
| `probes/q2_recursion_stable3.results.json` | `d89752afc8f93dd11738d808842588aae4be48e02c457b6c6380576df0f28e25` |
| `probes/q2_recursion_stable3.results.json.meta.json` | `f6d2f204eaec6907108dcb9984edd6780d136ff7e80c15c94042d6dbcc1c47e6` |
| `probes/q2_let_bisect.tsv` | `379c724fdb8604b00c96fbb576b9d48a3e9b545b20139fb2d76fa0e308c467e5` |
| `probes/q2_let_bisect.results.json` | `8dd253897b3eae8a992457f318e7a6b7d295b84ed7eae442a879aac75c0f67bc` |
| `probes/q2_let_bisect.results.json.meta.json` | `468c841a145d71b13d3fec544d7b74607184332490d3bc4daf966a9485cac1ee` |
| `probes/q2_let_clarify.tsv` | `404b3f549f755fe45c8d6022b0d221713666f2ab5394cf4ee04db6f9ef531628` |
| `probes/q2_let_clarify.results.json` | `e20fc20346d90573856e449958a43bb5f4364260ce06700e69720602bfc3e136` |
| `probes/q2_let_clarify.results.json.meta.json` | `e53df575f4a4ac19178a2e5f0d0d53704e583d336d6ea8aef4361862ac729a18` |
| `probes/q2_to_corpus.py` | `12ce838820ebc7e637e35d8d1ae29e1c14857a607768f7d6728a0d4264bbc9dc` |
| `cases/q2_recursion.json` | `e236a7e7c056985f113643d7e482fc9759bb64963bf6fdda4da87e0d1a9beebc` |
| `cases/m34_reclaimed2.json` | `01fb2269ff67281b6eb5bafef5f8e4b80023bcaebc402a0282619dd2033fbb5d` |

### Q3 CSE 工作表边界与排除卫生（2026-11-27）

- 14 条 XFC/XFD/最大行探针中 10 条有效、4 条真越界被 Excel 拒录；有效键覆盖
  XFC1:XFD3、XFD 单格、最大行、动态 spill 越界与 CSE 聚合。`m16-review-016` 收回。
- 排除守卫零错误零红旗；RAND/RANDBETWEEN、宿主瞬态、W6 瞬态与 IFS 拒录均补证据引用。

| 文件 | SHA-256 |
| --- | --- |
| `probes/q3_cse_edges.tsv` | `1194a82a7ba0b3108de6b3e506992d6dc511851e4558203da74954b8eb5bc99f` |
| `probes/q3_cse_edges.results.json` | `1150732c690b82776b43cd46471e79a01b1426cb01f73c4652c0b4dc0313fa6b` |
| `probes/q3_cse_edges.results.json.meta.json` | `983a5bc0d71e6ce758c89c5408f9e5286c0fc00023baddc5eacee7a887c335cf` |
| `probes/q3_to_corpus.py` | `895ffddabfce8bcbad0e5703da05897e528497be11064043006d0522347556fb` |
| `probes/m16_reclaim_to_corpus.py` | `b6b698cde4731aacdac5fe63ea85d5f0ea1e52a24c0f07f9b2c831d5ee84aa4b` |
| `cases/q3_cse_edges.json` | `d6c5440272ce466266facfb7ea620f0d748acfcb5b7be381d0cca5981a3b914d` |
| `cases/q3_cse_edges.skipped.txt` | `5fd4e3e926a2ecd0d642d51c131acd2cc26f49292ee059f2f6a9758d283d3db1` |
| `cases/m16_reclaimed.json` | `9340a71b87b890f08ffe2d2dee3110920e52d984c7c12e3f43a023cf26cf5333` |

### Q5 独立对抗复审补正（2026-11-27）

- 复审发现 W6 转换器在检查 `entered` 前硬编码跳过所有 TINV，隐藏了 2 条稳定键：
  `w6-tinv-017`（`=TINV` → `#NAME?`）与 `w6-tinv-018`（`=T.INV.2T(0.05,10)`）。
  已删除硬编码分支，两键收回 `w6_reclaimed.json`；其余 16 条三参数 TINV 均为 Excel 拒录。
- 恢复 7 份历史探针 TSV，SHA-256 与 sidecar `spec_sha256` 全部一致；audit-corpus 继续
  校验 results/spec 存在性、SHA 与 Excel 文件版本。守卫新增 skipped 内重复 id、转换器
  非 entered/EXCLUDED 硬编码 skip、缺失溯源目标与文件版本漂移检测。

| 文件 | SHA-256 |
| --- | --- |
| `probes/transpose_normal.tsv` | `999b6b0de1f6a50d9a818e7501ac2aed40acced7ff5e3b754a5bc2ca398b4ae5` |
| `probes/w1topup.tsv` | `476a836ab97b3c83f9744572a29204139c8bee2d4f538147d59c3f8c6eb74368` |
| `probes/w3a.tsv` | `aa15f64c82265d2c75d4c1e60011e3ec45d23f4b651283bccb3178b90d28cda7` |
| `probes/w3b.tsv` | `f257d5b861522c8213c50486a09445745b62d1f1df42fe73ec231cf0de8643eb` |
| `probes/w3topup.tsv` | `73512bdb3f9ee2d32e91208ab3ed91ffc8ef9984e93e4376c6108b43756316cd` |
| `probes/w6topup.tsv` | `e7bd6d04304f483c0bd8bc2da987296ea50f1bfdfa111b05d38ab57894efdae3` |
| `probes/w6topup2.tsv` | `dda76aa1344ce68bf6f65a21161a81361ba0631c348d2ff626e58385be1aada7` |
| `probes/w6_reclaim_to_corpus.py` | `ec1e97fbb204002c01c2731bdf965e9d0e1cb64979f8d74700507d150fc92e0c` |
| `probes/wave_to_corpus.py` | `0f542b87e34b431d9e3231fca7402562ba7538d67b63b3344c17c2c2b0dcbf63` |
| `cases/w6_reclaimed.json` | `9cac9f2c33d9ebdb171e0a54efde1695945e2e5712ac1debd0569219dd345d70` |
| `cases/w6.skipped.txt` | `035c447630777170d3ffd61aceb593929f1284fc1b0ca3e360641a3234df3aa5` |

### S1 机器可读补充登记与三处过期 SHA（2026-11-27）

- 当前字节登记与历史 `superseded` 记录统一收在 `corpus/PROVENANCE-REGISTRY.json`；
  audit-corpus 同时校验 Markdown 与注册表，禁止 last-row-wins 静默覆盖。
- `corpus/probes/randomize_w3.py`：`1be70520…`（c661362）→ 当前
  `8406a439d540c02dbe9684e3c89f02ae004aa7b5d56b9842be0401e97b1e8254`；
  变更来源 `54292e2`，旧值保留为 superseded。
- `corpus/probes/dynamic_to_corpus.py`：`811bef40…`（4aa6e9f）→ 当前
  `f672618c87706fc332ad42a7f4622f57944ff01932601c29fd21d52cbaf45622`；
  EXCLUDED 清空来源 `658176c`，旧值保留为 superseded。
- `corpus/excel/generate_corpus.bas`：M7 的 314 行形态（463df79，`dc4eae00…`）与 M8 的 834 行形态
  （acf0837，`f45fc1eb…`）均保留为 superseded；当前 857 行形态来自 `d26138f`，SHA-256
  `7f88173ef3fd88164ac5fa38cdde613e4fedbb89482b6aadb7230a2c62d797cd`。
- M9/M9.1 的 4 份 results 原先早于 sidecar 机制；新增 sidecar 明确标
  `historical_reconstructed=true`，只从同时代 PROVENANCE 记录复原版本/runner/spec/results
  指纹，不声称是运行器当时写出的文件，不改任何答案值。

### S2 递归护栏再标定（2026-11-27）

- 正式批 `s2_recursion_guard` 共 72 条：8 种体形态 ×（上限−1/上限/上限+1）×3 次独立
  工作簿运行。72/72 均录入并取得确定值，三次逐条一致；上限为 3 参 4,094、4 参 3,275、
  体内一层 LET 5,459，单参计数/重体/字符串/数组/互递归 8,190。
- 指纹：Excel 2024 / 2611 / Build 20625 / 16.0.20625.20142（zh-CN），runner v5.1。
- spec/results/meta/converter/cases/skipped 当前 SHA 均登记在
  `corpus/PROVENANCE-REGISTRY.json`；72 条答案键只从 results 复制，无排除项。

### S3 Q2 漏收收回与全仓探针销账（2026-11-27）

- `q2_recursion_stable1` 入键；`stable2`/`stable3` 是稳定性复跑，不重复计入分母。
  `s3_q2_reclaimed.json` 从全部 Q2 批次收回尚未入键的唯一 id **66 条**，旧
  `q2_recursion.json` 字节不动。
- 历史澄清/研究批 `w3_clarify` 71、`f1_finance_clarify` 36、`f1_bond_components` 28、
  `catalog` 23、`host_evaluate` 15、`f1_solver_clarify` 13、`w6_clarify` 7、
  `transpose_normal` 5，以及旧 `probes`/`probes2` 各 9 条，共 **216 条** entered≠None
  探针写入 `corpus/dispositions/probe-dispositions.json`，逐条说明仅为语义澄清且对应
  权威键已在具名批次；不把“从未转换”当处置。
- `arrays.skipped.txt` 补登 s12/s21 的 ROWS(D4#) 覆盖去向与三条历史方法学排除；
  转换器丢弃路径改为显式 skipped/disposition，随机性质违例改为响亮失败。
- S3 转换器、处置账、新 cases/skipped 与修改后的转换器 SHA 均登记在机器可读注册表。

### S4 冻结输出保护（2026-11-27）

- m34/m16 基础转换器默认输出改到 `_build/`；同样保护空 EXCLUDED 的 dynamic/m33。
  `corpus/FROZEN-OUTPUTS.json` 列出受保护答案键，audit-exclusions F8 拒绝空 EXCLUDED
  转换器默认写回这些文件；reclaim 入口仍显式写新文件。
- 修改后的四个转换器与冻结注册表 SHA 已登记；旧默认写回形态保留为 superseded。

### S5 独立复审补正：20142 重探、冻结全量化与 locale 证据（2026-11-27）

- 首轮独立复审为 RED。其列出的 10 条非随机差异已用指定 Excel 2024 / 2611 / Build 20625 /
  16.0.20625.20142 / zh-CN 重探，每条三次独立工作簿运行：COUPDAYSNC、COUPDAYS、三条
  RATE、TRANSPOSE、OFFSET 并集共 7 类稳定差异保持存在并修复；RANDARRAY() 三次均为
  `[0,1)` 标量，转性质键；两条 `SUM (` 既有有意分歧仍为 `#NAME?`，逐条保留处置。
- `s5_review_reclaimed.json` 24 条 = 21 条确定值 + 3 条 RANDARRAY 性质；6 条 SUM-space
  探针写入 `corpus/dispositions/s5_review_divergences.json`，不静默排除。
- `s5_recursion_extra.json` 18 条补测 5/6 参：最大 2,728/2,338，再深一层 `#NUM!`，每点
  三次一致；ADR 0016 追加 S5 修订，6 参以上仍明确为外推差异窗口。
- 新增 `s5_locale_fingerprint.json`：真实 COM `LanguageSettings.LanguageID(1)=2052`
  （zh-CN）；runner v5.2 起 sidecar 记录 UI language id。历史 meta 不伪造 locale 字段。
- `corpus/FROZEN-OUTPUTS.json` 扩为全部 84 个权威 cases JSON 并附字节摘要；所有生成器默认输出改到
  `_build/`，实跑默认入口后 cases 零改动。S5 spec/results/meta/converter/cases/disposition
  与 locale/runner SHA 见机器可读注册表。
- 第二轮独立复审 RED 后，确定函数禁止随机 property，orphan case、evidence alias、source collision、
  条件 EXCLUDED、helper discard、spec/results 错位与冻结重排均补夹具；check.sh 强制两个审计。
  26 条历史公式用 20142 normal/evaluate 重裁：24 条 TEXT 的普通公式均为 `#VALUE!`，
  Evaluate 差异属宿主 API 研究；`f1-rate-g-100` 普通公式收回 1 条 RATE 键。
- 第三轮独立复审 RED 后，收回二维普通 `TRANSPOSE(A1:B2)=#VALUE!` 稳定键；随机性质识别跳过
  字符串字面量，非稳态必须引用 ADR/PROVENANCE，source 别名逐条处置，freeze/spec/locale
  manifest 以审计脚本内钉死摘要作为信任根；旧 342 个测试身份与至少 52 个夹具进入门禁。

## S5 第四轮复审后的补充

- `s5_historical_reclaimed.json`：20142/zh-CN 正常模式重新探测 26 个稳定键（1 个二维 TRANSPOSE、24 个 TEXT 色值/分数键及 1 个 RATE），均为真实 Excel 答案，无手写预期；Evaluate 研究键在 `s5_historical_reprobe.json` 按模式差异登记。
- ADR 0018 记录 `SUM (...)` 与 `SUM(...)` 在指定调用上下文中的真实差异；既有 6 条 corpus 不变。
- 第四轮修复后冻结清单覆盖 84/84 个权威 case JSON；469 条 clarification 必须有具体 case_ids，无覆盖证据不能排除稳定键。

## S5 第五轮精确对账回收（2026-11-28）

- `s5_exclusion_reclaimed.json`：2 条 20142 稳定键（refs-names-027、p126）；六条历史 spec-only 拒录重探中五条 entered=None，refs-names-027 与 p126 均稳定，旧非稳态排除撤销。
- `s5_r5_reclaimed.json`：135 条 20142 稳定键，全部由 `s5_r5_reclaim.results.json` 转换，期望值不计算；覆盖 W3/F1/catalog/历史数组与 M16 等此前无精确 case 的研究键。
- `s5_r5_spill_reclaimed.json`：1 条 20142 CSE `ROWS(D4#)` 稳定键；撤销旧 s21 错误别名。
- `s5_pivot_reprobe.results.json`：18 条 20142 live PivotTable 结果在原始 JSON 中记录实际缓存契约；旧结果缺缓存的证据限制按 ADR 0020 披露。
- 所有原 79 个历史 cases JSON 与 1295e6b 逐字节相同；当前冻结清单 87/87。

## S5 第十六轮空 TEXTSPLIT 实机裁定（2026-11-28）

- `s5_textsplit_empty.json`：6 条 20142/zh-CN 答案键（dynamic/normal 各三条）。`TEXTSPLIT("","",,TRUE)` 为 #VALUE!；`TEXTSPLIT("a","a",,TRUE)` 与六参数数值形式为 #CALC!。
- 修复标量输出对空 Range 的越界；函数在构造空矩阵前按实机返回上述错误。当前冻结清单 88/88。

## S5 第十七轮元数据 Range 与 arity 契约（2026-11-28）

- `s5_metadata_empty.json`：3 条 20142 稳定键，INDEX/OFFSET、INDEX/INDIRECT 与 IF 范围元数据均为 AREAS=1；IFERROR/OFFSET 变体被 Excel Formula/Formula2 拒录，按 entered=None 留证。
- 修复元数据空 Range 的 INDEX/IF/IFERROR 解引用；`T` 纳入 volatile 值不敏感投影。
- 修正 Excel arity spec 与 gen_w1 的 BINOM.DIST/PROB；新增 510 项 runtime-arity 可信清单并由 audit-corpus 与 registry 交叉核验。当前冻结清单 89/89。

## S5 第二十轮数值护栏实机裁定（2026-11-28）

- `s5_numeric_guards.json`：16 条稳定键、10 条 entered=None 拒录。ASINH/ACOSH 1E155 为 #NUM!；REPT 空文本最大 Int32 为 ""；全表 COUNTBLANK 为 0，A:C 为 3,145,728；ISOMITTED 与常数一幂均为确定值。
- 1E308 的 ASINH/ACOSH、REPT、NORMSDIST/NORMDIST/LOGNORMDIST 在 20142 Formula 入口被拒录，原样留证；引擎对同类极端有限输入返回 #NUM! 或饱和 CDF，不产生 NaN 字符串。
- 修复 ln 非有限循环、REPT 空文本短路、COUNTBLANK Int64/Excel 溢出口径、ISOMITTED 与常数一幂 volatile 资格。当前冻结清单 90/90。

## S5 第二十一轮 VDB 大期间实机键（2026-11-28）

- `s5_vdb_large.json`：2 条 20142 稳定键（1E20 起点=终点返回 0；普通控制返回 900），1 条 1E308 拒录。
- VDB 大期间 DDB 闭式快进、start=end 直接返回、有限进展/100,000 期护栏见 ADR 0022；期末未达 salvage 时按实机控制收尾。
- 当前冻结清单 91/91。

## S5 第二十二轮分布护栏实机键（2026-11-28）

- `s5_distribution_guards.json`：3 条 20142 实机键。GAMMADIST 溢出比率为 #NUM!；现代/legacy BINOM.DIST 大规模密度均为 2.5231325213893734E-05。
- 修复 w6_ln 非有限循环、gamma 密度比率校验，以及大二项系数的稳定 log-PMF/Stirling 修正；小参数路径保持原实现。
- 当前冻结清单 92/92。

## S5 第二十三轮分布终止实机键（2026-11-28）

- `s5_distribution_termination.json`：11 条稳定键、1 条 legacy BINOMDIST 拒录。最大二项累积/范围/逆/临界为 #NUM!；大 Poisson CDF 为 1；大负二项现代累积为 1、legacy PMF 为 0；MULTINOMIAL/HYPGEOM 大参为 #NUM!。
- 修复累积二项 beta CDF、Poisson 上 gamma 参数顺序与尾饱和、负二项 beta CDF/稳定 PMF、Multinomial 非有限早停；审计只识别显式定界/表格/标签 SHA，科学计数法不再误登记。
- 当前冻结清单 93/93。

## S5 第二十四轮端点与循环实机键（2026-11-28）

- `s5_endpoint_loops.json`：39 条稳定键、3 条留证（1 条 T.INV 1E308 拒录，2 条极端半阶 beta 尾部差异见 ADR 0024）。
- 修复二项/负二项 p=0/1、beta/gamma/F/Weibull/Poisson 零边界；COMBINA 对称、DB 闭式、DOLLAR 十进制缩放；累积分布与半阶 beta 有界核。
- ADR 0023 披露分布/组合操作上限，ADR 0024 披露两条窄尾部数值差异；当前冻结清单 94/94。

## S5 第二十五轮统计边界与重复来源（2026-11-28）

- `s5_stat_edges.json`：40 条 20142/zh-CN 稳定键，另保留 8 条排除记录；期望值全部来自真实 Excel 结果转换。
- 大 shape gamma/Poisson 使用 Wilson–Hilferty 与正确尾饱和；F 逆函数使用解析 `(1,1)` 尾与对数二分；累积超几何改为有界 PMF 递推。
- 二项/临界二项端点、COMBINA、DB、DOLLAR 与半阶 beta 尾按实机矩阵修正；五条极端 Gamma/F 逆函数数值核差异见 ADR 0025，不以硬编码答案或放宽容差掩盖。
- `s5-or-clock` 原始未注入时钟记录由同 ID 的独立 `s5_or_clock.results.json` 重探证实非稳态；仅注入 `now` 的重复运行答案键进入基准。
- `s5-finv-df13` 在两个独立结果源中公式数字字面量不同但语义与答案相同；两条精确源记录均保留，`corpus/dispositions/s5_stat_edges_source_reuse.json` 显式登记来源复用。
- 当前 135 个 meta/results 来源、1,043 个当前 SHA、95/95 冻结文件；精确探针对账零漏收。

## S5 第二十六轮数值核与审计绕过（2026-11-28）

- `s5_r26_numerics.json`：33 条 20142 稳定键、24 条 documented-divergence；覆盖 F 右尾逆、Gamma 逆阈值/概率 holdout、半阶 beta 尾、COMBINA Int32 边界与 OR/AND 错误传播。
- F 右尾改为直接尾概率对数反演，消除 `1-alpha` 抵消；`(1,1)` 使用解析尾。Gamma 逆在 `A>=1E8` 使用稳定 Wilson–Hilferty 展开，`A>=9E9` 的实机非单调核按 ADR 0025 公开降级。
- ADR 0024 补充 `A*(1-X)>=100` 的半阶 beta 渐近尾差异；ADR 0025 按实际 Gamma 域与极端 `F.INV.RT(2,1)` 分支逐源固定 scope。
- 审计新增 E118–E121：伪造双来源重复记录、死 volatile 非稳态、disposition 路径别名扩分母、iter 绕过 clock 依赖；非稳态资格复用 random/clock 结果依赖分析，重复 case 按完整记录身份对账。
- 当前 136 个 meta/results 来源、1,050 个当前 SHA、96/96 冻结文件；精确探针对账零漏收。

## S5 第二十七轮边界与 volatile 证据（2026-11-28）

- `s5_r27_numerics.json`：33 条 20142 稳定键、44 条 documented-divergence；另有 8 条独立重复运行键并入同一文件，覆盖 COMBINA 负分数、F 极端尾、Gamma 概率 holdout 与 beta 邻点。
- COMBINA 在 `n>0,k<0` 时于截断前返回 #NUM!，同时保留 `COMBINA(0,-0.5)=1` 的实机控制语义。
- ADR 0025 移除“1E8..5E9 全段一致”的错误表述，公开 `A>=1E8` 表征差、`A>=9E9` 非单调核，以及 F 逆 `p<=1E-300`/近一极端域；scope 按 R27 实际失败 ID 固定。
- IF 非稳态随机例外收紧到既有 `w3-rand-013` 的源/ID/公式；clock 非稳态拒绝控制流。E119 补足 ADR 证据，E122/E123 证明常数 IF-RAND/IF-NOW 均被拒绝。
- 当前 138 个 meta/results 来源、1,059 个当前 SHA、97/98 冻结文件；精确探针对账零漏收。

## S5 第二十八轮中形 GAMMA 逆核精度补正（2026-11-28）

- `s5_gamma_midshape.json`：72 条 20142 稳定键（`A∈{1E4,3E4,1E5,3E5,1E6,3E6,1E7,3E7}` × `p∈{0.001…0.999}`，每点三次独立重复取首轮），全部进入精确分母；22 条落 match、50 条落 excel-precision。
- 探针 `s5_gamma_midshape.tsv`（243 条 = 9 个 A × 9 个 p × 3 次重复）指纹 `16.0.20625.20142` / zh-CN；三次重复逐位一致，`A=1E8` 的 9 点（27 条）按 ADR 0025 留证并在 `POLICY-SCOPES.json` 逐 ID 固定。
- 60 位十进制裁判核对：Excel 全网格相对误差 ≤1.2E-16（正确舍入）；旧核在 `A=1E4..1E7` 偏差 2E-12…8E-9。修法为稳定对数前因子＋`stirlerr`、放大级数与连分式上限、`p==0.5` 捷径收紧到 `A>=1E8`（ADR 0025 第二十八轮补正）。
- 精确探针对账零漏收；当前 140 个 meta/results 来源、1,068 个当前 SHA、98/98 冻结文件。
