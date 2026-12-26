# 工具链核实记录（M0，2026-11-14）

> **当前验收工具链（2026-11-28）**：`moon 0.1.20261126` / **`moonc v1.0.0-rc1+3c0520448`**。下方 M0 记录仅作历史；最新复核见本文件「2026-11-28 工具链复核」一节。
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
