# 工具链核实记录（M0，2026-11-14）

> **当前验收工具链（2026-12-27）**：`moon 0.1.20261218 (6ec65ea 2026-12-18)` / **`moonc v1.0.0-rc3+59b6157b9 (2026-12-22)`** / `moonrun 0.1.20261218`，已满足赛事 `moonc >= 1.0.0-rc3` 要求。下方 M0 与 2026-11-28 的 rc1 记录仅作历史；最新复核见文末「2026-12-27 工具链复核：moonc 1.0.0-rc3」一节。
>
> **2026-12-09 后续复验**：Bessel 净室重写与 ADR 0026 收口后，双目标单测为 **379/379**（工具链版本未变）；下文「升级后复验」的 378/378 与 14,872 桶计数（当时 70 条 Bessel 键归 `excel-precision`）是 11-28 时点记录。

## 版本与安装

- 安装命令：`curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash`
- `moon version`：**0.1.20261104 (940aa18 2026-11-04)**，feature flags：`rr_moon_mod,rr_moon_pkg`（新格式清单）。
- 安装位置 `~/.moon`，core 随工具链捆绑；PATH 需含 `~/.moon/bin`（安装器已写入 ~/.bashrc，非交互 shell 需显式 export）。
- native 后端使用系统 gcc 15.2，构建正常。
- 依赖：`moonbitlang/x@0.5.7`（`moon add moonbitlang/x`），仅壳层使用其 `fs` 包。

## 清单格式（已实测）

- 模块清单为 `moon.mod`（新 DSL，非 json）；包清单为 `moon.pkg`。
- 包级目标限制：`supported_targets = "native"` / `"wasm-gc"`（目标集表达式，如 `+native+wasm-gc`）；模块与包声明取交集。
- 可执行包：`pkgtype(kind: "executable")`；导出库包：`pkgtype(kind: "foreign_library")` + `#export_name("符号名")`。
- 构建产物在 `_build/<target>/<profile>/build/<pkg>/`（不是 target/）。

## wasm-gc JS 互操作（spike 实测结论）

- web 包开启 `options(link: { "wasm-gc": { "use-js-builtin-string": true } })` 后，MoonBit `String` 即 JS 字符串，导出函数 `String -> String` 可被 JS 直接调用。
- 产物 wasm 有两类导入：
  1. `_` 命名空间的 global 字符串常量——**导入名即字符串值本身**；
  2. `wasm:js-string` 的函数（concat 等）。
- Node v26 实测：`instantiate` 的 `builtins`/`importedStringConstants` 选项未自动注入上述导入；**宿主需手动提供**（见 scripts/spike.mjs 的 loadMoonWasm：遍历 Module.imports，`_` global 以名字为值注入，`wasm:js-string` 用等价 JS 实现映射）。该加载器模式将复用于 playground。
- 核心包无 println、无 @fs/@sys → 无额外宿主导入。

## M6 实测：完整引擎的 js-string 依赖与冒烟方式

- 完整引擎（含 @json codec）比 spike 多一个 `wasm:js-string.fromCharCodeArray` 导入（来自 core 的 String/Array[Char] 转换与 StringBuilder，非业务代码可控）。其参数是 wasm GC 数组引用，**JS 无法读取，纯 JS polyfill 不可行**。
- 解法：`WebAssembly.compile(bytes, { builtins: ['js-string'] })` 让宿主原生提供全部 js-string 内建。Node v26 与 Playwright Chromium 均实测支持；playground/loader.js 先走原生路径，失败再回退 JS polyfill（仅覆盖不含 fromCharCodeArray 的模块，如 spike），并给出明确报错。
- headless 冒烟不能用 `--dump-dom`（不等 top-level await 模块）也不能用 `--virtual-time-budget`（虚拟时间在 wasm 编译/求值的真实 CPU 工作期间耗尽，DOM 提前倾倒）。scripts/smoke.mjs 改用 **CDP**：`--remote-debugging-port` + Node 内置 WebSocket 轮询 `Runtime.evaluate` 直到 `#done` 出裁决，零 npm 依赖。
- 交互验证同样走 CDP：预设切换、单元格编辑、错误面板均实测正确（错误传播 #DIV/0!、循环引用 0+警示、编辑后 120ms 防抖重算）。

## 已核实的 core API

