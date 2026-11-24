# Excel 函数目录与 M10 分母（W0）

- 钉死环境：桌面 Excel 2024 / 2611 / Build 20625 / 16.0.20625.20108（zh-CN）。
- 官方候选：Microsoft Support「Excel functions (alphabetical)」，520 个英文函数名
  （含兼容函数与带点号的现代函数；页面拼写 `BETA.INVN` 按实际函数名校正为 `BETA.INV`）。
- 实机判定：`corpus/probes/catalog.tsv` 逐条执行 `=NAME()`。已知函数因缺少必填参数被
  Excel 拒绝写入（HRESULT `0x800A03EC`），未知函数被接受并计算为 `#NAME?`；两者分别作为
  “已注册”与“未注册”证据，不把拒录当作未注册。

## 结果

| 项 | 数量 |
| --- | ---: |
| 官方目录候选 | 520 |
| 钉死版本已注册 | 508 |
| 官方目录但钉死版本未注册 | 12 |
| 当前已实现 | 69 |
| **M10 剩余分母** | **439** |

未注册 12 项：`DETECTLANGUAGE`、`EUROCONVERT`、`GROUPBY`、`JIS`、`PERCENTOF`、`PIVOTBY`、
`REGEXEXTRACT`、`REGEXREPLACE`、`REGEXTEST`、`TRANSLATE`、`TRIMRANGE`、`TINV`。前 11 项由
`=NAME()` 直接得到 `#NAME?`；`TINV` 的空括号调用被 Excel 拒录，但有效形式 `=TINV` 返回
`#NAME?`，补充探针据此判定为未注册。它们不进入 M10 分母，原始结果保留在
`corpus/probes/catalog.results.json` 与 `corpus/probes/w6.results.json`。

## 波次与三分

`corpus/spec/catalog.tsv` 是机器可读目录：`name/category/official_status/excel_probe/
implemented/classification/wave`。

| 波次 | 剩余函数 | 范围 |
| --- | ---: | --- |
| W1 | 113 | 统计、查找与引用 |
| W2 | 48 | 文本、逻辑、信息 |
| W3 | 119 | 数学、三角、工程 |
| W4 | 73 | 日期、财务 |
| W5 | 23 | 数组形态、LAMBDA 族 |
| W6 | 63 | 数据库、兼容、Web/Cube/加载项余项 |

初始三分：421 个纯计算、2 个随机性质（`RAND`/`RANDBETWEEN`）、17 个降级候选
（CUBE*、RTD、WEBSERVICE、STOCKHISTORY、IMAGE、FILTERXML、ENCODEURL、HYPERLINK、
GETPIVOTDATA、CALL、REGISTER.ID）。降级候选必须逐项 ADR 与探针证据；纯计算函数不得因
实现难度降级。每个已注册函数至少 15 条真实答案键，随机函数按 ADR 0011 性质桶。

## 证据

- 官方来源：<https://support.microsoft.com/en-us/excel/excel-functions-alphabetical>
- 探针规格 SHA-256：`71a466ee3051e017fb74d7cd0904a889e434d57d563382ad0228cda4c89ebe16`
- 探针结果 SHA-256：`d0eb0663a3e107e5773de9d6d462e1f2fce766e6499a33ad81107d5d82840ce6`
- 版本指纹 SHA-256：`dfe0a2fbbcd8cf885b7a990417b46c955cba27e522091a683964db8a29f129ad`
- 目录 SHA-256：`25ed7196c4c1fc7dca263b02bb11dde4b5f54baea16f73c73e163556cbfdf8fd`
