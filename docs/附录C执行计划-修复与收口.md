# 附录 C 执行计划 · 修复与收口版（2026-11-24 审计基线）

> 本文档取代 [附录C执行计划.md](附录C执行计划.md)（旧版保留作历史）。
> 上一轮执行已完成 M12/M11/M10 证据采集，但 W1–W6 引擎实现停在半成品且门禁红。
> 本版以**独立审计实测**为基线，先修复、后收口。第一部分给决策者；第二部分整段
> 复制给新会话执行。所有数字均为审计实跑结果，非转述执行日志。

---

# 第一部分：执行计划

## 1. 审计基线（已实测）

**干净完成（不动）**：阶段 0 基建；版本重钉 2611/20625（ADR 0010，用户裁定）；
M12（dynamic 128/128，含 14 条 random-property）；M11（m11 81/81）；旧 1,603 条
在工作区引擎上仍 100%；历史 cases 字节冻结；SHA 链基本完整；未 push/发布。

**工作区现状**：HEAD `dcb31f1`，75 个未提交条目 = 73 个真实 WIP（上一轮的
W1–W6 实现，注册 508 函数，212 个测试块）+ `.qoder/`（CLI 会话状态，**永不入库**）
+ 本计划文档。注意：工作区 `w1.json` 已比 HEAD 多 15 条 T.TEST 补键
（w1ttest/w1ttest2 探针，1,681→1,696），故 HEAD 语料 9,303 条、工作区 9,318 条，
两个数字都对；旧 11 个文件仍字节冻结（1,603 条）。逐批实测：

| 批 | 结果 | 问题 |
| --- | --- | --- |
| 旧 11 文件 / dynamic / m11 / w2 / w5 | 全过 | — |
| w1（1,696） | **segfault** | `w1-w1-areas-010` `=AREAS(A1:XFD1048576)` 物化 172 亿格；`=AREAS(1:1)` 也错 |
| w3（2,614） | 2,224/2,614 | 390 条：ACOS/ASIN/ATAN/ATAN2/ACOT/ERF/ERFC/BESSEL*/IMLOG10/AGGREGATE 等数值族算错 |
| w4（1,261） | **SIGABRT** | `w4-w4-isoweeknum-015` `=ISOWEEKNUM(A1)` 空输入 panic |
| w6（769） | 718/769 | 51 条：CHIINV 等逆分布尾部错（恒 2 倍）、FILTERXML 12、IMAGE/STOCKHISTORY 桩与键不符 |
| 单测 | **SIGABRT** | `w5_test.mbt:141` CHOOSECOLS/CHOOSEROWS 负索引 |
| 零 IO 守卫 | **违反** | `src/engine/w1_test.mbt:51,56,432-434` 用 println |
| HEAD bench | **崩溃** | w6.json 的 `#BLOCKED!`/`#GETTING_DATA` 错误名只在未提交工作区里支持 |

**纪律问题**：①TINV 被错误移出分母（审计实机 `=TINV(0.5,10)`=0.699812，确已注册；
18 条键被弃）；②3 条瞬态键混入分母（stockhistory-001 `#GETTING_DATA`、image-001/002
`#BLOCKED!`）；③ADR 0012 降级论证薄（WEBSERVICE/GETPIVOTDATA 本可注入；
CALL/REGISTER.ID/CUBEMEMBERPROPERTY 离线行为无键支撑）；④账目卫生若干（见 prompt R3）。

**未做**：M10 收口（逐函数≥15 复核、矩阵、文档同步）；5 条历史 refs 排除项回收；
M13 全部（仅有 date1904 网格字段）；M14 全部。

## 2. 顺序

```
R0 保全 WIP → R1 门禁绿 → R2 归因修 w3/w6 → R3 证据卫生（含 TINV 回归）
→ R4 降级复审 → R5 refs 回收 → R6 M10 收口 → R7 M13 → R8 M14
```

每个 R 是一个检查点：门禁绿 + 全量 bench 100% + 文档同步 + 小 commit。

## 3. 与上一版的关键差异

- **保全优先**：73 个未提交文件是真实工作，先做保全提交再修复，严禁 reset/clean/丢弃。
- **bench 必须带内存护栏**（`ulimit -v`）跑——上一轮全量跑分曾失控吃 14.9GB。
- **降级政策收紧**：WEBSERVICE/GETPIVOTDATA 默认改宿主注入实现；其余降级项必须
  补「实机探针 + 稳定离线行为答案键 + 逐项论证」证据包；桩行为必须与探针一致。