- `@json.parse(StringView) -> Json raise ParseError`；`Json` 公开枚举 `Null | True | False | Number(Double, repr~ : String?) | String(String) | Array(Array[Json]) | Object(Map[String, Json])`；构造器 `Json::number/string/boolean/array/object/null`；`Json::stringify`。
- `@env.args() -> Array[String]`；`@env.exit(Int32) -> T`（退出码，无需 x/sys）。
- `@fs.read_file_to_string(String, encoding?~) -> String raise IOError`；`write_string_to_file`、`path_exists`、`read_dir`（x/fs，仅 cmd/main）。
- core 自带 `argparse` 包；本项目 CLI 参数手写解析（简单可控）。
- String 的常用方法在 `moonbitlang/core/builtin`（String 为 builtin 类型），实现文本函数时按 pkg.generated.mbti 核实。

## 待办核实（实现到对应功能时）

- builtin String 的大小写/裁剪/查找方法覆盖度（UPPER/LOWER/TRIM/FIND）。
- Double 的格式化能力（to_text 的 15 位有效数字规则）。
## 网络环境：GitHub 推送路由（2026-11-14 实测）

- 本 WSL2 环境 **github.com:443 被阻断**（TLS 连接被切断，curl 超时 HTTP 000）；`git push`/`git fetch` 走 origin 的 HTTPS URL 均失败。
- 可达路由：`api.github.com`（HTTPS 200，~0.3s）、`ssh.github.com:443` 与 `github.com:22`（TCP 通）。
- 解法：经 gh API 注册**仓库级 write deploy key**（`~/.ssh/mooncalc_deploy`，key id 169865712），用 `scripts/push.sh` 走 `ssh://git@ssh.github.com:443` 推送，commit SHA 完整保真；fetch 同样被阻断，脚本推送后手动同步 `refs/remotes/origin/main`。
- gh CLI 已认证（buguoshixc，repo scope），API 调用不受影响。

## 2026-11-28 工具链复核：moonc 1.0.0-rc1（赛事验收补齐，A1–A2）

- 升级命令（钉版本，无需 TTY）：`curl -fsSL https://cli.moonbitlang.cn/install/unix.sh | bash -s -- 1.0.0-rc1+3c0520448`；国际源 `cli.moonbitlang.com` 同版本同路径实测 200。`moon upgrade` 需要交互终端，本会话无 TTY，故走安装脚本钉版本路径。
- 版本核实（`https://cli.moonbitlang.cn/version.json`）：**moon 0.1.20261126 (ccd306a 2026-11-26)**、**moonc v1.0.0-rc1+3c0520448 (2026-11-26)**、moonrun 0.1.20261126；升级后 `moon update` 成功（registry index + symbols）。
- 发布目录以 **moonc 版本**命名而非 moon 版本：`binaries/<version>/moonbit-<target>.tar.gz` 与 `cores/core-<version>.tar.gz`；版本串里的 `+` 需转义为 `%2B`（安装脚本内部已做 `version=${version//+/%2B}`）。`0.1.20261126` 这类 moon 日期串在 CDN 上为 404。
- 旧工具链整目录备份 `~/.moon.bak-0.10.20`（421 MB），便于回退对照。
- CI：`ci.yml` 与 `pages.yml` 的 `MOONBIT_VERSION` 均钉为 `1.0.0-rc1+3c0520448`，安装步骤改为 `bash -s -- "$MOONBIT_VERSION"`；`ci.yml` 的 Verify 步骤断言 `moonc -v` 与 `MOONBIT_VERSION` 一致，不一致直接失败。

### 迁移点（moonc 1.0 的破坏性变更）

- `cmd/main/main.mbt`：`@sys.get_cli_args()` → `@env.args()`、`@sys.exit(n)` → `@env.exit(n)`（9 处）。`@env` 来自 core 包 `moonbitlang/core/env`，**native 下保留 argv[0]**，因此 `cmd/main/args.mbt` 用 `argv[1]` 取子命令的既有逻辑不变。
- `cmd/main/moon.pkg`：删除 `"moonbitlang/x/sys" @sys`，新增 `"moonbitlang/core/env" @env`（`moonbitlang/x/fs` 仍只由 IO 壳层使用）。
- `cmd/main/perf.mbt`：派生 `Show` 的 `to_string` 不再可当方法直接调用（`impl is no longer invocable as a method unless explicitly promoted via extend`），改为 `Show::to_string(o.value)`。
- 未变：`web/moon.pkg` 的 `use-js-builtin-string` 链接选项仍被接受；playground 的加载契约与 smoke 流程无需改动。

### 升级后复验（全部实跑，2026-11-28）

