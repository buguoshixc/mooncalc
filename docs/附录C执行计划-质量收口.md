# 附录 C 执行计划 · 质量收口版（2026-11-26 独立评审基线）

> 本文档承接 [附录C执行计划-修复与收口.md](附录C执行计划-修复与收口.md)。上一轮完成了
> R0–R8 与 M15–M34，但独立评审（主会话实跑 + 两个全新上下文子代理）发现**分母掺水**与
> 若干证据/披露缺口。用户裁定：**不计成本，质量优先**。本版以评审实测为基线，先补语义、
> 再正账目、最后独立复审。第一部分给决策者；第二部分整段复制给新会话执行。
> 文中所有数字、路径、行号均经评审实测核对。

---

# 第一部分：执行计划

## 1. 评审基线（已实测，非转述）

**真实能力已验证（不动）**：门禁 336/336（native + wasm-gc + 零 IO 守卫）；带护栏全量
bench 13,812/13,812；xlsx-demo 65/65、array-demo 56/56、smoke 39、perf 全 OK；
audit-corpus.py 267 个 SHA / 90 个 meta 指纹匹配；旧 11 个历史 cases 字节冻结；
矩阵可复现（510 注册＝498 实现＋12 降级，catalog×registry×matrix 精确相等）；
每函数 ≥15 条标签键达标且标签与公式对应；32 个转换器均只复制实机期望值；
数值函数为真实级数/连分式；Bessel 核函数已于 2026-12-09 按公开公式（DLMF / A&S）净室重写，
Excel legacy 近似误差改由 ADR 0026 的 `bessel-legacy-approximation` 桶披露；
逆分布尾部约定正确；12 项降级各有三次稳定探针 + 离线键 + 论证；WEBSERVICE/GETPIVOTDATA
为真实宿主注入；非测试代码无硬编码答案、无用例 id 特判。

**评审发现（本计划的修复对象）**：

| # | 严重度 | 发现 | 证据位置 |
| --- | --- | --- | --- |
| F1 | 高 | M34 转换器硬编码排除 26 条实机可算的稳定键：5 条递归（COUNTX(1000/1024/1025/2000/5000)，实机均返回原值）＋20 条 MAP 混合形状＋1 条（review-007）引擎其实能过。评审还原后实测 **25 失败 / 1 通过**。宣称 100% 虚高，诚实分母 13,838、通过率 ≈99.82% | `corpus/probes/m34_to_corpus.py:10-25`；`src/engine/fn_lambda.mbt:61`（512 护栏）；`m34_*.skipped.txt` |
| F2 | 中 | PROVENANCE M10 汇总表过期：w1 SHA 记 `d5281e5e…` 实为 `5dbc10f8…`；w3 记 `c0dae33a…` 实为 `3c2fc146…`；w6 行仍写 769 条（现 766）且 SHA 过期。w1ttest/w1ttest2 探针（支撑 w1 的 15 条 T.TEST 键）零登记。`audit-corpus.py:79` 正则只查全 64 位表格行，漏掉截断 SHA 汇总表，造成"SHA 全匹配"假绿 | `corpus/cases/PROVENANCE.md:328-335`；`scripts/audit-corpus.py:79`；`corpus/probes/w1ttest*` |
| F3 | 中 | m16-review-016（`=SUM(XFC1)` CSE，实机 3×2 全 0）被以"超出工作表最大列"排除——实际选区 XFC1:XFD3 **在** 16384 列边界内，是引擎 CSE 边界检查缺陷，不是拒录 | `corpus/probes/m16_to_corpus.py` EXCLUDED；`src/engine/eval.mbt:2347/2425/2549`；`m16_array_review.results.json` |
| F4 | 低 | financial-solver-tolerance 新桶无专门 ADR（随机桶有 0011、复数桶有 0013，唯独它只在 semantics.md 写了理由）。范围已卡死（7 财务标签、绝对 ≤1e-8），未被滥用 | `src/codec/bench.mbt:62-76,276`；`docs/semantics.md:380-383` |
| F5 | 低 | 披露措辞失实：semantics.md 称 MAP 混合形状"不冒充稳定语义"——实为**确定性**形状索引规则，是实现缺口不是非稳态；递归披露只说"512 层保护"，未说明实机 ≥5000 层可算（日志"约 1,000 层爆栈"与 COUNTX(5000)=5000 探针矛盾） | `docs/semantics.md:174-178`；`docs/execution-log-m10-m14.md:546-550` |
| F6 | 低 | 账目混排：申报书附录 C 表头"截至 2026-11-25"但行内是 M33 后的 510/498；ADR 0009 M10 行 509/497 与当前 510/498 混排；执行日志 M34 把 26 误写 21（200+28+21=249≠254）；`randomize_w3.py` randbetween-022 排除原因仍写"unexplained sample"（实际已由 w3-random-reclaimed 3 条性质键收口） | `项目申报书.md:119-130`；`docs/adr/0009-…:58`；`corpus/probes/randomize_w3.py` |
| F7 | 低 | logic.skipped.txt 的 ifs-0005/0015 只有 id 无原因（历史冻结批，semantics.md 提示为奇数参数 IFS 拒录，需核实补注） | `corpus/cases/logic.skipped.txt:1-2` |
| F8 | 过程 | R2–R5 曾打包进一个 wip 提交（日志已自认，历史不追溯）。本轮起每个检查点必须独立绿提交 | `docs/execution-log-m10-m14.md:270-283` |