- **数值函数规则**：特殊函数用带误差界的级数/连分式/求根，相对差 ≤1e-14；
  逆分布先探针裁定尾部约定再实现。禁止低阶多项式凑数。
- **引用消费规则**：任何新函数不得物化整列/整行/全网格引用，用维度元数据。

## 4. 交付物

门禁绿、全量语料 100%（分母含 TINV、去瞬态、加 refs 回收）、矩阵无未实现
（除证据包齐全的降级项）、M13/M14 收口、全部公开文档数字同步、审计发现×修复
commit 对照表、执行日志续写。不 push、不发布。

---

# 第二部分：执行 Prompt（以下整段复制给新会话）

你是 MoonCalc 的修复与收口工程师。上一轮执行完成了 M12/M11/M10 答案键采集，但
W1–W6 引擎实现是半成品、门禁红、有若干纪律问题。你的任务：**按 R0→R8 顺序修复并
收口附录 C 全部缺口**。连续推进，除硬停止外不要停下来要确认；每个 R 收口即小
commit。本 prompt 的审计数字已实测，可直接引用，但修复后必须自己重跑验证。

## 0. 环境与事实（2026-11-24 实测）

- 仓库 `/home/buguoshixc/mooncalc`，main @ `dcb31f1`，**73 个未提交文件是上一轮
  真实 WIP，严禁 reset/clean/checkout 丢弃**。
- 工具链：`export PATH="$HOME/.moon/bin:$PATH"`（moon 0.1.20261104）。
- **钉死标准已重钉为 Excel 2024 / 2611 / Build 20625 / 16.0.20625.20108 zh-CN**
  （ADR 0010，用户裁定；旧 1,603 条保留 2610 指纹冻结）。再漂移→硬停止。
- Windows 互操作：`/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe`
  （不在 PATH）。COM 单实例纪律：一次一个 Excel，finally Quit+还原注册表。
- 门禁：`bash scripts/check.sh`（双目标构建 + moon test + 零 IO grep 守卫：
  `src/ web/ facade.mbt` 禁 `@fs|@sys|println|extern "C"`）。
- 跑分（**必须带护栏**，上一轮曾内存失控）：
  ```bash
  exe=$(find _build/native/debug/build -path "*/cmd/main/main.exe" | head -1)
  (ulimit -v 4000000; timeout 300 "$exe" bench --corpus corpus/cases \
    --report _build/check.json --fail-under 1.0)
  ```
  入库报告 `corpus/reports/real.json` 只在检查点收口时更新。
  `scripts/run-bench.sh` 可代劳构建+定位 exe，但**不带内存护栏**——全量跑必须用
  上面的 ulimit 形式；单批隔离可用 `--corpus <单批目录>` 或 `--filter <tag>`。
- 生成设施：`corpus/excel/run_batch.ps1`（VBA 批驱动，-Batch/-WorkDir，AccessVBOM
  临时置 1 finally 还原）；`corpus/excel/generate_corpus.bas` 有
  `GenerateCorpusBatch(name)` 参数化入口（**禁用 GenerateCorpus 全量入口**）。
  探针运行器三代：`run_probes.ps1`(v3 单表)、`run_probes2.ps1`(v4 逐例新簿)、
  `run_probes3.ps1`(v5 第八列 JSON：表序/宿主表/名称/Date1904/R1C1/外部工作簿)。
  运行命令模式（SpecPath/OutPath 用 Windows 路径，工作目录 `/mnt/c/mooncalc_work*`）：
  ```bash
  PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
  "$PS" -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes3.ps1 \
    -SpecPath 'C:\mooncalc_workX\<b>.tsv' -OutPath 'C:\mooncalc_workX\<b>.results.json'
  ```
  转换器（均在 `corpus/probes/`）：`wave_to_corpus.py`（w 批）、
  `dynamic_to_corpus.py`、`m11_to_corpus.py`、`arrays_to_corpus.py`、
  `sequence_to_corpus.py`（只读 results 转 schema，不算期望）。
  spec 生成器先例：`corpus/probes/gen_w1.py`…`gen_w6.py`。
- schema：`corpus/schema.md`；spec TSV 5+2 列（id formula grid now tags [iter]
  [names]）；探针 TSV 7 列（id anchor mode rows cols formula setup）+ v5 第八列 JSON。