- `bash scripts/check.sh` → **ALL CHECKS PASS**：native 与 wasm-gc 均 **378/378**（冻结下限 350），测试清单、矩阵 `--check`、两项审计、守卫自测、零 IO grep 全绿。
- 带护栏 bench（`ulimit -v 4000000` + `timeout 900`）→ 退出 0、**no diffs**、14,872/14,872：match 13,846 + excel-precision 915 + financial-solver-tolerance 65 + random-property 41 + clock-tolerance 3 + surrogate-representation 1 + complex-precision 1；与旧工具链 0.10.20 的桶计数逐项一致。
- xlsx-demo **65/65**、array-demo **56/56**、headless smoke **39 PASS**、release perf **8 场景 OK**（`perf --cells 100000`）。
- 编译告警：新工具链 817 条（旧 852 条），全为 deprecated/stdlib 提示，不阻断门禁；未做大范围告警清理，以免引入与本迁移无关的语义风险。

## 2026-12-27 工具链复核：moonc 1.0.0-rc3（赛事门槛提升）

- 赛前指南要求 `moonc >= 1.0.0-rc3`。`https://cli.moonbitlang.cn/version.json` 当时给出：
  **`moon 0.1.20261218 (6ec65ea 2026-12-18)`**、**`moonc v1.0.0-rc3+59b6157b9 (2026-12-22)`**、
  `moonrun 0.1.20261218`。
- 安装（钉版本，非 TTY 可用）：

  ```bash
  curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash -s -- 1.0.0-rc3+59b6157b9
  moon update
  moon version   # moon 0.1.20261218 (6ec65ea 2026-12-18)
  moonc -v       # v1.0.0-rc3+59b6157b9 (2026-12-22)
  ```

- CI：`ci.yml` 与 `pages.yml` 的 `MOONBIT_VERSION` 均改为 `1.0.0-rc3+59b6157b9`；`ci.yml` 的
  Verify 步骤继续断言 `moonc -v` 与 `MOONBIT_VERSION` 一致，低于/高于或缓存命中错版本都会失败。

### rc3 破坏性变更与迁移

- rc3 移除了 `moonbitlang/core/json` 中 `Json` 的 `value` / `as_string` / `as_number` /
  `as_array` / `as_bool` / `as_object` 便捷访问器；仓库内共有 122 处调用（含测试与示例）。
- 新增 `src/codec/json_helpers.mbt`，以私有函数 `jget` / `json_string_opt` /
  `json_number_opt` / `json_array_opt` / `json_bool_opt` / `json_object_opt` 保持旧访问器
  “字段缺失或类型不符返回 `None`”的语义；codec、native CLI 与 xlsx-demo 的读取路径改为
  模式匹配/这些 helper。没有改动公式解析、求值、公开 API、错误语义或语料。
- 测试同步迁移：`src/codec/codec_test.mbt` 新增同语义的本地 JSON 访问 helper。
  `scripts/baseline-tests.txt` 中 **13 个测试体 + 2 个 helper** 因访问器机械替换而变，
  **379 个测试身份与断言数量不变**；另登记 10 个新 helper 声明。`check_test_inventory.py`
  内的基线 SHA、`corpus/PROVENANCE-REGISTRY.json`（两条旧哈希转入 `superseded`）以及
  `audit-corpus.py` / `audit-exclusions.py` 的注册表 pin 已同步；守卫自测仍为
  **126/126 caught**。

### 升级后复验（2026-12-27，全部实跑）

| 项 | 命令 | 结果 |
| --- | --- | --- |
| 门禁 | `bash scripts/check.sh` | **ALL CHECKS PASS**；native = wasm-gc = **379/379**；清单、矩阵、两个审计、零 IO 守卫、守卫自测（126/126）全绿 |
| 全量语料 | 带护栏 `bench --corpus corpus/cases --report /tmp/mooncalc-rc3-real.json --fail-under 1.0` | 退出 0、**no diffs**、**14,872/14,872**；报告与入库 `corpus/reports/real.json` 逐字节一致（SHA-256 `f4bdac203eb0db0e5dcf8693b2e2b5801d8921a51033ea3ce0fa6dd425ccfad5`） |
| xlsx-demo | `moon run examples/xlsx-demo --target native -- gen` / `run` | **65/65** |
| array-demo | `moon run examples/array-demo --target native -- gen` / `run` | **56/56** |
| headless smoke | `bash scripts/build-playground.sh` + `node scripts/smoke.mjs` | **39 PASS** |
| release perf | `moon build --target native --release` + `perf --cells 100000` | **8/8 场景 OK** |

