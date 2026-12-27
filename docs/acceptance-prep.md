# 赛事验收准备记录（A0–A5，2026-11-28；附 2026-12-27 最终自查）

> **2026-12-27 更新**：赛事工具链门槛已提高到 `moonc >= 1.0.0-rc3`。当前仓库已升级并钉在 `v1.0.0-rc3+59b6157b9`，完成 core/json 的 rc3 API 迁移并发布 **0.5.3**；证据与命令追加在 [toolchain.md](toolchain.md) 的「2026-12-27 工具链复核」一节。本文历史章节保留 2026-11-28 的 rc1 记录，不再代表当前门槛。

> **历史记录**：本文保留 2026-11-28 验收准备时的工具链与数字（378 项单测、0.5.0）。2026-12-09 后续 Bessel 重写/ADR 0026 收口、2026-12-27 rc3 迁移后，当前为 0.5.3、379 项单测、14,872 条语料含 70 条 `bessel-legacy-approximation`；最新状态见 [README.md](../README.md)。

## 2026-12-27 九项验收自查

| # | 验收要求 | 当前状态 | 可核对位置 |
| --- | --- | --- | --- |
| 1 | MoonBit 为主要语言，`moonc >= 1.0.0-rc3` | 满足；钉 `v1.0.0-rc3+59b6157b9`，本地与 CI 均实测 | [moon.mod](../moon.mod)、[ci.yml](../.github/workflows/ci.yml)、[toolchain.md](toolchain.md) |
| 2 | GitHub 仓库公开，提交记录清晰 | 满足；PUBLIC / `main` / MIT；rc3 发布提交 `f3ba519` 已通过 CI | https://github.com/buguoshixc/mooncalc |
| 3 | 源码结构清晰，能完成声明功能 | 满足；syntax / value / engine / codec 分层 + 纯计算核心，CLI 与 wasm 共用契约 | [README](../README.md)、[src/](../src/) |
| 4 | README 含目标、安装、用法、可复现示例 | 满足；含环境要求、快速开始、库用法、正确性口径，以及 CLI 集成与覆盖率复现命令 | [README](../README.md) |
| 5 | CI 覆盖检查、构建、测试 | 满足；core 独立执行 fmt/check/build/测试/CLI 集成/语料/示例/覆盖率，smoke 跑浏览器 | [ci.yml](../.github/workflows/ci.yml)、[CI run 52082064277](https://github.com/buguoshixc/mooncalc/actions/runs/52082064277) |
| 6 | 至少一个可运行示例/最小样例 | 满足；xlsx-demo、array-demo、浏览器 playground，另附 README 最小库样例 | [examples/](../examples/)、[docs/demo.md](demo.md) |
| 7 | 完整测试覆盖核心路径 | 满足；native + wasm-gc 各 379/379，CLI 集成 15/15（32 次调用），核心库行覆盖 67.90%（门禁 65%），真实 Excel 语料 14,872/14,872，守卫 126/126 | [README 正确性指标](../README.md)、[corpus/reports/real.json](../corpus/reports/real.json) |
| 8 | 发布到 mooncakes.io | 满足；`buguoshixc/mooncalc@0.5.3`，全新项目安装并运行通过 | https://mooncakes.io/docs/buguoshixc/mooncalc |
| 9 | OSI 认可许可证，第三方合规 | 满足；MIT，Cephes BSD-3-Clause 与数值来源声明随包分发 | [LICENSE](../LICENSE)、[NOTICE.md](../NOTICE.md)、[NUMERICS-PROVENANCE.md](../NUMERICS-PROVENANCE.md) |

九项证据的现场复核命令与结果见 [toolchain.md](toolchain.md)「2026-12-27 工具链复核」；CI/Pages 运行记录与在线 deployed wasm 校验见该节末尾。

### 2026-12-27 追加加固：CLI 集成、覆盖率与独立门禁

- 新增 `scripts/test-cli.py`：直接启动 native CLI 进程，验证 15 组用例、32 次命令调用的参数解析、退出码、JSON 输出、`--out`/`--report`、`--iter`/`--names`/`--now`、bench `--fail-under`、perf 与错误路径。实测 **15/15**。
- 新增 `scripts/coverage.py`：清理旧构建后运行 native 覆盖率，范围限定 `facade.mbt` + `src/**`，以 **65%** 为下限；本轮实测 **67.90%（14,082/20,738）**。CLI 的 MoonBit 代码由进程级集成测试覆盖，不在库覆盖率分母内。CI 上传 `coverage-summary.md` 与完整分析日志。
- CI `core` job 新增独立的格式、检查、双目标构建、CLI 集成、覆盖率步骤；`check.sh` 仍作为原有核心门禁，未修改其被 provenance 钉住的字节。
- 格式门禁覆盖 `cmd/main`、`web`、`facade.mbt`。`src/engine/locale_names*.mbt` 与 `scripts/baseline-tests.txt`、`scripts/check_test_inventory.py` 的字节被 S5 溯源哈希冻结；本轮不重签 provenance，故不对全仓库执行会改写这些文件的 `moon fmt`。
- 推送后复核：**CI run [52082064277](https://github.com/buguoshixc/mooncalc/actions/runs/52082064277) success**（core 5m01s，15 个步骤全绿，含新增 CLI 集成与覆盖率；smoke 30s 全绿）；**Pages run [52082064250](https://github.com/buguoshixc/mooncalc/actions/runs/52082064250) success**。覆盖率 artifact 中 `coverage-summary.md` 为 **67.90% PASS**，附 76,272 字节完整分析日志。

本文只记录本次「验收准备」的实测证据：三个验收缺口的关闭过程、命令与结果。
工具链细节见 [toolchain.md](toolchain.md)，历史执行日志见
[execution-log-m10-m14.md](execution-log-m10-m14.md)（本文不续写该文件）。

## 0. 三个缺口与关闭位置

| 缺口 | 关闭动作 | 证据 |
| --- | --- | --- |
| ① `moonc` 低于 `1.0.0-rc1` | 升级并钉版本（A1、A3） | `moonc -v` = `v1.0.0-rc1+3c0520448`；两个 workflow 均钉该版本 |
| ② 收口提交未推送 | 经 `scripts/push.sh` 推送（A5） | `1295e6b..85fd459`，GitHub main = 本地 HEAD |
| ③ mooncakes 发布版本过期（0.4.0） | 发布 0.5.0（A4） | `moon search mooncalc` = `buguoshixc/mooncalc@0.5.0`；全新目录装包可用 |

## 1. 环境与基线（A0）

- 仓库 `/home/buguoshixc/mooncalc`，开工时 `git status --porcelain` 为空；
  HEAD `b32b2f1`，`origin/main` `1295e6b`（领先 15 个提交）。
- `/tmp` 为 7.7G tmpfs，实测占用 0%（此前满盘已清理），无需 `TMPDIR` 覆盖。
- 旧工具链：`moon 0.1.20261104 (940aa18 2026-11-04)`、
  `moonc v0.10.20+65efd5b93 (2026-11-05)`；整目录备份在 `~/.moon.bak-0.10.20`（421 MB）。
- 旧工具链基线（作为升级后对照）：`bash scripts/check.sh` = ALL CHECKS PASS，
  native 与 wasm-gc 均 **378/378**，守卫夹具 126/126；带护栏 bench
  （`ulimit -v 4000000` + `timeout 900 … --fail-under 1.0`）退出 0、**no diffs**、
  **14,872/14,872**（桶计数见 §3）。

## 2. 工具链升级（A1）

- 版本来源：`https://cli.moonbitlang.cn/version.json`（国际源 `cli.moonbitlang.com` 同）：
  `moon 0.1.20261126 (ccd306a 2026-11-26)`、`moonc v1.0.0-rc1+3c0520448 (2026-11-26)`、
  `moonrun 0.1.20261126`。stable 通道已满足 `>= 1.0.0-rc1`，**不需要 dev/nightly**。
- 安装（钉版本，非 TTY 可用）：

  ```bash
  curl -fsSL https://cli.moonbitlang.cn/install/unix.sh | bash -s -- 1.0.0-rc1+3c0520448
  moon update
  moon version   # moon 0.1.20261126 (ccd306a 2026-11-26)
  moonc -v       # v1.0.0-rc1+3c0520448 (2026-11-26)
  ```

- CDN 目录以 **moonc 版本**命名（不是 moon 版本）：`binaries/<version>/moonbit-<target>.tar.gz`、
  `cores/core-<version>.tar.gz`；版本串中的 `+` 需 `%2B`（安装脚本内部已转义）。
  `binaries/0.1.20261126/…` 之类为 404。`moon upgrade` 需要交互终端，本环境无 TTY，
  故走安装脚本钉版本路径。

## 3. 迁移与全量复验（A2）

moonc 1.0 的破坏性变更只有一处硬错误，其余为要求迁移的弃用项：

- `cmd/main/perf.mbt`：派生 `Show` 的 `to_string` 不再能当方法直调
  （`impl is no longer invocable as a method unless explicitly promoted via extend`），
  改为 `Show::to_string(o.value)`。
- `cmd/main/main.mbt`：`@sys.get_cli_args()` → `@env.args()`（1 处）、
  `@sys.exit(n)` → `@env.exit(n)`（9 处）。`@env` 是 core 包 `moonbitlang/core/env`；
  native 下 `@env.args()` **包含 argv[0]**，而 `cmd/main/args.mbt` 的 `parse_args`
  本就以 `argv[1]` 取子命令，故无需偏移。
- `cmd/main/moon.pkg`：删除 `"moonbitlang/x/sys" @sys`，新增 `"moonbitlang/core/env" @env`
  （`moonbitlang/x/fs` 仍只由 IO 壳层使用）。
- 未变：`web/moon.pkg` 的 `use-js-builtin-string` 链接选项仍被接受，playground 加载契约不变。
- 编译告警：新工具链 817 条（旧 852 条），全为 deprecated/stdlib 提示，不阻断门禁；
  未做大范围告警清理以避免无关语义风险。

升级后复验（全部实跑，非引用旧报告）：

| 项 | 命令 | 结果 |
| --- | --- | --- |
| 门禁 | `bash scripts/check.sh` | ALL CHECKS PASS；native = wasm-gc = **378/378**（≥350）；清单/矩阵 `--check`/两审计/守卫自测/零 IO grep 全绿 |
| 答案键语料 | 带护栏 `bench --corpus corpus/cases --report _build/a2-bench-new.json --fail-under 1.0` | 退出 0、**no diffs**、**14,872/14,872** |
| xlsx-demo | `moon run examples/xlsx-demo --target native -- gen` / `run` | **65/65** |
| array-demo | `moon run examples/array-demo --target native -- gen` / `run` | **56/56** |
| headless smoke | `bash scripts/build-playground.sh` + `node scripts/smoke.mjs` | **39 PASS** |
| release perf | `moon build --target native --release` + `perf --cells 100000` | **8/8 场景 OK** |

桶计数（升级前后逐项一致）：match 13,846 + excel-precision 915 +
financial-solver-tolerance 65 + random-property 41 + clock-tolerance 3 +
surrogate-representation 1 + complex-precision 1 = **14,872**。

## 4. CI 钉版本与版本/文档同步（A3）

- `.github/workflows/ci.yml`（core、smoke 两个 job）与 `pages.yml`：
  `MOONBIT_VERSION: "1.0.0-rc1+3c0520448"`，安装步骤
  `curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- "$MOONBIT_VERSION"`
  （不再装 `latest`）；缓存 key 仍用该 env。CI 逻辑覆盖 check/build/test/bench/smoke 不变。
- `ci.yml` 的 Verify 步骤新增断言：`moonc -v` 必须以 `v${MOONBIT_VERSION}` 开头，
  不一致直接失败（本地正/反向各验证一次）。
- `moon.mod`：`0.4.0` → **`0.5.0`**；`examples/xlsx-demo/moon.mod`、
  `examples/array-demo/moon.mod` 依赖改为 `buguoshixc/mooncalc@0.5.0`
  （`moon.work` 仍解析本地 workspace）。`examples/compare` 不依赖 mooncalc，未动。
- README 发布节：0.4.0/M8 → **0.5.0 / S5 收口版**（510 个注册函数＝498 已实现＋12 书面降级，
  真实 Excel 答案键语料 14,872/14,872）；mooncakes 链接改为实际路由
  `https://mooncakes.io/docs/buguoshixc/mooncalc`（旧的 `/buguoshixc/mooncalc` 命中的是
  站点 "Page not found" 外壳）。
- `docs/toolchain.md`：**追加**「2026-11-28 工具链复核」节（版本、CDN 命名规则、迁移点、
  复验结果）；M0 历史记录原样保留。
- `python3 scripts/generate_support_matrix.py --check` 无 diff（check.sh 内包含）。

## 5. mooncakes 发布（A4）

- `moon publish --dry-run`：`Check passed`，服务端 `202 Accepted`。
- `moon publish`：退出 0，打包 `_build/publish/buguoshixc-mooncalc-0.5.0.zip`，
  解包后再 `moon check` 通过，服务端 **`200 OK`**。
- `moon update && moon search mooncalc`：显示 `buguoshixc/mooncalc@0.5.0`，摘要随 0.5.0 刷新
  （更新注册表索引前会短暂看到 `summary from v0.4.0` 的缓存文本）。
- 全新目录装包验证：

  ```bash
  moon new tmp-verify && cd tmp-verify
  moon add buguoshixc/mooncalc     # 解析到 0.5.0
  # moon.pkg: import { "buguoshixc/mooncalc" @mooncalc },  pkgtype(kind: "executable")
  # main: new_grid + Cell::Literal/Formula + recalc + eval_formula
  # 输出：B1 = Num(42) / SUM(1,2,3)*2 = {value: Num(12), circular: false}
  ```

  验证后临时目录已删除。

## 6. 推送与线上确认（A5）

- 代码/配置推送：`bash scripts/push.sh` → `1295e6b..85fd459  main -> main`
  （共 **17** 个提交：另一 agent 的 15 个收口提交 + 本次 2 个）；功能提交为
  `b8684eb fix(cli): migrate @sys to @env for moonc 1.0` 与
  `85fd459 chore: pin toolchain 1.0.0-rc1, bump 0.5.0, sync CI/docs`。
- 该次推送的 Actions：**CI run `46127564149` success（5m11s）**、
  **Pages run `46127564174` success（36s）**；`pushedAt` = `2026-11-28T08:49:01Z`。
- 本记录文档自身走同一条链路：`85fd459..7c7b5dd  main -> main`
  （`docs: record A0-A5 acceptance-prep evidence`），
  **CI run `46128048070` success（6m0s）**、**Pages run `46128048049` success（27s）**。
  判分时可对照 GitHub `main` 上最近两次 Actions 运行，均应为 success。
- 在线 playground：`https://buguoshixc.github.io/mooncalc/` 返回 200，
  `/web.wasm` 返回 200 且大小 1,613,002 字节，与本地 `playground/web.wasm` 一致。
- mooncakes：`https://mooncakes.io/docs/buguoshixc/mooncalc` 展示 0.5.0（README 内容为本次发布版本）。

## 7. 本次提交范围

本 agent 的两个提交只改以下 10 个文件（`git diff --name-only b32b2f1..HEAD`）：

```
.github/workflows/ci.yml          cmd/main/main.mbt
.github/workflows/pages.yml       cmd/main/moon.pkg
README.md                         cmd/main/perf.mbt
docs/toolchain.md                 examples/array-demo/moon.mod
examples/xlsx-demo/moon.mod       moon.mod
```

范围红线文件（`项目申报书.md`、`docs/adr/0009-*`、`docs/semantics.md`、`corpus/**`、
`src/engine/fn_w1.mbt`、`docs/execution-log-m10-m14.md`、`docs/review-s5-independent.md`）
**未由本 agent 修改**；`corpus/cases/*.json` 字节未动，单测数量保持 378/378（只增不减），
零 IO 守卫仍绿。

## 8. 复现清单（判分侧可逐条重跑）

```bash
export PATH="$HOME/.moon/bin:$PATH"
bash scripts/check.sh                       # 期望 ALL CHECKS PASS，378/378
bash scripts/run-bench.sh corpus/cases --report _build/rerun.json --fail-under 1.0
moon run examples/xlsx-demo --target native -- gen && moon run examples/xlsx-demo --target native -- run
moon run examples/array-demo --target native -- gen && moon run examples/array-demo --target native -- run
bash scripts/build-playground.sh && node scripts/smoke.mjs
moon build --target native --release
_build/native/release/build/buguoshixc/mooncalc/cmd/main/main.exe perf --cells 100000
```

## 9. 说明与残余风险

- 工具链锁在 `1.0.0-rc1+3c0520448`（release candidate）：CI 用同一钉版本安装，
  因此结果可复现；rc 后续若有新构建，需要同步改 `MOONBIT_VERSION` 与 `docs/toolchain.md`。
- `moon search` 的包摘要在注册表索引更新后才刷新，属平台缓存行为，不影响装包与页面。
- 817 条 deprecated 告警为既有（旧工具链 852 条）的提示级信息，未纳入本次范围。

## 10. 追加：smoke 竞态修复（2026-11-29）

- 现象：`0c466ad` 的 CI attempt 1 在 smoke job 失败（`TypeError: Cannot read properties of null (reading 'textContent')`，随后 `timed out waiting for verdict`）；同次 core job 已通过，attempt 2 用同一份代码重跑通过。
- 根因：`scripts/smoke.mjs` 的第一探直接读 `document.getElementById("done").textContent`；CDP page target 可能先于 `smoke.html` 解析出现，`#done` 尚未存在，`evaluate()` 抛异常后脚本直接 `exit 1`，不重试。属测试脚本加载竞态，不是引擎回归。
- 修复：`931c682 fix(ci): retry smoke probe until #done is parsed` 把探测表达式改为 IIFE；`#done` 为 `null` 时按“仍在加载”处理，250 ms 后重试。正常路径与超时行为不变。
- 本地复验（2026-11-29）：串行 30/30 + 3/3 通过；8 路并发 24 次中修复前 1 次失败（与 CI 同报错），修复后 32/32 通过；`bash scripts/build-playground.sh && node scripts/smoke.mjs` = `SMOKE PASS`。
- 线上：CI run `46210757613` success（core + smoke，attempt 1），Pages run `46210757612` success；`931c682` 的 commit check-runs（core/smoke/deploy/build）全 success。判分时仍可按 §6 对照 main 上最近两次 Actions 运行。
- 范围：仅 `scripts/smoke.mjs`（+6/−2）；引擎、语料与其他脚本未改。