**合法排除（不动，仅纳入守卫分类）**：host_to_corpus 3 条网络瞬态（ho-image-001/002、
ho-stock-001，有稳定离线键替代）；randomize_w3 的 w3-w3-rand-013（随机分支非稳态）；
各批 excel-rejected（HRESULT 0x800A03EC / 参数太少）；m11 越界 R1C1 拒录等。

## 2. 顺序与理由

```
Q0 守卫基建 → Q1 MAP 形状语义 → Q2 递归边界 → Q3 CSE 边界＋排除卫生
→ Q4 证据账目＋ADR＋文档 → Q5 全量复核＋独立对抗复审
```

- **Q0 先行**：先立"反掺水"守卫（排除审计脚本 + audit-corpus 扩展），后续每一步都在
  守卫下跑，杜绝再犯。
- **Q1/Q2 是真实语义缺口**（25 条失败的根因），探针量大、实现难度高，放在账目修复前，
  因为它们的探针结论会改写 semantics/矩阵/日志措辞。
- **Q3 收口所有排除项**：逐条分类，非法的修复收回，合法的补证据引用。
- **Q4 正账**：SHA/登记/ADR/文档数字一次同步到诚实分母。
- **Q5 独立复审**：全新上下文对抗评审（还原排除复跑 + 证据抽查），执行者不得自评。

## 3. 关键设计决策（默认值，执行者按默认执行并记录）