- 引擎地图：`src/syntax/`（lexer/parser/ast/references）、`src/engine/`
  （eval/registry/fn_w1…fn_w6/fn_lambda/fn_dynamic/coerce/criteria/incremental/
  iterative/explain/serial_date/text_format）、`src/codec/`、`src/value/`、
  `facade.mbt`、`cmd/main/`、`web/`。数值族实现位置：`fn_w3.mbt`（w3_atan 等
  手写级数在 292 行起）、`fn_w4.mbt:645` fn_isoweeknum、`fn_w6.mbt:652` fn_chiinv、
  降级桩 `fn_w6.mbt:2402-2440`。
- 文档：ADR 0009（终点）/0010（重钉）/0011（随机性质桶）/0012（降级）；
  `docs/function-catalog.md` + `corpus/spec/catalog.tsv`（520 候选目录）；
  执行日志 `docs/execution-log-m10-m14.md`（**续写，不重写历史**）。

## 1. 铁律

1. 真实 Excel 唯一裁判；答案键期望必须实机生成，不得手写（单测期望可手写）。
2. 探针先行：未知语义先探针裁定再实现。
3. 分母纪律：失败逐条归因修复；排除仅限 Excel 拒录/经证实的非稳态，逐条写原因。
4. 历史冻结：旧 11 个 cases 文件字节不动；新批新文件。旧 1,603 条必须保持 100%。
5. 零 IO 内核；`recalc` 旧契约不破坏；新能力走可选字段/侧契约，codec/CLI/wasm 同步。
6. 与 Excel 一致优先，不新增有意分歧。
7. 检查点 commit 前必须：check.sh 绿 + 带护栏全量 bench 100%。**红着不准 commit
   检查点**（R0 保全提交除外，须显式标 wip）。
8. 不 push、不 publish、不动 CI、不 amend/force。
9. 每批生成核对 meta 指纹 = Build 20625；COM 单实例。
10. 新函数不得物化整列/整行/全网格引用；空/错误输入不得 panic。

## 2. R0 保全与基线

- 先把本计划文档单独提交：`docs: add appendix C remediation plan (audit baseline)`。
- `git status` 清点；`git add` 全部 73 个 WIP 文件（含 untracked 的
  fn_w*.mbt/测试/探针结果/w1 补键与 arity.tsv），**显式排除 `.qoder/`**
  （CLI 会话状态，不入库；可顺手加进 .gitignore）。提交
  `wip: preserve M10 W1-W6 implementation (gate red)`。
  这是保全提交不是检查点，日志注明。严禁 reset/clean/checkout 丢弃任何 WIP。
- 续写执行日志新会话节。带护栏跑全量 bench 确认审计基线（应在 areas-010 崩溃/
  内存受限失败）；逐批隔离跑（单批目录 + ulimit）记录起点：w2/w5/dynamic/m11/旧批
  全过，w1/w4 崩溃，w3 390 失败，w6 51 失败。

## 3. R1 门禁绿（修崩溃与守卫）

- **AREAS**（fn_w1.mbt）：`w1-w1-areas-010` `=AREAS(A1:XFD1048576)` segfault、
  `areas-009` `=AREAS(1:1)` 错值。改为按引用维度/used-range 元数据计数，禁止物化。
  **排查全部 W1–W6 新函数的同类模式**（凡展开区域处），加全网格/整行回归单测。
- **ISOWEEKNUM**（fn_w4.mbt:645）：`w4-w4-isoweeknum-015` 空输入（serial 0）
  SIGABRT，Excel 期望 52。修 serial_date 对 0/负值/边界的换算，加回归。
- **w5_test.mbt:141** CHOOSECOLS/CHOOSEROWS 负索引 SIGABRT：修引擎 panic，保留测试。
- **零 IO**：删 `src/engine/w1_test.mbt:51,56,432-434` 的 println（改 assert）。
- **错误名**：确认 `#BLOCKED!`/`#GETTING_DATA` 已在 value/codec 支持（工作区已有）。
- 收口：check.sh 全绿（双目标 + 全部单测 + 守卫）；带护栏全量 bench 不再崩溃
  （允许仍有 w3/w6 失败，R2 修）；commit。

## 4. R2 归因修复 w3/w6（441 条失败）

- 重跑逐批报告，按函数聚类逐条归因（审计聚类：w3 = aggregate/atan2/erf/acot/
  erfc/erfc.precise/atan/besseli/besselj/bessely/besselk/imlog10/acos/asin/
  erf.precise 等；w6 = filterxml/chiinv/poisson/ztest/norm.inv/normsinv/chitest/
  ftest/image/critbinom/dget/finv/gammadist/gammainv/loginv 等）。
