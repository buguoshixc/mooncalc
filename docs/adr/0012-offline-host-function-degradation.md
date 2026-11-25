# ADR 0012：离线宿主依赖函数的注入实现与书面降级

- 状态：已接受（2026-11-24 初稿；2026-11-25 R4 复审重写）
- 关联：ADR 0009 的合法降级通道、ADR 0010 的 Excel 2611 标准
- 证据：`corpus/probes/host_offline1..3.results.json`、`webservice_offline.results.json`、
  `getpivotdata_offline.results.json`、`pivot_live.results.json`（均为 Build 20625 / 16.0.20625.20108）

## 背景

MoonCalc 核心只接受内存网格与宿主注入，不访问网络、COM、加载项、OLAP Data Model、RTD 服务器或
PivotTable 对象。完整符合性端点允许逐项书面降级，但禁止因实现难度降级纯计算函数，也禁止把
缺少宿主资源的错误行为误写成 `#NAME?`。

R4 在真实 Excel 2611 上对 35 条宿主函数探针串行运行三次，逐条比较结果；所有保留键三次一致。
`Range.Formula` 拒绝 CALL/REGISTER.ID/CUBEMEMBERPROPERTY，但 `Application.Evaluate` 在新建工作簿
上下文稳定返回 `#VALUE!`，因此采用 v5.1 的 `evaluate` 模式生成答案键，不把拒录或推断的
`#NAME?` 当作函数语义。

## 决定

### 1. 默认实现为确定性宿主注入的两项

| 函数 | 无注入的实机离线行为 | 注入契约 | 成功路径 |
| --- | --- | --- | --- |
| WEBSERVICE | `#VALUE!`；参数错误按 Excel 传播 | `Grid.webResponses: URL -> text` | 精确 URL 命中返回文本；未命中 `#VALUE!` |
| GETPIVOTDATA | `#REF!`；数据字段/锚点直接错误按 Excel 传播 | `Grid.pivotCaches`：源记录、字段角色、数据字段/caption、聚合、锚点区域 | 纯计算求和/计数/平均/最小/最大；字段名与项文本 ASCII 大小写不敏感，无通配符 |

GETPIVOTDATA 的活透视表探针裁定：`Sum of Sales` 与源字段 `Sales` 均可用；`Region=East` 返回 30，
`Region=West` 返回 70，无项返回总计 150；锚点 E1、E2、F1、E4 均在同一透视区域内有效，A1 在
区域外返回 `#REF!`；缺字段/项、`E*` 通配、非透视字段 Product、未知聚合均返回 `#REF!`。答案键由
`probe_pivot.ps1` 创建真实透视表生成，再转换为 `pivotCaches` 契约；注入语义不伪造网络或透视表
宿主成功结果。codec、CLI 网格 JSON 与 wasm 共用该契约，增量重算在注入变化时全量回退。

### 2. 其余 12 项书面降级

| 函数 | 稳定实机行为（答案键） | 本里程碑不注入成功路径的理由 | 未来注入路径 |
| --- | --- | --- | --- |
| CALL | `#VALUE!` | 任意加载项/XLM 过程调用是代码执行边界，不能作为纯数据函数默认启用 | 显式、允许列表式宿主过程调用器；禁止任意 URL/模块名直接执行 |
| REGISTER.ID | `#VALUE!` | 依赖真实加载项/COM 注册表与进程生命周期 | 宿主提供注册项快照与查询回调 |
| CUBEKPIMEMBER | `#VALUE!` | 需要工作簿 Data Model 连接与 KPI 元数据 | 只读 OLAP 模型/成员提供器 |
| CUBEMEMBER | `#N/A` | 需要 Data Model 连接与成员解析 | 只读成员解析器 |
| CUBEMEMBERPROPERTY | `#VALUE!` | 需要成员对象及属性元数据 | 成员属性提供器 |
| CUBERANKEDMEMBER | `#N/A` | 需要模型集合与排名上下文 | 集合/排名查询提供器 |
| CUBESET | `#N/A` | 需要 OLAP 集合表达式与模型状态 | 集合构造/解析提供器 |
| CUBESETCOUNT | `#N/A` | 需要集合对象句柄 | 与 CUBESET 共用的只读集合提供器 |
| CUBEVALUE | `#N/A` | 需要模型度量与切片上下文 | 只读度量查询提供器 |
| RTD | `#N/A` | 需要已注册 RealTimeData COM 服务器与实时主题 | 显式 topic 快照/订阅回调 |
| IMAGE | 空源 `#VALUE!` | 图像获取/解码与宿主显示策略不是公式纯计算 | 宿主注入图像 blob/元数据，核心只返回占位值或错误 |
| STOCKHISTORY | 非法 interval/参数分支 `#VALUE!` | 需要在线行情服务与时间序列可用性 | 宿主注入历史行情序列表 |

`IMAGE` 的有效网络源在冻结 W6 键为 `#BLOCKED!`，R4 重探中带 alt 的同形公式返回 `#VALUE!`，
两次结果冲突；`STOCKHISTORY` 的有效在线请求为 `#GETTING_DATA`。这三条（两条 IMAGE、一条
STOCKHISTORY）按 R3 规则作为环境依赖瞬态移出权威分母，历史结果保留并披露。稳定离线答案键
只保留空源/非法参数分支；引擎对应返回 `#VALUE!`。未注入的有效 IMAGE 源返回 `#BLOCKED!`，未注入的
默认 STOCKHISTORY 请求返回 `#GETTING_DATA`，它们是确定性占位，不作为网络成功或权威精确键。

### 3. 证据与豁免

- 12 个降级项各至少 1 条稳定离线答案键，共 32 条；满足“每项有证据、总体至少 15 条”的豁免纪律。
- 三次探针的版本、规格/结果 SHA-256 与逐条稳定性写入 `corpus/cases/PROVENANCE.md`。
- 降级项不计入“已实现”数；WEBSERVICE/GETPIVOTDATA 计入已实现，注入成功路径另有单测与活透视表答案键。
- 任何未来注入都必须保持核心零 IO、显式可选、codec/CLI/wasm 同步，并重新生成对应实机证据。

## 影响

- 目录分类从 14 项降级改为 **12 项降级 + 2 项宿主注入实现**；不再把 FILTERXML/ENCODEURL/HYPERLINK 列为降级。
- CALL/REGISTER.ID/CUBEMEMBERPROPERTY 的离线桩由推断的 `#NAME?` 改为实机裁定的 `#VALUE!`。
- `#BLOCKED!` 与 `#GETTING_DATA` 保留在值模型/codec 中；环境瞬态键与稳定错误键分开记账。
- M14 最终报告必须同时列出 12 项降级与 2 项注入实现，不能把二者混为同一类别。
