# MoonCalc

[![CI](https://github.com/buguoshixc/mooncalc/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/buguoshixc/mooncalc/actions/workflows/ci.yml)

**Excel 兼容的电子表格公式引擎，用 MoonBit 编写。**

> 状态（2026-12-27，`0.5.3` 发布；工具链升级至 `moonc 1.0.0-rc3`；Bessel 净室重写与 ADR 0026 披露桶收口）：**目标标准＝桌面 Excel 2024 / 2611（Build 16.0.20625.20142，zh-CN）的公式语言与计算语义，承诺完整符合性**（[ADR 0009](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0009-full-conformance-endpoint.md)、[ADR 0010](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0010-excel-2611-version-repin.md)、[ADR 0015](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0015-excel-20625-20142-repin.md)）；当前 **510 个注册函数＝498 已实现＋12 书面降级**，并实现交集/并集/`@`、隐式交集、数组字面量、CSE、动态 spill、3D 引用、工作表级名称、外部工作簿链接、R1C1 opt-in、1904 日期系统、数字开头表名与 TEXT 分数/locale 格式。native CLI、wasm-gc playground、mbtexcel 读→算→写示例（多表版 + 数组版）；AST 缓存、增量重算、可选迭代计算、错误解释 API。**真实 Excel 答案键语料 14,872/14,872（100%）**，无未归因失败：13,840 match + 851 excel-precision + 70 bessel-legacy-approximation + 65 financial-solver-tolerance + 41 random-property + 3 clock-tolerance + 1 surrogate-representation + 1 complex-precision；另有 **136 条稳定差异键按 ADR 公开留证、不计入精确分母**（[ADR 0018](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0018-whitespace-before-call-divergence.md)、[ADR 0024](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0024-half-order-beta-tail-divergence.md)、[ADR 0025](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0025-extreme-inverse-kernel-divergence.md)，范围见 [POLICY-SCOPES.json](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/POLICY-SCOPES.json)）。与 mbtexcel 0.3.2 的差分对照仍限定旧 1,267 条（[docs/comparison-mbtexcel.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/comparison-mbtexcel.md)）。2026 MoonBit 年度黑客松 12 月赛参赛项目。

## 这是什么

MoonCalc 接收一组单元格——每个单元格承载字面值或公式——按 Excel 语义求值并返回结果或错误值。它不读写 `.xlsx` 文件，文件读写交给 mbtexcel 这类工具，MoonCalc 只负责计算。

项目以 **Excel 2024 / 2611 的公式语言与计算语义为最终验收终点**，承诺完整符合性；当前实现 498 个函数，另有 12 项宿主依赖函数按 ADR 0012 书面降级，并覆盖数组/交集/并集/隐式交集/CSE/动态 spill、双纪元日期与 zh-CN 日期解析。函数数量是当前覆盖，不是终点：未实现的标准语义作为公开缺口进入里程碑（[ADR 0009](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0009-full-conformance-endpoint.md)），不再声明为“验收范围外”。正确性用真实 Excel 生成的答案键语料逐条验证，对外公开用例数和通过率，未通过的用例逐条归因；不把失败用例移出分母。

## 浏览器演示

在线 playground（push main 自动部署）：<https://buguoshixc.github.io/mooncalc/>

![错误传播与增量重算](https://raw.githubusercontent.com/buguoshixc/mooncalc/main/docs/images/playground-error.png)

错误传播 + explain 上溯：选中错误格 B1，详情面板给出传播链与错误源；改 A1 后只重算下游 3 个公式格（计数器 `3/4 · incremental`，无关的 E1 不重算）。

![迭代计算收敛](https://raw.githubusercontent.com/buguoshixc/mooncalc/main/docs/images/playground-iterative.png)

勾选「Iterative calculation」（Excel 默认 ≤100 次、最大变化 0.001），循环引用从 0 收敛到 ≈20/≈10；取消勾选回到 Excel 默认（环上 = 0）。

## 环境要求

- **MoonBit CLI**：`moon` + `moonc >= 1.0.0-rc3`（CI 钉 `1.0.0-rc3+59b6157b9`，`moonc -v` 可查）。
- **Python 3.10+**：`scripts/check.sh` 的语料/清单审计，以及 CLI 集成与覆盖率脚本使用。
- **native 构建链**：GCC 或 Clang（`moon build --target native`）；wasm-gc 后端随 MoonBit CLI 提供。
- **Node.js 22+ + Chromium（可选）**：仅 `scripts/smoke.mjs` 的 headless 冒烟需要（用到内置 `WebSocket`）；脚本依次查找 `PLAYWRIGHT_CHROMIUM`、PATH 中的 `playwright-chromium`/`chromium`/`google-chrome`，以及 `~/.cache/ms-playwright/chromium-*`。
- 首次克隆先 `moon update` 拉取 registry index；`moonbitlang/x` 等依赖由构建自动解析。

## 快速开始

```bash
export PATH="$HOME/.moon/bin:$PATH"
moon update   # 首次克隆：拉取 registry index

# 核心门禁：双目标构建 + 379 项单测 + 两个 corpus 审计 + 零 IO 守卫
bash scripts/check.sh

# 进程级 CLI 集成测试（check.sh 已构建 native；32 次真实命令调用）
python3 scripts/test-cli.py

# 核心库行覆盖率报告（native；低于 65% 退出 1，会 clean 后重建）
python3 scripts/coverage.py

# CLI：求值一个含引用链/错误传播/循环引用的网格
moon build --target native
_build/native/debug/build/buguoshixc/mooncalc/cmd/main/main.exe eval --grid tests/fixtures/grid.json

# 跑分：真实 Excel 权威语料（默认 corpus/cases）
bash scripts/run-bench.sh

# 性能基准：进程内大网格重算（默认 1 万格，见 docs/performance.md）
moon build --target native --release
_build/native/release/build/buguoshixc/mooncalc/cmd/main/main.exe perf --cells 100000

# 浏览器 playground（wasm-gc）：支持 CSV 拖拽/按钮导入（行主序，=公式格可直接算）
bash scripts/build-playground.sh
(cd playground && python3 -m http.server 8080)   # 打开 http://localhost:8080/

# headless Chromium 冒烟（39 断言，零 npm 依赖；需本机 Chromium，可用 PLAYWRIGHT_CHROMIUM 指定）
node scripts/smoke.mjs
```

在线 playground 已部署 GitHub Pages：<https://buguoshixc.github.io/mooncalc/>（push main 自动构建部署，见 [.github/workflows/pages.yml](https://github.com/buguoshixc/mooncalc/blob/main/.github/workflows/pages.yml)）。

### XLSX 读 → 算 → 写（示例壳，核心零改动）

[examples/xlsx-demo](https://github.com/buguoshixc/mooncalc/tree/main/examples/xlsx-demo/) 演示与 `moonbitlang/mbtexcel` 组合的完整链路（M8 多表版）：3 个工作表 + 工作簿级名称，mbtexcel 读 xlsx → 按 `SHEET!A1` 契约组装网格 → MoonCalc 进程内求值（跨表/名称/整列整行）→ 按宿主表回写缓存值 → 逐表读回断言 65 项。文件 IO 只发生在示例壳层，引擎本体保持纯计算。

```bash
export PATH="$HOME/.moon/bin:$PATH"
moon run examples/xlsx-demo --target native -- gen   # 生成 fixture _build/xlsx-demo/input.xlsx
moon run examples/xlsx-demo --target native -- run   # 3 表读→算→写 output.xlsx，并逐表读回断言
# xlsx-demo verification PASS: 65/65 (formula + cached value + literal + expected-result checks)
```

M9 + M12 数组版（交集、隐式交集、CSE 2×2 回写 `t="array"`/`ref` 并读回校验 `formula_type`/`range_ref`；动态 spill 锚点 `G4=Data!A1:B2+10`、`J4=SEQUENCE(3)`、`L4=FILTER(...)`、`N4=SORT(...)`，spill 引用聚合 `E1/E2/E6/E7`；followers 按数值/布尔/文本类型回写。诚实限制：mbtexcel 0.3.2 无动态 spill 元数据，只能写单元格值，不声称写入 Excel 动态数组元数据）：

```bash
moon run examples/array-demo --target native -- gen
moon run examples/array-demo --target native -- run
# array-demo: formulas=17 checks=56 failures=0
```

完整演示脚本见 [docs/demo.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/demo.md)。

## 作为 mooncakes 库使用

已发布：[mooncakes.io/docs/buguoshixc/mooncalc](https://mooncakes.io/docs/buguoshixc/mooncalc)（**0.5.3**，2026-12-27：适配 `moonc 1.0.0-rc3` 移除的 core/json 访问器，功能与语料口径不变；0.5.2 为第三方声明与数值来源文档入包（[NOTICE.md](NOTICE.md)、[NUMERICS-PROVENANCE.md](NUMERICS-PROVENANCE.md)）＋Bessel 渐近相位改用全精度 π/4 与 3π/4；0.5.1 为 S5 收口＋Bessel 净室重写整改（ADR 0026）：510 个注册函数＝498 已实现＋12 书面降级，真实 Excel 答案键语料 14,872/14,872；API 文档由平台依据 `///` 注释自动生成）。

> **历史版本提示**：0.5.0 及更早版本的 Bessel 整数阶核函数曾复刻 Numerical Recipes 第 2 版 §6.5–6.6 的系数表，已于 0.5.1 按公开公式净室重写并全部移除（见 [ADR 0026](docs/adr/0026-bessel-legacy-approximation-bucket.md) 与 [NOTICE.md](NOTICE.md) 第 6 节）。**请仅使用最新的 0.5.3（或 Bessel 整改版 0.5.2）**，不要使用 0.5.0 及更早版本；完整第三方来源与许可见 [NOTICE.md](NOTICE.md)、[NUMERICS-PROVENANCE.md](NUMERICS-PROVENANCE.md)，上轮验收意见的逐项整改回复见 [项目申报书](项目申报书.md) 附录 F。

```bash
moon add buguoshixc/mooncalc
```

在包清单 `moon.pkg` 中 import：

```moonbit
import {
  "buguoshixc/mooncalc" @mooncalc,
}
```

> **放置位置**：该最小样例必须放在**可执行包**里（`moon.pkg` 的 `pkgtype(kind: "executable")`，例如 `cmd/main`）；直接放在模块根包会报 `Error: '.' is not a main package`。

最小用法（内存网格 → 重算 → 读结果；文件 IO 与时钟注入由调用方负责）：

```moonbit
fn main {
  let grid = @mooncalc.new_grid()
  grid.cells["A1"] = @mooncalc.Cell::Literal(@mooncalc.Value::Num(6.0))
  grid.cells["B1"] = @mooncalc.Cell::Formula("=A1*7")

  // now: None 时 TODAY/NOW 按契约返回 #NUM!；需要时钟时传入 Excel 序列日。
  let out = @mooncalc.recalc(grid, { now: None })
  match out.cells.get("B1") {
    Some(r) => println(r.value) // Num(42)
    None => println("missing")
  }
}
```

- `eval_formula(formula, grid, options)`：单公式求值；解析失败走 `Result` 的 `Err` 通道，求值错误值（如 `#DIV/0!`）作为 `Value::Err` 返回。
- `eval_at(addr, grid, options)`：求值单个单元格。
- `recalc(grid, options)`：整网格按依赖关系重算，循环引用复刻 Excel 默认（环上为 0，`circular: true`）。
- `recalc_cached(grid, options, cache)`：同 `recalc`，复用调用方持有的 `ParseCache`（按公式全文缓存 AST），交互式编辑场景热态约 2.6×（记录值 2.65×，见 [docs/performance.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/performance.md)）。
- `recalc_init` / `recalc_update`：增量重算——改一格只重算下游闭包，输出与全量逐字段一致（环/解析错误自动回退全量），10 万格改一格约 5×。`recalc_update_report` 另返回重算元数据（重算公式格清单 + 是否回退全量），playground 的「本次重算 N/M 格」计数器即由此驱动。
- `recalc_iterative` / `eval_formula_iterative`：可选迭代计算（对齐 Excel「启用迭代计算」，默认 100 次/0.001），默认路径不变。
- `eval_at_key(key, grid, options)` / `explain_at_key(key, grid, options)`：M8 限定键入口，`key` 形如 `SHEET!A1`（默认表用裸 `A1`），与 `eval_at`/`explain` 等价但可直接寻址跨表格。
- `Grid.names`：工作簿级定义名称（`Map[String,String]`，ASCII 大写名 → 引用文本），随网格一起传入；跨表引用、名称与整列整行由解析器/求值器直接支持（ADR 0008）。
- `explain(addr, grid, options)`：错误解释——贡献性错误传播路径（最左错误规则感知）与错误源头；`dependency_graph(grid)` 提供 AST 级依赖图；跨表/名称/整列整行等不可枚举依赖按 `oversized` 降级披露。
- 完整 API 见 [pkg.generated.mbti](pkg.generated.mbti)；发布后 mooncakes 会依据 `///` 文档注释自动生成 API 文档。

## 正确性指标（诚实口径）

| 层 | 数字 | 性质 |
|---|---|---|
| 单元/快照测试 | 379/379（native + wasm-gc 同测） | 手写期望（引擎语义回归 + codec + 语法 + bench 桶 + 限制边界 + 确定性 fuzz + 增量等价 + 迭代 + explain + 数组/CSE/spill/动态函数/引用完整性/1904/财务边界） |
| CLI 进程级集成测试 | 15/15（32 次真实命令调用） | `scripts/test-cli.py`：参数解析、退出码、JSON 输出、`--out`/`--report`、`--iter`/`--names`/`--now`、bench `--fail-under`、perf 与错误路径 |
| 核心库行覆盖率 | 67.90%（14,082/20,738） | native `moon coverage`；范围 `facade.mbt` + `src/**`，门禁下限 65%；CLI 由 `scripts/test-cli.py` 独立覆盖；CI 生成 `coverage-summary.md` artifact |
| 过渡语料 bench | 34/34（100%） | source: manual，**非权威**，仅证明流程 |
| 用例规格 | 旧 1,277 条 + M9 238 + spill 25 + SEQUENCE 75 + M12 140 + M11 82 + M10–M34 各新批 + Q1–Q3/S2–S5 与复审补正新批 | 权威答案键 14,872 条；拒录/排除逐条保留在对应 `*.skipped.txt`、disposition 与 PROVENANCE |
| **真实 Excel 语料** | **14,872/14,872（100%）** | 13,840 match + 851 excel-precision + 70 bessel-legacy-approximation + 65 financial-solver-tolerance + 41 random-property + 3 clock-tolerance + 1 surrogate-representation + 1 complex-precision，0 条未归因失败，见 `corpus/reports/real.json` |

比较策略：默认精确相等；**15 位有效数字表征差**（相对差 ≤1e-14）单列 `excel-precision` 桶并通过；`clock` 用例按**绝对天数**容差（默认 1e-6 天）单列 `clock-tolerance` 桶；**孤代理对表征差**单列 `surrogate-representation` 桶；**随机函数性质**单列 `random-property` 桶（ADR 0011）；**迭代财务函数**仅 RATE/IRR/XIRR/YIELD/ODDFYIELD/CUMIPMT/CUMPRINC 使用绝对差 ≤1e-8 的 `financial-solver-tolerance` 桶（ADR 0014）；**Bessel 函数**仅顶层 BESSELI/BESSELJ/BESSELK/BESSELY 使用相对差 ≤1e-6 的 `bessel-legacy-approximation` 桶（ADR 0026）；**复数函数**仅 `IM*` 文本的实部/虚部绝对差均 ≤1e-12 时使用 `complex-precision` 桶（ADR 0013），容差外仍失败。相对差 <1e-9 仍单列 `numeric-tolerance` 桶计失败并归因。权威报告：`corpus/reports/real.json`。

这把尺子不只量 MoonCalc：schema、14,872 条答案键、生成器、桶/归因规则与适配器契约已整理成可复用验收套件（[docs/conformance-kit.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/conformance-kit.md)），任何引擎都能接入；mbtexcel 0.3.2 的 1,023/1,267 是旧批上的独立适配器（`examples/compare`，不 import mooncalc）产出，新批尚未纳入该适配器（不把旧分母数字冒充新分母）。

## 持续集成与验证门禁

CI 的 `core` job 把验收要求拆成可单独观察的步骤：

1. **格式门禁**：`moon fmt --check cmd/main web facade.mbt`。
2. **独立检查/构建**：`moon check --target wasm-gc`、`moon build --target native`、`moon build --target wasm-gc`，不再只由测试隐式触发。
3. **核心门禁**：`bash scripts/check.sh`，含 379 项双目标单测、测试基线、catalog 基线、两个 corpus 审计、126 个守卫夹具与零 IO 守卫。
4. **CLI 集成**：`python3 scripts/test-cli.py`，15 组用例覆盖 32 次真实进程调用与退出码。
5. **真实语料与示例**：`scripts/run-bench.sh`、单文件 probe、xlsx-demo、array-demo。
6. **覆盖率**：`python3 scripts/coverage.py`，核心库行覆盖低于 65% 令 CI 失败，并上传 `coverage-summary.md` 与完整日志。

`smoke` job 独立运行 39 断言 headless Chromium 冒烟。

> 格式门禁边界：`src/engine/locale_names*.mbt`、`scripts/baseline-tests.txt`、`scripts/check_test_inventory.py` 等字节被 S5 语料/测试溯源哈希钉住。全仓 `moon fmt` 会改写这些冻结字节，必须与 provenance 重签一起做；本轮不重签 corpus 证据，因此格式门禁只覆盖未被钉住的 CLI/web/facade 包。

## 设计要点

- **纯计算核心，不做任何 IO**：同一份核心同时编译到 native 和 wasm-gc；`scripts/check.sh` 机械守卫（双目标构建 + grep 禁 `@fs`/`@sys`/`println`）。native 侧跑答案键语料对照，wasm-gc 侧做浏览器 playground。
- **输入是内存网格契约**：单元格网格是唯一数据契约，JSON 序列化跨进程传递；CLI 与 wasm 导出共用同一 codec。
- **完整符合性是终点，当前覆盖是里程碑**：未知函数 `#NAME?`、未覆盖格式 `#VALUE!` 只是当前行为，不是“验收范围外”；缺口与里程碑见 [ADR 0009](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0009-full-conformance-endpoint.md) 与 [docs/semantics.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/semantics.md)。
- **核心不读系统时钟**：`TODAY`/`NOW` 由调用方注入 `now`（未注入 → `#NUM!`）；随机函数使用核心随机源，性质按 ADR 0011 验收。
- **循环引用复刻 Excel 默认**（迭代关闭）：环上单元格 = 0，元数据标 `circular:true`；循环定义名称按真实 Excel 答案键返回 `#NAME?`（不返回 0）。
- **M8 核心引用语义**：跨表引用/区域 `Sheet!A1`、带引号表名、工作簿级定义名称、整列整行按 used-range 展开（不静默截断；缺表 `#REF!`）；增量/解释对不可枚举依赖显式回退并披露（ADR 0008）。
- **离线、可复跑**：不调用模型 API 或网络服务；确定性函数同一输入同一输出，随机函数按性质断言复跑。
- **不崩溃保证**：复刻 Excel 公式限制（≤8192 字符、≤64 层嵌套），超限返回 `ParseError`；长二元链迭代求值，任何输入在 native 与 wasm-gc 上都不会栈溢出（边界回归 + 确定性 fuzz 守卫）。

## 当前函数覆盖（510 注册＝498 已实现＋12 书面降级）

| 族 | 注册函数数 |
| --- | ---: |
| 统计 | 111 |
| 数学与三角 | 79 |
| 财务 | 55 |
| 工程 | 54 |
| 文本 | 43 |
| 兼容 | 40 |
| 查找与引用 | 38 |
| 日期与时间 | 25 |
| 信息 | 22 |
| 逻辑 | 19 |
| 数据库 | 12 |
| Cube | 7 |
| Web | 3 |
| 加载项与自动化 | 2 |

12 项书面降级：CALL、REGISTER.ID、CUBEKPIMEMBER、CUBEMEMBER、CUBEMEMBERPROPERTY、
CUBERANKEDMEMBER、CUBESET、CUBESETCOUNT、CUBEVALUE、RTD、IMAGE、STOCKHISTORY；
WEBSERVICE/GETPIVOTDATA 为宿主注入实现。逐函数状态与用例数：[docs/support-matrix.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/support-matrix.md)。
语义细节（强制转换、比较排序、错误传播、双纪元日期、TEXT 子集、财务求解容差）：[docs/semantics.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/semantics.md)。

## 仓库状态

> 以下为里程碑时间线，数字保留各里程碑完成时点的口径；当前权威数字见顶部状态与「正确性指标」。

- [x] 仓库初始化（README / LICENSE / .gitignore）
- [x] 设计与决策记录（`docs/adr/0001`–`0006`）
- [x] 项目申报书（[项目申报书.md](https://github.com/buguoshixc/mooncalc/blob/main/%E9%A1%B9%E7%9B%AE%E7%94%B3%E6%8A%A5%E4%B9%A6.md)）
- [x] 公式解析与求值核心（Pratt 解析器、Excel 优先级、记忆化重算、环检测）
- [x] 首批 45 函数实现（含十进制舍入修正、双通道强制转换、时钟注入）
- [x] 答案键语料 schema + VBA 生成器 + 1,003 条用例规格 + 对照 CLI（eval/bench）
- [x] wasm-gc playground（8×8 网格、语义预设、引擎级依赖图/错误上溯（explain API）、CSV 拖拽导入、迭代计算开关 + 增量重算 N/M 计数器、headless 冒烟 39 断言 PASS）
- [x] 文档与支持矩阵（semantics / support-matrix / demo / toolchain）
- [x] 真实 Excel 语料接入与 M5 对照修复（Excel 2024 生成 752 条、0 跳过；M5 基线 752/752 通过，见 [corpus/cases/PROVENANCE.md](https://github.com/buguoshixc/mooncalc/blob/main/corpus/cases/PROVENANCE.md)）
- [x] M5 修复循环完成：36 条差异逐条归因/修复（11 条时钟、24 条语义、1 条 15 位表征），
      重跑 M5 基线 bench 752/752 并更新 `corpus/reports/real.json`
- [x] README/支持矩阵权威 N/X% 替换基线数字
- [x] M6：CI（核心门禁 + 独立 headless smoke job）与 mooncakes 发布准备
- [x] M6：`examples/xlsx-demo`（mbtexcel 读→算→写，核心零改动）
- [x] M6：函数 45→50（XLOOKUP、IFS、SWITCH、TEXTJOIN、EOMONTH）+ 75+ 条新规格用例
- [x] M6：TEXT 加深（E+/E- 科学计数、[h]/[m]/[s] 累计时长、[>100] 条件分段）+ criteria 边界语料
- [x] M6：桌面 Excel 2024 生成新增答案键 → bench 修复循环（1,001/1,001，2 条 Excel 拒录 IFS 按非法输入处理）
- [x] M6：playground 依赖图/错误上溯/新预设（smoke 20 断言）
- [x] 健壮性加固：Excel 公式限制（8192 字符/64 层嵌套）+ 长链迭代求值，修复超长/超深公式段错误；边界回归 + 确定性 fuzz（88 项单测）
- [x] 公开 API 文档补全（全部 pub 类型/构造器/字段/方法 /// 注释）
- [x] 性能基准：`perf` 子命令（4 场景 × 10 万格线性扩展）+ 区域缓存优化（shared 2.2×），见 [docs/performance.md](https://github.com/buguoshixc/mooncalc/blob/main/docs/performance.md)
- [x] M7：公式 AST 缓存（`recalc_cached`，opt-in 零回归；dup 6.5× / repeat 热态 2.65×）+ perf 新增 dup/repeat/edit/edit-chain 场景
- [x] M7：增量重算（`recalc_init`/`recalc_update`，输出与全量逐字段一致，环/解析错误自动回退；10 万格改一格 5.2×）+ 500 轮确定性等价 fuzz
- [x] M7：可选迭代计算（`recalc_iterative`/`eval_formula_iterative`，Excel 默认 100 次/0.001；spec 第 6 列 + VBA 生成器迭代支持 + 18 条规格）
- [x] M7：错误解释 API（`explain` 贡献性探针 + `dependency_graph`；CLI explain、wasm explain_json、playground 迁移引擎图，smoke 24 断言）
- [x] M7：函数 50→60（ADR 0007：STDEV/VAR/PERCENTILE/REPLACE/SEARCH/PROPER/CEILING/FLOOR/CHOOSE/XOR）+ 150 条规格（答案键已生成，计入 1,169/1,169 对照）
- [x] M7 展示准备：版本 0.3.0、mbtexcel 剥离至 examples 子模块（moon.work workspace，发布包仅依赖 x）、`moon publish --dry-run` 通过、GitHub Pages workflow（CI 构建 wasm）、playground CSV 拖拽/按钮导入
- [x] M7 可视化：wasm `recalc_incremental_json`（增量状态持于壳层，核心保持无状态）+ `recalc_update_report` 元数据 API；playground 迭代计算开关、循环收敛预设、增量 N/M 计数器；README 演示截图
- [x] M8：核心引用语义（跨表/带引号表名/定义名称/整列整行；`Grid.names`、`eval_at_key`、`explain_at_key`、CLI `--names`）+ ADR 0008
- [x] M8：答案键语料 refs 批（桌面 Excel 生成 103/106，裁定后 98 条进分母；1,267/1,267）+ 12 条语义探针 + mbtexcel 0.3.2 差分报告（`corpus/reports/mbtexcel.json`，1,267 条）
- [x] M8：`examples/xlsx-demo` 多表版（3 表 + 定义名称，读→算→写 65/65 断言）；comparison 文档、申报书与 README 数字同步
- [x] M9（2026-11-21 时点）：目标标准与完整符合性终点（ADR 0009，0003/0006/0007 Superseded）；交集/并集/`@`/隐式交集/数组字面量/CSE/动态 spill；数组批 238 条真实 Excel 答案键（时点 1,505/1,505）；`examples/array-demo` 35/35；PRODUCT
- [x] M9.1（2026-11-21）：`D4#` 改为引用通道（隐式交集/区域展开/锚点错误传播），CSE 公式引用动态 spill 的依赖预求值；spill 引用探针 25 条（23 条进答案键）、全量 1,528/1,528（时点）、数组 demo 39/39（含 CSE `formula_type`/`range_ref` 读回断言与数值 follower）
- [x] M12.1（2026-11-21）：`SEQUENCE` 注册（第 62 个函数）+ 其空实参/尾随逗号解析；75 条真实 Excel 答案键（`sequence.json`，含复跑 p071–p079/q003/q004）、全量 1,603/1,603、`moon test` 182/182、数组 demo 45/45（第二个动态锚点 J4:J6 与 `=SUM(J4#)`）
- [x] M12（2026-11-24）：FILTER/SORT/SORTBY/UNIQUE/RANDARRAY/ROWS/COLUMNS（第 63–69 个函数）；140 条 Excel 2611 探针转 128 条答案键、收回 s12/s21；全量 1,731/1,731、`moon test` 191/191、数组 demo 56/56；随机性质桶 ADR 0011
- [x] M11（2026-11-24）：3D 引用、工作表级名称、外部工作簿链接、R1C1 opt-in 与省略实参通用语法；82 条探针转 81 条答案键；全量 1,812/1,812、`moon test` 202/202
- [x] M10（2026-11-25）：440 个新增函数收口；510 注册＝498 已实现＋12 书面降级，目录/registry/矩阵一致
- [x] M13（2026-11-25）：1904 双纪元、zh-CN 日期解析、非 BMP 大小写、迭代×易失边界收口
- [x] M14（2026-11-25）：全量 9,598/9,598、门禁 304/304、证据 SHA 与对外账目收口
- [x] M15（2026-11-26）：数字开头表名、TEXT 分数/locale/条件 General 回退收口；新增 253 条单元格公式答案键
- [x] M16（2026-11-26）：空工作表、整轴 INDEX 与 CSE/动态锚点依赖顺序收口；新增 133 条答案键
- [x] M17（2026-11-26）：TEXT 毫秒/era、会计格式、多 locale 名称与货币后缀收口；新增 97 条答案键
- [x] M18（2026-11-26）：新增 16 种 locale 的月份/星期全称与缩写表；608 条实机答案键
- [x] M19（2026-11-26）：日本 era、DBNum1–4 数字/日期/时间格式与混合分段状态收口；94 条答案键
- [x] M20（2026-11-26）：24 种 locale 的 AM/PM 本地化文本收口；72 条答案键
- [x] M21（2026-11-26）：TEXT 空分段、条件符号、多百分号与填充符边界收口；50 条答案键
- [x] M22（2026-11-26）：再新增 16 种 locale 的月份/星期名称与 AM/PM；656 条答案键
- [x] M23（2026-11-26）：240 组 TEXT 确定性差分审计，修复有序整数占位；240 条答案键
- [x] M24（2026-11-26）：300 组深度 TEXT 差分，收口完整整数占位对齐与分组首段；300 条答案键
- [x] M25（2026-11-26）：300 组舍入、日期序列与非法格式边界差分；300 条答案键
- [x] M26（2026-11-26）：300 组标量算术/比较/聚合/惰性差分，首轮全过；300 条答案键
- [x] M27（2026-11-26）：查找/引用/日期差分，修复 INDEX 负索引与空白 VLOOKUP；94 条答案键
- [x] M28（2026-11-26）：数学/工程/复数差分，修复 MROUND 与空白条件，新增复数精度桶；253 条答案键
- [x] M29（2026-11-26）：文本函数差分，修复 LENB 窄字符与 NUMBERVALUE 百分号分隔符；140 条答案键
- [x] M30（2026-11-26）：逻辑/信息/数据库差分，155 条有效记录首轮全过
- [x] M31（2026-11-26）：统计函数差分，修复 KURT、TREND 标量 X 与 BINOM.INV；67 条答案键
- [x] M32（2026-11-26）：日期/时间差分，修复 TIME 上限、TIMEVALUE 取模与时钟舍入；120 条答案键
- [x] M33（2026-11-26）：动态数组函数差分，修复 TAKE/DROP 模式边界并注册 SINGLE；82 条答案键
- [x] M34（2026-11-26）：LAMBDA 回调族差分，收口作用域、Unicode 形参、MAP 广播与 MAKEARRAY 维度；200 条答案键

## 语料生成（用户侧动作）

权威语料已由桌面 Excel 生成并放入 `corpus/cases/`（**14,872 条**，含 M10–M34 各批、Q1–Q3、S2–S5 与复审补正新批与回收键）。历史规格批用 [corpus/excel/generate_corpus.bas](https://github.com/buguoshixc/mooncalc/blob/main/corpus/excel/generate_corpus.bas)，新批可用参数化入口 `GenerateCorpusBatch` 与 [corpus/excel/run_batch.ps1](https://github.com/buguoshixc/mooncalc/blob/main/corpus/excel/run_batch.ps1)；M10–M34 与 Q1–S5 探针用 [corpus/probes/run_probes3.ps1](https://github.com/buguoshixc/mooncalc/blob/main/corpus/probes/run_probes3.ps1) v5.2。拒录/排除项见对应 `*.skipped.txt` 与 `corpus/excluded/`；来源、版本与 SHA-256 见 [corpus/cases/PROVENANCE.md](https://github.com/buguoshixc/mooncalc/blob/main/corpus/cases/PROVENANCE.md)。重新生成后：

```bash
exe=$(find _build/native/debug/build -path "*/cmd/main/main.exe" | head -1)
(ulimit -v 4000000; timeout 600 "$exe" bench --corpus corpus/cases --report corpus/reports/real.json --fail-under 1.0)
```

## 设计文档

- [ADR 0001：放弃 MoonPack，转向电子表格公式引擎](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0001-pivot-to-formula-engine.md)
- [ADR 0002：产品边界为纯引擎库加薄 CLI，不碰 XLSX 文件](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0002-engine-only-boundary.md)
- [ADR 0003：窄而深，限定函数子集，逐个严格对照 Excel](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0003-narrow-and-deep-conformance.md)
- [ADR 0004：纯计算核心 + 薄 IO 壳，引擎支持全后端](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0004-pure-core-thin-io-shell.md)
- [ADR 0005：新建 mooncalc 仓库，moonpack 归档](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0005-new-mooncalc-repo.md)
- [ADR 0006：函数子集取通用表格自动化口径，约 50 个](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0006-general-purpose-function-subset.md)
- [ADR 0007：函数 50→60（统计/文本/数学/查找族扩列）](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0007-sixty-function-subset.md)
- [ADR 0008：M8 核心引用语义（跨表 / 定义名称 / 整列整行）](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0008-m8-reference-semantics.md)
- [ADR 0009：完整符合性终点——Excel 2024 公式语言](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0009-full-conformance-endpoint.md)
- [ADR 0010：答案键目标版本重钉到 Excel 2611](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0010-excel-2611-version-repin.md)
- [ADR 0011：随机函数性质断言桶](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0011-random-property-assertions.md)
- [ADR 0012：宿主依赖函数书面降级](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0012-offline-host-function-degradation.md)
- [ADR 0013：复数文本精度桶](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0013-complex-precision-bucket.md)
- [ADR 0014：财务求解容差桶](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0014-financial-solver-tolerance-bucket.md)
- [ADR 0015：Excel 文件版本重钉到 20142](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0015-excel-20625-20142-repin.md)
- [ADR 0016：LAMBDA 显式栈与递归护栏](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0016-lambda-explicit-stack-recursion-limits.md)
- [ADR 0017：数组单元资源护栏](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0017-array-resource-guard.md)
- [ADR 0018：函数名前置空白的真实 Excel 分歧](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0018-whitespace-before-call-divergence.md)
- [ADR 0019：Evaluate 研究模式与单元格公式分母分离](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0019-evaluate-research-mode-boundary.md)
- [ADR 0020：历史宿主证据规范化与缓存补全](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0020-historical-host-evidence-normalization.md)
- [ADR 0021：动态引用嵌套深度护栏](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0021-dynamic-reference-depth-guard.md)
- [ADR 0022：VDB 大期间终止与资源护栏](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0022-vdb-large-period-termination.md)
- [ADR 0023：分布与组合调用操作上限](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0023-distribution-operation-bounds.md)
- [ADR 0024：极端半阶 beta 尾部数值差异](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0024-half-order-beta-tail-divergence.md)
- [ADR 0025：极端逆函数数值核差异](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0025-extreme-inverse-kernel-divergence.md)
- [ADR 0026：Bessel 近似精度披露桶与净室重写](https://github.com/buguoshixc/mooncalc/blob/main/docs/adr/0026-bessel-legacy-approximation-bucket.md)
- [Excel 函数目录与 M10 分母](https://github.com/buguoshixc/mooncalc/blob/main/docs/function-catalog.md)
- [工具链实测记录](https://github.com/buguoshixc/mooncalc/blob/main/docs/toolchain.md)
- [重算性能基准](https://github.com/buguoshixc/mooncalc/blob/main/docs/performance.md)
- [一致性验收套件（conformance kit）](https://github.com/buguoshixc/mooncalc/blob/main/docs/conformance-kit.md)
- [端到端演示脚本](https://github.com/buguoshixc/mooncalc/blob/main/docs/demo.md)
- [语义与覆盖说明](https://github.com/buguoshixc/mooncalc/blob/main/docs/semantics.md)
- [函数支持矩阵](https://github.com/buguoshixc/mooncalc/blob/main/docs/support-matrix.md)
- [与 mbtexcel 0.3.2 的差分对照（2026-11-17 历史快照）](https://github.com/buguoshixc/mooncalc/blob/main/docs/comparison-mbtexcel.md)

过程与验收记录（历史快照，口径以各文件日期为准；S5 收口报告与独立复审的字节哈希已登记在语料溯源注册表，因此原文保留当时 378/377 项单测与 match 13,846 + excel-precision 915 的桶计数；ADR 0026 收口后的权威口径以本 README 为准：**379 项单测、13,840 match + 851 excel-precision + 70 bessel-legacy-approximation**）：

- [验收准备记录（A0–A5，2026-11-28；附 2026-12-27 九项自查）](https://github.com/buguoshixc/mooncalc/blob/main/docs/acceptance-prep.md)
- [S0–S5 收口报告（2026-11-28）](https://github.com/buguoshixc/mooncalc/blob/main/docs/closure-report-s0-s5.md)
- [S5 独立复审记录](https://github.com/buguoshixc/mooncalc/blob/main/docs/review-s5-independent.md)
- [M10–M14 执行日志](https://github.com/buguoshixc/mooncalc/blob/main/docs/execution-log-m10-m14.md)
- [复审补充说明（2026-11-21）](https://github.com/buguoshixc/mooncalc/blob/main/docs/%E5%A4%8D%E5%AE%A1%E8%A1%A5%E5%85%85%E8%AF%B4%E6%98%8E.md)
- [附录 C 执行计划·质量收口版（2026-11-26）](https://github.com/buguoshixc/mooncalc/blob/main/docs/%E9%99%84%E5%BD%95C%E6%89%A7%E8%A1%8C%E8%AE%A1%E5%88%92-%E8%B4%A8%E9%87%8F%E6%94%B6%E5%8F%A3.md)

## 许可证

本项目采用 MIT License，参见 [LICENSE](LICENSE)。

第三方声明：引擎的语法、引用/数组语义与求值架构为原创，但数值核含公开实现的移植与引用——Cephes Math Library（BSD 3-Clause）的两处系数表（`src/engine/fn_w1.mbt` 的 `w1_erfc_cephes`、`src/engine/fn_w6.mbt` 的 `w6_normal_inverse`）、Peter J. Acklam 的逆正态有理逼近系数、Paul Godfrey 的 Lanczos g=7 / n=9 系数表。覆盖范围、版权声明（`Copyright 1984, 1987, 1989, 1992, 2000 Stephen L. Moshier`）与 BSD 3-Clause 许可全文见 [NOTICE.md](NOTICE.md)；逐条公式来源与对应源码位置见 [NUMERICS-PROVENANCE.md](NUMERICS-PROVENANCE.md)。构建依赖 `moonbitlang/x@0.5.7` 为 Apache-2.0，不随发布包分发。分发本包的衍生作品时，请一并保留 [LICENSE](LICENSE) 与 [NOTICE.md](NOTICE.md)。