- **数值族规则**：ACOS/ASIN/ATAN/ATAN2/ACOT/ERF/ERFC/BESSEL* 等用带误差界的
  级数/连分式/参数约化实现，目标与 Excel 相对差 ≤1e-14（excel-precision 桶）；
  禁止低阶多项式凑数（现状 `ACOS(0.5)`=1.0215，正确 1.0472）。AGGREGATE 按探针
  裁定选项语义。
- **逆分布规则**：先探针裁定尾部约定（CHIINV=右尾逆，现状恒 2 倍是左尾/右尾搞反；
  FINV/LOGINV/GAMMAINV/NORM.INV/NORMSINV/CRITBINOM 同查），在正确 CDF 上用
  稳健求根（二分/牛顿+护栏）实现，逐键验证。
- **FILTERXML** 12 条：按键归因 XPath/属性/命名空间边界，修本地 XML 实现。
- **IMAGE/STOCKHISTORY 桩**：与 R3/R4 联动——瞬态键移出后，桩必须匹配探针裁定
  的稳定离线行为（含参数校验分支），不得恒 #VALUE!。
- 收口：w3 2,614/2,614、w6 769/769（瞬态键移出后按新分母）、全量带护栏 100%、
  check.sh 绿、新增回归单测、commit。

## 5. R3 证据卫生（审计清单逐条销账）

1. **TINV 回归分母**：审计实机 `=TINV(0.5,10)`=0.699812（与 T.INV.2T 同值），
   确已注册。上一轮用 `=TINV`（无括号，非函数调用）判未注册是方法错误。
   写 ≥15 条新探针（正常/边界/错误/强制转换）实机生成答案键（新文件
   `tinv.json` 或并入 w6 新批，不改历史 w6.json），注册 fn_tinv，catalog 改
   注册 509/未注册 11/分母 440，function-catalog.md 与 PROVENANCE 同步。
2. **3 条瞬态键移出分母**：w6-stockhistory-001（#GETTING_DATA）、w6-image-001/002
   （#BLOCKED!）→ 新批文件里剔除并记 skipped 原因（非稳态/环境依赖）；历史
   w6.json 冻结不动，用新文件承载修正（或按既有 topup 先例整体重生成 w6 并
   同步 PROVENANCE SHA，二选一，日志写明）。
3. **w2-phonetic-015** 同时在 skipped 与答案键：核实际生成结果，账目改平。
4. **w3-randbetween-022**「unexplained sample」：重探针裁定随机性归属，改明确原因。
5. **dynamic 5 条**（so009/un007/un008/un011/un013）「Formula2 原样返回输入」：
   这是采集缺陷不是非稳态——修运行器/探针写法后重跑，能收则收，不能收写明真因。
6. **ro015/co014** 声称延期 W5 未落实：补 TRANSPOSE 隐式交集/普通模式探针与键。
7. **run_probes3.ps1 SHA stale**（同 v5 标签两份字节）：当前字节重新登记 SHA，
   版本号进位（v5.1），M11 节注明历史批由旧字节生成、不可从磁盘复核的原因。
8. **w6 原始 #ERRCODE-…**：PROVENANCE 披露原始码与归一规则（wave_to_corpus.py）。
9. **transpose_normal.results.json** 未登记：登记或说明用途。
10. **catalog.tsv** FILTERXML/ENCODEURL/HYPERLINK 标签改 implemented。
- 收口：全量 100%（新分母）、PROVENANCE 全部 SHA 实测匹配、commit。

## 6. R4 降级复审（ADR 0012 重写）

- **WEBSERVICE、GETPIVOTDATA 默认改实现**（宿主注入侧契约，零 IO）：
  - WEBSERVICE：注入 URL→响应文本映射；无注入时行为按实机离线探针（稳定错误值）
    复刻并出答案键；注入路径用单测+契约 ADR 验证（注入语义不伪造 Excel 键）。
  - GETPIVOTDATA：注入透视缓存（源数据+字段定义），聚合语义纯计算；先探针裁定
    字段/项匹配与错误行为。若探针证明语义必须依赖活透视状态无法确定性注入，
    允许改降级，但必须附探针证据与尝试记录。
