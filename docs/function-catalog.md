# Excel 函数目录与 M10 分母（W0）

- 钉死环境：桌面 Excel 2024 / 2611 / Build 20625 / 16.0.20625.20142（zh-CN；ADR 0015）。
- 官方候选：Microsoft Support「Excel functions (alphabetical)」与 2611 实机注册复核，521 个英文函数名
  （含兼容函数与带点号的现代函数；页面拼写 `BETA.INVN` 按实际函数名校正为 `BETA.INV`）。
- 实机判定：`corpus/probes/catalog.tsv` 逐条执行 `=NAME()`。已知函数因缺少必填参数被
  Excel 拒绝写入（HRESULT `0x800A03EC`），未知函数被接受并计算为 `#NAME?`；两者分别作为
  “已注册”与“未注册”证据，不把拒录当作未注册。

## 结果

| 项 | 数量 |
| --- | ---: |
| 官方目录候选 | 521 |
| 钉死版本已注册 | 510 |
| 官方目录但钉死版本未注册 | 11 |
| 当前已实现 | 498 |
| 书面降级 | 12 |
| **历史 M10 新增分母（已收口）** | **440** |
| 当前未实现且未降级 | 0 |

未注册 11 项：`DETECTLANGUAGE`、`EUROCONVERT`、`GROUPBY`、`JIS`、`PERCENTOF`、`PIVOTBY`、
`REGEXEXTRACT`、`REGEXREPLACE`、`REGEXTEST`、`TRANSLATE`、`TRIMRANGE`。SINGLE 已由 M33 的
17 条实机答案键复核为 registered/implemented；TINV 已由 R3 的
44 条有效两参数/尾部探针纠正为 registered/implemented；`=TINV` 名称探针与三参数拒录不再作为
未注册证据。原始结果保留在 `corpus/probes/catalog.results.json`、`w6.results.json` 与
`tinv.results.json`。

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
| W6 | 64 | 数据库、兼容、Web/Cube/加载项余项 |

R4 复审后：12 项书面降级，WEBSERVICE/GETPIVOTDATA 为宿主注入实现，
ENCODEURL/FILTERXML/HYPERLINK 为本地实现。每个已注册函数至少 15 条真实答案键，随机函数按
ADR 0011 性质桶；降级项按 ADR 0012 每项至少 1 条稳定行为键。

## 证据

- 官方来源：<https://support.microsoft.com/en-us/excel/excel-functions-alphabetical>
- 探针规格 SHA-256：`71a466ee3051e017fb74d7cd0904a889e434d57d563382ad0228cda4c89ebe16`
- 探针结果 SHA-256：`d0eb0663a3e107e5773de9d6d462e1f2fce766e6499a33ad81107d5d82840ce6`
- 版本指纹 SHA-256：`dfe0a2fbbcd8cf885b7a990417b46c955cba27e522091a683964db8a29f129ad`
- 收口目录 SHA-256：`8dac6a74c2e0f17b7d3257bf0e70508e2ddb86e31961feb13098654b3db846be`