| # | 决策 | 默认方案 |
| --- | --- | --- |
| D1 | MAP 混合形状规则 | 探针裁定通用规则，**禁止逐键凑数**。现有证据假设：结果形状 = 各实参 max(rows)×max(cols)；每个实参按行主序扁平化，以结果格扁平索引 (r×结果cols+c) 取值，越界 → `#N/A`；1×1 不广播。用系统性形状矩阵（≥120 条新探针）+ 确定性随机形状差分（≥200 条）验证假设并裁定标量/引用/三实参/空数组边界；规则从一半探针推导、另一半留出验证，再实现 |
| D2 | 递归边界 | 实机已确认 ≥5000 层。二分探针裁定真实边界与错误类型（8k/16k/32k/64k/100k…，每点 3 次稳定性，多种 lambda 体：计数/累加器/LET 包裹/互递归）。默认实现：**显式堆栈（trampoline）LAMBDA 求值**，native 与 wasm-gc 双目标都不依赖原生调用栈，护栏设在探针裁定的实机边界上（含错误类型），环检测不受影响。若探针证明边界环境依赖/非确定：新 ADR 书面降级 + semantics 按 SEQUENCE 护栏措辞披露差异窗口，护栏 ≥ 实测稳定上界。5 条已排除键必须全过 |
| D3 | 排除纪律 | 转换器只允许跳过 `entered=None`（Excel 拒录）或**有证据引用的**非稳态；禁止硬编码可算键。新建 `scripts/audit-exclusions.py`：全量扫描 skipped.txt 与转换器 EXCLUDED，按关键词/证据分类，引擎限制类（guard/engine/contract/indexing/引擎/保护/契约）一律红旗；无原因、id 重复入键、EXCLUDED 与 skipped 不一致均报错。检查点必须绿 |
| D4 | CSE 边界 | XFC1:XFD3 合法。修 eval.mbt 边界检查（先探针复核 XFD 锚点/最大行边缘/越界拒录的真实行为），收回 m16-review-016，新增边缘探针批 ≥10 条 |
| D5 | 历史冻结 | **所有现存 corpus/cases/*.json 字节不动**（含 m34/m16 现批）。修正走新文件：`m34_reclaimed.json`（26 条）、`m16_reclaimed.json`（1 条）、新探针批新文件。转换器加 reclaim 入口或新脚本，不得覆盖旧文件 |
| D6 | 财务容差桶 | 新立 ADR 0014：论证 Excel 迭代求解器容差、7 标签白名单、绝对 ≤1e-8、探针证据与桶边界测试 |
| D7 | 独立复审 | Q5 派全新上下文对抗子代理（或留待用户开独立评审会话）：还原全部排除复跑、抽查证据链、核对守卫脚本本身。执行者准备证据包，不得自评分 |

## 4. 质量门（每个检查点收口必过）

1. `bash scripts/check.sh` 全绿（双目标 + 全部单测 + 零 IO 守卫；单测数量只增不减）。
2. 带护栏全量 bench 100%（**诚实分母**，含全部收回键与新批）：
   `(ulimit -v 4000000; timeout 600 "$exe" bench --corpus corpus/cases --report _build/q.json --fail-under 1.0)`。
3. `python3 scripts/audit-corpus.py` 零错误（含扩展后的汇总表校验）。
4. `python3 scripts/audit-exclusions.py` 零红旗。
5. `python3 scripts/generate_support_matrix.py` 复跑无 diff（NOTES 随语义更新）。
6. 文档同步（§9 清单）+ PROVENANCE 新批登记 + 执行日志记一笔 + 独立绿 commit。

终验另加：两 demo、smoke、perf、增量等价 fuzz 全量重跑；独立对抗复审报告。

## 5. 规模与风险（诚实口径）

- 新探针约 400–600 条（MAP 矩阵 + 随机差分、递归二分 ×3 稳定性 ×多体、CSE 边缘），
  COM 分钟级/批，瓶颈在 MAP 通用规则推导与堆栈求值实现。
- 最大风险：①wasm-gc 深递归栈限制——堆栈求值必须目标无关，双目标单测验证；
  ②MAP 规则假设被探针证伪——按实机重推，不得削足适履；③递归边界非确定——走 D2
  降级通道，严禁静默排除；④Excel 自动更新漂移——硬停止。
- 不计成本的含义：探针宁多勿少、稳定性 3 次起步、留出验证集、独立复审不可省。

## 6. 交付物

1. 诚实分母 100%：26+1 条收回键全过，新批全过，无任何引擎限制类排除。
2. MAP 混合形状与递归边界的探针裁定通用语义 + 双目标回归单测。
3. 守卫脚本（audit-exclusions.py + audit-corpus.py 扩展）入库并绿。
4. ADR 0014（财务桶）；如 D2 降级则另有递归 ADR。
5. PROVENANCE 汇总表修正、w1ttest 登记、新批 SHA/指纹完整。
6. 全部公开文档同步到诚实分母；semantics MAP/递归措辞按探针重写。
7. 执行日志续写 + 更正记录（26≠21、"约 1000 层"证伪）+ 发现×commit 对照表。
8. 独立对抗复审报告（Q5）。不 push、不发布。

---

# 第二部分：执行 Prompt（以下整段复制给执行者）

你是 MoonCalc 的质量收口工程师。上一轮完成了附录 C 的 R0–R8 与 M15–M34，但独立评审
发现**分母掺水**（26 条实机可算的稳定键被转换器硬编码排除，其中 25 条引擎真算错）与
若干证据/披露缺口。用户裁定：**不计成本，质量优先**。你的任务：按 Q0→Q5 顺序修复全部
发现，达成诚实分母的 100%。连续推进，除硬停止外不要停下来要确认；每个 Q 收口即独立绿
commit。本 prompt 的评审数字已实测，可直接引用，但修复后必须自己重跑验证。

## 0. 环境与已验证事实（2026-11-26 评审实测）

- 仓库 `/home/buguoshixc/mooncalc`，main @ `827589f`（工作区干净，领先 origin 42 个
  提交，**不 push**）。WSL2 Linux。
- 工具链：`export PATH="$HOME/.moon/bin:$PATH"`（moon 0.1.20261104）。
- 钉死标准：**Excel 2024 / 2611 / Build 20625 / 16.0.20625.20108 zh-CN**（ADR 0010）。
  再漂移 → 硬停止。Windows 互操作：
  `/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe`（不在 PATH）。
  COM 单实例纪律：一次一个 Excel，finally Quit + 还原注册表。
- 门禁：`bash scripts/check.sh`（当前 336/336，双目标 + 零 IO 守卫：`src/ web/ facade.mbt`
  禁 `@fs|@sys|println|extern "C"`）。
- 跑分（**必须带护栏**）：
  ```bash
  exe=$(find _build/native/debug/build -path "*/cmd/main/main.exe" | head -1)
  (ulimit -v 4000000; timeout 600 "$exe" bench --corpus corpus/cases \
    --report _build/q.json --fail-under 1.0)
  ```
  入库报告 `corpus/reports/real.json` 只在检查点收口时更新。当前 13,812/13,812，
  桶：match 12,872 + excel-precision 849 + financial-solver-tolerance 48 +
  random-property 38 + clock-tolerance 3 + surrogate-representation 1 + complex-precision 1。
- 探针运行器：`corpus/probes/run_probes3.ps1`（v5.1，第八列 JSON 支持表序/名称/
  Date1904/R1C1/外部簿）。TSV 7+1 列：`id anchor mode rows cols formula setup [options]`；
  mode = normal|dynamic|cse。运行命令（SpecPath/OutPath 用 Windows 路径）：
  ```bash
  PS=/mnt/c/Windows/System32/WindowsPowerShell/v1.0/powershell.exe
  mkdir -p /mnt/c/mooncalc_work_q1
  cp corpus/probes/<batch>.tsv /mnt/c/mooncalc_work_q1/
  "$PS" -NoProfile -ExecutionPolicy Bypass -File corpus/probes/run_probes3.ps1 \
    -SpecPath 'C:\mooncalc_work_q1\<batch>.tsv' \
    -OutPath 'C:\mooncalc_work_q1\<batch>.results.json'
  cp /mnt/c/mooncalc_work_q1/<batch>.results.json* corpus/probes/
  ```
  输出 results JSON + `.meta.json` 指纹 sidecar。每批核对 Build 20625。
- 转换器先例：`corpus/probes/m34_to_corpus.py`（含 setup/options/names/array 完整解析，
  可复用其函数）；`wave_to_corpus.py`、`m16_to_corpus.py` 等。**只复制实机期望值**。
- 引擎地图：`src/engine/fn_lambda.mbt`（LAMBDA/LET/MAP/REDUCE/SCAN，512 护栏在 :61）、
  `src/engine/eval.mbt`（CSE 边界检查 :2347/:2425/:2549，materialize_range :289）、
  `src/engine/fn_w5.mbt`、`src/codec/bench.mbt`（桶判定 :58-76/:276/:400）、
  `src/codec/codec.mbt`（宿主注入 :301-319）、`facade.mbt`、`cmd/main/`。
- 审计：`scripts/audit-corpus.py`（SHA 正则在 :79，只匹配全 64 位表格行）；
  `scripts/generate_support_matrix.py`（内置三方一致 + ≥15 断言，NOTES 字典含
  MAP/LAMBDA 措辞需随语义更新）；`scripts/finalize_catalog.py`。
- 文档：ADR 0009/0010/0011/0012/0013；`docs/semantics.md`（MAP/递归披露 :174-178，
  SEQUENCE 护栏披露先例 :358，财务桶 :380-383）；`docs/support-matrix.md`；
  `corpus/cases/PROVENANCE.md`（M10 汇总表 :328-335）；执行日志
  `docs/execution-log-m10-m14.md`（**续写 + 更正记录，不重写历史**）。

## 1. 铁律（违反任何一条即返工）

1. 真实 Excel 唯一裁判：答案键期望必须实机生成，不得手写（单测期望可手写）。
2. 探针先行：未知语义先探针裁定再实现；通用规则须有留出验证集，禁止逐键凑数。
3. **分母纪律（本轮核心）**：排除仅限 Excel 拒录（entered=None）或有证据引用的非稳态。
   引擎做不到（递归护栏、索引缺陷、契约限制）**不是排除理由**——修引擎，修不了走
   ADR 书面降级并公开披露。转换器禁止硬编码可算键的 EXCLUDED。
4. 历史冻结：**所有现存 corpus/cases/*.json 字节不动**；修正走新文件。旧 336 项单测
   保持全过，数量只增不减。`recalc` 旧契约不破坏。
5. 零 IO 内核；守卫绿。
6. 与 Excel 一致优先，不新增有意分歧；任何资源护栏必须新 ADR + semantics 按 SEQUENCE
   措辞披露（"这是引擎限制，不是 Excel 行为"）。
7. 检查点 commit 前必须：check.sh 绿 + 带护栏全量 bench 100%（诚实分母）+
   audit-corpus.py 零错误 + audit-exclusions.py 零红旗。**红着不准 commit**。
8. 不 push、不 publish、不动 CI、不 amend/force、不动 git config。
9. 每批生成核对 meta 指纹 = Build 20625 / 16.0.20625.20108；COM 单实例。
10. 新函数不得物化整列/整行/全网格；空/错误输入不得 panic；深递归不得爆栈（双目标）。

## 2. 通用工作循环

1. 写探针 TSV → COM 实跑（稳定性要求的点 3 次）→ 核对指纹 → 读结果裁定语义。
2. 转换器转 schema（新文件）→ PROVENANCE 登记（spec/results/meta/converter/cases SHA）。
3. 实现/修正引擎 + 新增双目标回归单测。
4. 带护栏全量 bench → 失败逐条归因修复重跑至 100%。
5. `bash scripts/check.sh` + 两个审计脚本 + 矩阵复跑全绿。
6. 文档同步（§9）+ 执行日志记一笔 + 独立绿 commit。

## 3. Q0：守卫基建（先做）

- 新建 `scripts/audit-exclusions.py`：
  - 扫描全部 `corpus/cases/*.skipped.txt` 与 `corpus/probes/*.py` 的 EXCLUDED 字典。
  - 分类每条原因：`excel-rejected`（HRESULT/参数太少/拒录）合法；`non-stationary`
    须附证据引用（探针文件名或环境依赖说明）合法；含 guard/engine/contract/indexing/
    引擎/保护/契约/超出 等引擎限制关键词 → **红旗**。
  - 校验：每条 skipped 有原因；转换器 EXCLUDED 与对应 skipped.txt 一致；无 id 同时
    出现在 cases 与 skipped（历史 phonetic 先例）；无原因条目（logic ifs-0005/0015）报错。
  - 输出 JSON 报告 + 非零退出码（有红旗/错误时）。
- 扩展 `scripts/audit-corpus.py`：
  - 解析 M10 式汇总行的截断 SHA（`cases \`d5281e5e…\``），按前缀匹配实际文件 SHA-256，
    不匹配报错；汇总行条数与实际 records 数比对（w6 769≠766 这类）。
  - 扫描转换器非空 EXCLUDED，交由 audit-exclusions 分类（或内置同款分类）。
- 用当前仓库跑两个脚本：应精确报出 F1/F2/F3/F6/F7 已知问题（守卫自检），记录起点。
- 收口：脚本入库 + 自检输出留证 + commit。**Q0 是守卫基建检查点，豁免"零红旗"门**
  （红旗正是待修清单，须与 F1–F7 精确对应，不多不少）；check.sh 必须绿，bench 仍
  13,812/13,812（尚未收回键）。**Q1 起零红旗门生效，不再豁免**。

## 4. Q1：MAP 混合形状通用语义（20 条失败）

- 现有证据（`m34_map_shapes.results.json` 等）：
  `MAP({1,2;3,4},{10;20;30},LAMBDA(x,y,y))` → 3×2 `[[10,#N/A],[30,#N/A],[#N/A,#N/A]]`；
  `LAMBDA(x,y,x)` → `[[1,#N/A],[3,#N/A],…]`；反向 `MAP({10;20;30},{1,2;3,4},…)` 同构。
  假设：结果形状 = max(rows)×max(cols)；实参行主序扁平化后按结果格扁平索引取值，
  越界 `#N/A`。**这是假设，必须探针裁定**。
- 新探针批 `q1_map_shapes.tsv`（≥120 条）：系统形状矩阵——1×n / n×1 / m×n 两两组合
  （含 2×3 vs 3×2、1×1 vs 任意、标量首实参、引用实参、三实参混合、空数组、错误元素、
  文本/布尔元素）；normal/dynamic/cse 三模式各覆盖代表性形状。一半用于推导规则，
  另一半留出验证。另写确定性生成器 `corpus/probes/gen_q1_map_diff.py` 产 ≥200 条
  随机形状差分（固定种子，形状/元素类型/lambda 体组合）。
- 实机跑批 → 核对指纹 → 裁定通用规则（若假设证伪，按实机重推）→ 新文件
  `q1_map_shapes.json`、`q1_map_diff.json` 入 cases。
- 修引擎 MAP（grep 定位 fn_lambda.mbt/fn_w5.mbt）：实现裁定后的通用规则；同步更新
  "后续实参须为引用"等失实契约（探针证明字面量数组可用）。
- 收回 20 条：新转换器入口（复用 m34_to_corpus.py 函数，EXCLUDED 清空）只输出这 20 条
  MAP 键到新文件 `m34_reclaimed.json`（Q2 的 6 条另入 m34_reclaimed2.json）。
- 新增双目标回归单测（形状矩阵代表例 + 留出例）；semantics.md MAP 节按裁定规则重写；
  generate_support_matrix.py NOTES 的 MAP 措辞更新。
- 收口：新批全过 + 20 条收回键全过 + 全量 100% + 质量门全绿 + commit。

## 5. Q2：递归边界（5 条失败＋1 条假排除）

- 实机已确认 COUNTX(1000/1024/1025/2000/5000) 均返回原值（`m34_map_shapes.results.json`）。
  日志"约 1,000 层爆栈"与此矛盾——以新探针为准。
- 新探针批 `q2_recursion.tsv`：
  - 二分边界：n = 8000/16000/32000/64000/100000/…，找到实机开始报错的最小 n 与错误类型；
    边界附近 ±1 精确定位。**每个点 3 次独立运行验证稳定性**。
  - 多 lambda 体：计数 `LAMBDA(n,IF(n=0,0,SELF(n-1)+1))`、累加器
    `LAMBDA(n,acc,IF(n=0,acc,SELF(n-1,acc+1)))`、LET 包裹、两名互递归——裁定边界是否
    依赖体复杂度。
  - 无基例环（`LAMBDA(n,SELF(n))`）的真实错误行为。
- 裁定后默认实现：**显式堆栈求值**（trampoline/续体栈），LAMBDA 调用不再消耗原生调用栈；
  native 与 wasm-gc 双目标验证 5000/边界深度不爆栈；护栏设在裁定的实机边界（含错误类型），
  环检测与增量/迭代契约不受影响。若边界非确定（3 次不一致或环境依赖）：新 ADR 书面降级，
  护栏 ≥ 实测稳定上界，semantics 按 SEQUENCE 措辞披露差异窗口——**但 5 条已排除键
  （≤5000）必须全过，不得再排除**。
- 收回 6 条：5 条递归 + review-007（引擎本来能过）入**新文件** `m34_reclaimed2.json`
  （Q1 的 20 条 MAP 在 `m34_reclaimed.json`，已提交文件不再改字节，新批新文件）。
  两个新文件登记 PROVENANCE（源 results SHA + 转换器 SHA + 指纹）。
- 删除 `m34_to_corpus.py:10-25` 的 EXCLUDED 硬编码（改为仅 entered=None 跳过）；
  **不重跑覆盖旧 m34 文件**（冻结），reclaim 走独立入口。
- 新增双目标深递归回归单测；semantics.md :178 与矩阵 LAMBDA NOTES 按裁定重写；
  执行日志追加更正记录（26≠21；"约 1000 层"证伪；COUNTX(5000)=5000 实机证据）。
- 收口：6 条收回键全过 + 新批全过 + 全量 100% + 质量门全绿 + commit。

## 6. Q3：CSE 边界＋排除卫生

- **m16-review-016**：`=SUM(XFC1)` CSE 锚点 XFC1（列 16383），实机 3×2 全 0，选区
  XFC1:XFD3 在边界内。先探针复核边缘行为（`q3_cse_edges.tsv` ≥10 条：XFD 锚点、
  1048576 行边缘、真越界拒录、XFC/XFD 交界 spill/CSE），再修 eval.mbt:2347/:2425/:2549
  的边界检查（核对 off-by-one 与 Grid 契约）。收回键入 `m16_reclaimed.json`；
  删 m16_to_corpus.py EXCLUDED；新批 `q3_cse_edges.json`。
- **排除卫生逐条销账**（audit-exclusions.py 驱动）：
  - randomize_w3.py randbetween-022 原因改为引用 w3-random-reclaimed 3 条性质键的
    收口事实（原样本非稳态已证实，边界已由新探针覆盖）；rand-013 补证据引用。
  - host_to_corpus 3 条瞬态：保留排除，原因补探针文件引用（合法非稳态）。
  - logic.skipped ifs-0005/0015：查原始 logic spec/探针核实拒录原因（semantics 提示
    奇数参数 IFS VBA 1004），在 skipped.txt 追加原因注记（不动 logic.json），PROVENANCE
    记一笔。
  - 其余各批 skipped 全量过一遍分类，缺证据引用的补引用。
- 收口：audit-exclusions.py 零红旗 + 收回键全过 + 全量 100% + 质量门全绿 + commit。

## 7. Q4：证据账目＋ADR＋文档

- **PROVENANCE**：M10 汇总表 w1/w3 SHA 更新为实测值、w6 行 769→766 + SHA 更新；
  登记 w1ttest/w1ttest2 的 tsv/results/meta 全部文件（SHA + 指纹 + 支撑的 15 条 T.TEST
  键说明）；新批（q1/q2/q3/reclaimed）完整登记。audit-corpus.py 扩展后零错误。
- **ADR 0014**：financial-solver-tolerance 桶——Excel 迭代求解器容差论证、7 标签白名单
  （RATE/IRR/XIRR/YIELD/ODDFYIELD/CUMIPMT/CUMPRINC）、绝对 ≤1e-8、探针证据、桶边界
  单测引用；semantics.md :380-383 与 schema 交叉链接。若 Q2 走降级通道，另立递归 ADR。
- **文档数字总同步**（诚实分母 = 13,812 + 27 收回 + 新批键数，以实跑为准）：
  README 状态行与全部数字、项目申报书（§2/§5、附录 A 里程碑、**附录 C 表头日期与
  行内数字一致**、附录 D）、ADR 0009（M10 行 509/497 加时点标注或更新为 510/498）、
  support-matrix（复跑无 diff）、semantics（MAP/递归/财务桶）、conformance-kit、
  function-catalog、PROVENANCE 汇总。历史里程碑数字保留时点标注，不与当前数字混排。
- 执行日志续写：Q0–Q4 每批数字、决策、归因、commit；更正记录独立成节。
- 收口：质量门全绿 + 文档同步 + commit。

## 8. Q5：全量复核＋独立对抗复审

- 全量重跑：check.sh、带护栏全量 bench --fail-under 1.0、两 demo（xlsx 65、array 56）、
  smoke 39、perf sanity、增量等价 fuzz（含参考形态 100 轮）。
- 守卫终验：audit-corpus.py（含汇总表）+ audit-exclusions.py 零错误零红旗；
  矩阵复跑无 diff；catalog×registry×matrix 510 名字相等；每函数 ≥15 标签键。
- **独立对抗复审（不可省，不计成本）**：派全新上下文子代理（Agent 工具），prompt 只给
  原始需求与本计划铁律，**不给执行日志自述**，要求：①把所有转换器 EXCLUDED 清空、
  全部 skipped 键还原到临时目录复跑，确认无隐藏失败；②抽查新批答案键与 results JSON
  逐条一致、meta 指纹；③抽查 MAP/递归实现非逐键凑数（留出验证集通过率）；④核对守卫
  脚本本身无漏报。子代理结论的关键证据主会话抽查后再采信。若子代理不可用，明确声明
  "未派独立复审"并留待用户开独立评审会话，**不得自称已通过独立复审**。
- 最终报告（执行日志尾部）：诚实分母总数/通过率/各桶计数、新批清单、收回键清单、
  降级清单（如有）、**评审发现 F1–F8 × 修复 commit 对照表**、独立复审结论。
- 收口 commit。不 push。

## 9. 检查点文档同步清单

`README.md`、`项目申报书.md`、`docs/support-matrix.md`、`docs/semantics.md`、
`docs/adr/0009-full-conformance-endpoint.md`、`corpus/cases/PROVENANCE.md`、
`corpus/schema.md`（若扩展）、`docs/conformance-kit.md`、`docs/function-catalog.md`、
`docs/execution-log-m10-m14.md`、`scripts/generate_support_matrix.py` NOTES。
历史 ADR 与 `docs/复审补充说明.md` 是历史文档，不改写。

## 10. 硬停止条件（仅这些情况停下来找用户）

1. Excel 指纹 ≠ Build 20625 / 16.0.20625.20108。
2. 需要 push / 发布 / 改 CI。
3. 需要破坏历史 cases 文件 / 旧契约才能推进。
4. 探针证明实机语义非确定且无法用「与 Excel 一致」裁定、默认决策未覆盖的产品级歧义。
5. COM 环境失效（Excel 未注册、互操作关闭、对话框阻塞 headless）。

除上述外：按默认决策连续推进，把决策与理由写进执行日志和 ADR，不要等确认。

## 11. 开工动作

1. `git status` 确认干净；`export PATH="$HOME/.moon/bin:$PATH"`。
2. 跑基线：`bash scripts/check.sh` + 带护栏全量 bench（报告写 `_build/`），确认
   336/336 与 13,812/13,812。
3. 读 ADR 0009/0010/0011/0012/0013、`corpus/schema.md`、PROVENANCE、semantics 缺口节、
   本计划第一部分发现表。
4. 从 Q0 开始，按 Q0→Q5 执行到收口。每个 Q 收口：质量门全绿 + 独立绿 commit + 日志记一笔。