- **其余 12 项降级证据包**（CUBE* 7 项含 CUBEMEMBERPROPERTY、RTD、IMAGE、
  STOCKHISTORY、CALL、REGISTER.ID）：逐项 ①实机探针代表性合法参数的真实行为
  （3 次稳定性）②稳定离线行为的答案键（CALL/REGISTER.ID/CUBEMEMBERPROPERTY
  现状 #NAME? 是推断，必须实测纠正）③引擎桩与探针一致④ADR 逐项论证「为何注入
  不在本里程碑」+ 未来注入路径。IMAGE/STOCKHISTORY 的瞬态行为按 R3 规则处理。
- 降级项豁免 ≥15 条，但每项 ≥1 条稳定行为键 + 证据包。
- 收口：ADR 0012 重写、catalog 分类一致、全量 100%、commit。

## 7. R5 历史 refs 排除项回收

- 5 条：refs-missheet-006/007、refs-probe-003/004/006（INDIRECT/SUMSQ/COUNTBLANK
  现已实现）。逐条在 2611 重探针：稳定的收入**新文件**（refs.json 冻结）；
  refs-probe-004 若证实非稳态保留排除并写原因。同步 PROVENANCE 与分母。commit。

## 8. R6 M10 收口

- 逐函数 ≥15 条复核（440 分母，降级项按 R4 豁免）：用脚本按 tags 统计，缺口补足
  （贴线函数 t.test/midb/erf.precise/rank 重点核）。
- catalog × registry × support-matrix 三方一致：509 注册 = 已实现 + 降级；
  矩阵无「未实现」（降级项显式标注）。
- 文档同步：README/申报书（§2/§5 数字、附录 A 加 M10 达成、附录 C 改收口表）/
  support-matrix/semantics/conformance-kit/PROVENANCE 汇总。
- 收口：全量 100% + check.sh 绿 + 两个 demo（xlsx 65、array 56+）+ smoke 39 +
  commit。

## 9. R7 M13 计算模式与边界

- **1904**：run_probes3 第八列已支持 Date1904；生成 ≥30 条 1904 批（DATE/序列换算/
  TEXT/YEAR 族边界，含 1900 闰年 bug 与 1904 差异），引擎 date1904 字段逐键对照。
- **locale（钉死 zh-CN）**：TEXT 格式码（货币/日期/累计时长）、NUMBERVALUE 分隔符、
  DATEVALUE 解析深挖，探针先行 + 答案键；其他 locale 书面说明不属钉死标准。
- **非 BMP 大小写**：UPPER/LOWER/PROPER 代理对/emoji 探针，按实机修引擎 + 键。
- **迭代×易失**：NOW/TODAY/RAND 在迭代下的交互键（随机走 ADR 0011 性质桶）。
- 收口：新批全过 + semantics.md 披露剩余差异（对钉死标准应为零）+ commit。

## 10. R8 M14 全量复核与最终收口

- 审计清单：目录×矩阵×semantics 逐项无未实现（除证据包降级）；每函数键数达标；
  全部排除项有原因；全部 SHA 实测匹配；版本指纹统一。
- 全量重跑：check.sh、带护栏全量 bench --fail-under 1.0、两 demo、smoke、perf
  sanity、增量等价 fuzz（含 3D/名称/外部键/R1C1 形态）。
- 文档总同步（§8 清单 + ADR 0009 里程碑状态 + 申报书附录 D 数字）。
- 最终报告（执行日志尾部）：最终函数数/答案键总数/通过率/各桶计数/降级清单/
  **审计发现×修复 commit 对照表**（本 prompt R1–R5 每条对应哪个 commit）。
- 可选加分：examples/compare 适配器扩数组通道重跑 mbtexcel 对照（标注覆盖范围）。
- 收口 commit。不 push。

## 11. 硬停止（仅这些情况找用户）

1. Excel 指纹 ≠ Build 20625。2. 需要 push/发布/改 CI。3. 需要破坏历史文件/旧契约。
4. 默认决策未覆盖且无法用「与 Excel 一致」裁定的产品级歧义。5. COM 环境失效。

## 12. 开工

1. 先单独提交本计划文档（docs commit）→ `git status` 清点 → R0 保全提交
   （排除 `.qoder/`）。
2. 读 ADR 0009/0010/0011/0012、corpus/schema.md、PROVENANCE、本 prompt 审计基线。
3. 带护栏逐批 bench 确认起点 → 按 R1→R8 执行到收口。每个 R 收口：门禁绿 +
   全量 100% + 文档同步 + 小 commit + 日志记一笔。