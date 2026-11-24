# ADR 0012：离线宿主依赖函数的书面降级

- 状态：已接受（2026-11-24）
- 关联：ADR 0009 的合法降级通道、ADR 0010 的 Excel 2611 标准

## 背景

M10 W6 在钉死版本上对宿主依赖函数执行了真实探针（`corpus/probes/w6.results.json`）。
MoonCalc 的核心承诺是零 IO、可编译到 native/wasm-gc，不能访问 COM 加载项、OLAP
Data Model、RTD 服务器、PivotTable 对象或网络服务。完整符合性端点允许对“无法离线赋予
意义”的函数逐项书面降级，但禁止因实现难度降级纯计算函数。

## 决定

以下 14 项书面降级；它们在普通离线网格中的错误行为按探针复刻，不伪造宿主成功结果：

| 函数 | 探针证据 | 离线行为 |
| --- | --- | --- |
| CALL | 缺少已注册过程，Excel 拒绝录入 | `#NAME?` |
| REGISTER.ID | 无加载项/COM 注册项，Excel 拒绝录入 | `#NAME?` |
| CUBEKPIMEMBER | 无 Data Model 连接 | `#VALUE!` |
| CUBEMEMBER | 无 Data Model 连接/成员 | `#N/A` |
| CUBEMEMBERPROPERTY | 无 Data Model 连接/成员属性，Excel 拒绝录入 | `#NAME?` |
| CUBERANKEDMEMBER | 无 Data Model 集合/排名 | `#N/A` |
| CUBESET | 无 Data Model 连接/集合 | `#N/A` |
| CUBESETCOUNT | 无 Data Model 集合 | `#N/A` |
| CUBEVALUE | 无 Data Model 度量 | `#N/A` |
| GETPIVOTDATA | 普通网格无 PivotTable | `#REF!` |
| IMAGE | 宿主禁止/无法取得图像 | `#BLOCKED!`；非法参数 `#VALUE!` |
| RTD | 无已注册 RealTimeData 服务器 | `#N/A` |
| STOCKHISTORY | 无在线行情数据 | `#GETTING_DATA`；非法参数 `#VALUE!` |
| WEBSERVICE | 离线 HTTP 不可用 | `#VALUE!` |

`ENCODEURL`、`FILTERXML`、`HYPERLINK` 虽然官方目录归入 Web/宿主相关类别，但字符串编码、
XML/XPath 结果与超链接友好名均可离线计算，因此**不降级**，按 W6 答案键实现。

## 边界

- 降级只覆盖普通离线网格的缺失资源行为，不声称实现宿主成功路径。
- 未来可增加同步 `HostServices` 注入接口；现有 API 保持兼容，核心仍不做 IO。
- `#BLOCKED!` 与 `#GETTING_DATA` 作为公式错误值纳入值模型；COM 错误码
  `-2146826237`/`-2146826241` 在转换器归一为这两个名称。
- M14 汇总报告必须列出本 ADR 与 14 项函数，不得把它们混入“已实现”数量。

## 参考

- [Excel IMAGE 函数与 #BLOCKED!](https://support.microsoft.com/office/7e112975-5e52-4f2a-b9da-1d913d51f5d5)
- [Excel ERROR.TYPE 错误值编号](https://exceljet.net/functions/errortype-function)
- 本机实机证据：`corpus/probes/w6.results.json`（Excel 2611 / Build 20625）。