桶计数不变：match 13,840 + excel-precision 851 + bessel-legacy-approximation 70 +
financial-solver-tolerance 65 + random-property 41 + clock-tolerance 3 +
surrogate-representation 1 + complex-precision 1 = **14,872**。

rc3 下 `moon check` 仍有 637 条既有 deprecated/stdlib 告警（0 errors），未在本迁移中做批量清理。

### 0.5.3 发布与安装验证

- 0.5.2 在 rc3 下不能作为“当前源码”重新发布（版本已存在，且其 codec 使用已移除的
  `Json` 访问器）；为避免消费者在 rc3 上安装旧源码失败，补发兼容版 **0.5.3**。
- `moon publish --dry-run`：`Check passed`、服务端 `202 Accepted`；正式 `moon publish`：
  退出 0、服务端 **`200 OK`**，包内含 `src/codec/json_helpers.mbt`、`NOTICE.md`、
  `NUMERICS-PROVENANCE.md`。
- `moon update && moon search mooncalc` 显示 **`buguoshixc/mooncalc@0.5.3`**；
  `moon view buguoshixc/mooncalc --versions` 首位为 0.5.3。
- 全新临时项目 `moon add buguoshixc/mooncalc@0.5.3` 后：
  - 根包最小示例输出 `Num(42)`；
  - 直接 import `buguoshixc/mooncalc/src/codec` 并调用 `evaluate_json` 输出
    `{"ok":true,"results":[{"target":"B1","value":{"type":"number","value":14},"circular":false}],"parse_errors":[],"graph":null}`。
  两条路径都在 native 上编译并运行通过，证明 rc3 下发布包本身可用（不只依赖 workspace 本地源码）。

### 2026-12-27 追加：CLI 集成、覆盖率与独立门禁

- 新增 `scripts/test-cli.py`（native 进程级集成）与 `scripts/coverage.py`（native 核心库行覆盖），并在 `.github/workflows/ci.yml` 的 `core` job 增加格式、检查、双目标构建、CLI 集成与覆盖率步骤。
- `moon check --target wasm-gc`、`moon build --target native`、`moon build --target wasm-gc`、`moon fmt --check cmd/main web facade.mbt` 均成功；`bash scripts/check.sh` = `ALL CHECKS PASS`（native = wasm-gc = 379/379，守卫 126/126）。
- `python3 scripts/test-cli.py` = **15/15 cases passed（32 commands）**；`python3 scripts/coverage.py` = **67.90%（14,082/20,738），下限 65%，PASS**。
- 格式门禁刻意限定在 `cmd/main`、`web`、`facade.mbt`：`src/engine/locale_names*.mbt`、`scripts/baseline-tests.txt`、`scripts/check_test_inventory.py` 的字节在 S5 溯源注册表中被钉住，全仓格式化需与正式 provenance 重签一起完成，不能作为本轮机械整改。
- CI run **52082064277**：`success`；core 5m01s，新增的格式门禁、独立 check/build、CLI 集成与覆盖率步骤均通过，coverage artifact 含 `67.90% PASS` 摘要与 76,272 字节完整日志
  （https://github.com/buguoshixc/mooncalc/actions/runs/52082064277 ）；
  Pages run **52082064250**：`success`
  （https://github.com/buguoshixc/mooncalc/actions/runs/52082064250 ）。

### 线上 CI、Pages 与仓库状态（提交 `f3ba519`）

- GitHub 仓库 `buguoshixc/mooncalc` 为 **PUBLIC**，默认分支 `main`，License 为 **MIT**；
  `main` 已包含 `f3ba519`（rc3 迁移 + 0.5.3）。
- CI run **52074511816**：**success**；`core` 6m17s、`smoke` 54s，两个 job 均通过
  （https://github.com/buguoshixc/mooncalc/actions/runs/52074511816 ）。
- Pages run **52074511760**：**success**；build 与 deploy job 均通过
  （https://github.com/buguoshixc/mooncalc/actions/runs/52074511760 ）。
- 在线 playground `https://buguoshixc.github.io/mooncalc/` 返回 200，`/web.wasm` 返回 200；
  线上 wasm 为 1,889,236 字节，SHA-256 `a836ce5d91de9e162a132f37ff33818240d172444d5fb64a11e6cd8de8fb5afb`，
  与本机 `playground/web.wasm` 一致。
- mooncakes 文档页 `https://mooncakes.io/docs/buguoshixc/mooncalc` 返回 200；
  `moon search mooncalc` 显示 `buguoshixc/mooncalc@0.5.3`。
