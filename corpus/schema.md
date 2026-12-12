# 答案键语料 Schema（mooncalc-corpus/1，M1 冻结）

`mooncalc-corpus/1` 的 JSON 结构保持不变；多工作表、整列/整行与定义名称、M9 数组/交集批
都是**向后兼容的增量扩展**：新增可选的 spec 第 7 列 `names`、record 字段 `names`、
`anchor`、`array`，grid 键允许 `SHEET!A1` 形态，`expected` 允许 `range` 形态。旧 9 个
`corpus/cases/*.json` 仍由同一生成器产出，字节不变；M9 数组批由 COM 探针生成器单独产出。

## JSON 文件格式（corpus/cases/*.json，由真实 Excel 生成）

```json
{
  "schema": "mooncalc-corpus/1",
  "records": [
    {
      "id": "math-round-0007",
      "formula": "=ROUND(A1,2)",
      "grid": {
        "A1": 2.675,
        "B2": "3",
        "C3": { "formula": "=B2*2" },
        "D4": { "error": "#N/A" },
        "E5": null
      },
      "now": 45000.5,
      "expected": { "type": "number", "value": 2.68 },
      "tags": ["math", "round", "boundary.float"],
      "source": "excel-desktop",
      "notes": ""
    },
    {
      "id": "refs-xsheet-0001",
      "formula": "=Data!A1",
      "grid": { "DATA!A1": 7 },
      "expected": { "type": "number", "value": 7 },
      "tags": ["xsheet", "cross-sheet"],
      "source": "excel-desktop",
      "notes": ""
    },
    {
      "id": "refs-names-0001",
      "formula": "=Rate",
      "grid": { "DATA!A1": 0.07 },
      "names": { "RATE": "Data!$A$1" },
      "expected": { "type": "number", "value": 0.07 },
      "tags": ["names", "defined-name"],
      "source": "excel-desktop",
      "notes": ""
    },
    {
      "id": "arrays-intersect-0003",
      "formula": "=A1:B2 B2:C3",
      "grid": { "A1": 1, "B2": 5, "C3": 9 },
      "anchor": "B2",
      "array": { "kind": "dynamic", "anchor": "B2", "rows": 2, "cols": 1 },
      "expected": { "type": "range", "rows": 2, "cols": 1, "values": [
        { "type": "number", "value": 5 },
        { "type": "number", "value": 8 }
      ] },
      "tags": ["probe", "dynamic", "intersection"],
      "source": "excel-desktop",
      "notes": ""
    }
  ]
}
```

### grid 键（多工作表）

- 键形态：`SHEET!A1`、`[Book.xlsx]SHEET!A1` 或裸 `A1`。外部工作簿是宿主注入的网格命名空间，核心不做 IO。
- 裸地址 = **主临时表**（生成器本次运行创建的 `MC_Temp_hhmmss`）。答案格 `ZZ1` 与时钟
  辅助格 `ZY1` 永远在主临时表，因此被测公式里的裸引用指向主表、引用其他表必须写全名
  （Excel 语义自动如此）。
- 拆分按**最后一个** `!`：`SHEET` 可以含空格，Excel 引号写法 `'My Sheet'!A1` 也接受
  （解引号并把 `''` 还原为 `'`）。地址部分必须是 A1 形（列字母+行号，不含 `$`）。
- **归一化**：主临时表上的格（裸键或显式写主临时表名）一律输出为裸 `A1`；其他表输出为
  `SHEET!A1`，表名按 ASCII-only 大写（不使用区域相关的 `UCase`，非 ASCII 表名原样保留），
  地址部分同样大写。归一化后同一地址重复出现的用例整体 skip。
- 地址上限：**每个表** A1:H20。整列引用限 A:H；整行引用行号 ≥ 2（主表第 1 行有
  `ZZ1`/`ZY1` 辅助格，避免自引用）。

### Grid 元数据（M11，向后兼容可选成员）

| 字段 | 形态 | 含义 |
| --- | --- | --- |
| `sheetOrder` | 字符串数组 | 工作表标签顺序；3D 引用严格按此顺序展开 |
| `referenceStyle` | `"a1"` / `"r1c1"` | 公式引用风格，缺省 `a1`；R1C1 相对引用按公式宿主格解析 |
| `date1904` | 布尔 | 1904 日期系统开关，缺省 `false`；日期偏移语义见 M13 |
| `names` | 对象 | 工作簿级 `NAME` 或工作表级 `SHEET!NAME` → 引用文本 |
| `webResponses` | 对象 | URL → 响应文本的宿主注入映射；`WEBSERVICE` 只查此映射，核心不访问网络 |
| `pivotCaches` | 对象数组 | 确定性透视缓存注入；字段见下节 |

外部链接使用 `[Book.xlsx]SHEET!A1` 网格键注入源工作簿缓存值；缺少对应键时按真实 Excel
返回 `#REF!`。M11 探针还裁定：外部工作簿存在但所引工作表不存在时，Excel 2024 回退到
该外部工作簿的首个可用表，引擎复刻该行为并记录。

### 宿主服务注入（R4，零 IO）

`webResponses` 是精确 URL 键映射；未注入或未命中时 `WEBSERVICE` 按实机离线探针返回
`#VALUE!`。注入成功只代表宿主承诺该 URL 的响应内容，不冒充 Excel 网络答案键。

`pivotCaches` 每项形如：

```json
{
  "anchor": "E1", "rows": 4, "cols": 2,
  "source": [["Region", "Product", "Sales"], ["East", "Apple", 10]],
  "fields": [
    {"name": "Region", "role": "row"},
    {"name": "Product", "role": "source"},
    {"name": "Sales", "role": "data"}
  ],
  "data_field": "Sales", "caption": "Sum of Sales", "aggregation": "sum"
}
```

`anchor` 限定透视表区域，`rows`/`cols` 是该区域尺寸；`source` 首行是字段名，后续行是缓存记录。
字段 `role` 可为 `row`/`column`/`page`/`source`/`data`；聚合为 `sum`/`count`/`average`/`min`/`max`。
`GETPIVOTDATA` 的数据字段名与 caption 匹配不区分 ASCII 大小写，字段/项精确匹配（项文本不区分
ASCII 大小写，无通配符），锚点必须落在注入区域，缺缓存/字段/项返回 `#REF!`。活透视表答案键由
`probe_pivot.ps1` 在真实 Excel 上生成后转换为该确定性缓存契约。

### 单元格编码（grid 的值）

| 形态 | 含义 |
| --- | --- |
| JSON 数字 | 数值单元格 |
| JSON 字符串 | 文本单元格（含文本型数字，如 `"3"`） |
| `true` / `false` | 布尔单元格 |
| `null` | 空白单元格 |
| `{"formula": "=..."}` | 公式单元格 |
| `{"error": "#N/A"}` | 错误值单元格（8 种之一，含 `#SPILL!`） |

### expected 编码

标量：`{"type": "number|text|bool|error|blank", "value": ...}`：
number→JSON 数字；text→字符串；bool→true/false；error→错误名字符串；blank→null。

数组（M9）：`{"type":"range","rows":R,"cols":C,"values":[...]}`，`values` 为行主序
标量对象（同上），长度必须等于 `R*C`；嵌套 range 拒绝。数组记录可带顶层 `anchor`
（普通公式的宿主格）与 `array` 元数据。

### 数组/CSE/动态字段（M9）

| 字段 | 形态 | 含义 |
| --- | --- | --- |
| `anchor` | `"B2"` / `"SHEET!B2"` | 普通公式的宿主格；缺省按 `ZZ1`（旧契约） |
| `array.kind` | `"cse"` / `"dynamic"` | CSE 多格 / 动态数组 |
| `array.anchor` | 地址 | 数组锚点（CSE 左上角；动态公式格） |
| `array.rows` / `array.cols` | 正整数 | CSE 选区；动态结果形状 |
| `setupArrays` | 对象数组（M9.1） | 在求主公式前构造多个数组锚点；每项 `{kind, anchor, formula, rows, cols}`，`kind` 为 `"cse"`（`rows`×`cols` 选区，必须 >0）或 `"dynamic"`（`rows`/`cols` 为 0，形状由求值决定） |
| `property` | 对象（M12） | 随机函数性质断言；存在时精确 `expected` 只作占位，判定以性质为准。当前 `kind="random-range"`，字段 `min`、`max`、`max_inclusive`、`integer`、可空 `mean_min`/`mean_max`、`min_unique`；见 ADR 0011 |

普通网格公式仍用 `formula` + `grid`；`array` 记录由 bench 的 `actual_for_array`
构造 `ArrayLayout` 后调用 `recalc_arrays`，与普通记录走同一套桶规则；带
`setupArrays` 的记录由 `actual_with_setup_arrays` 先构造多锚点布局（setup 写数组
锚点，主公式按 `array` 元数据或普通网格公式插入），再调用 `recalc_arrays`。

### 字段说明

- `now`：可选。注入时钟（Excel 序列日，含小数）。TODAY/NOW 用例必填，
  由生成器在计算后立即捕获当时 `Now` 序列值，tags 含 `clock`。
- `iter`：可选。迭代计算设置 `{"max_iterations":N,"max_change":C}`；缺失 = 迭代关闭
  （Excel 默认）。由 spec 可选第 6 列生成，bench 走 `eval_formula_iterative`。
  无 `iter` 列的用例计算时也会显式关闭迭代（读取答案后还原），保证自引用环用例
  观察到的始终是 Excel 默认行为。
- `names`：可选。仅当 spec 第 7 列声明了定义名称时出现，
  `{"NAME":"Ref",...}`：工作簿级键为名称，工作表级键为 `SHEET!NAME`；键按 ASCII 大写归一，值为引用文本。
- `tags`：族名 + 边界类别；`clock` 标签的记录允许配置容差（报告披露）。
- `property`：随机函数性质断言（可选）。记录仍计入总分母；通过桶为
  `random-property`，失败桶为 `random-property-mismatch`，不混入 `match`。
- `source`：权威 `corpus/cases/*.json` 必须为 `excel-desktop`。`manual` 只允许出现在
  `corpus/provisional/` 等过渡目录，不得进入权威分母或函数覆盖。

## 用例规格 TSV（corpus/spec/*.tsv，AI 编写，Excel 填期望值）

制表符分隔 5 列，首行表头 `id	formula	grid	now	tags`；可选第 6 列 `iter`，
可选第 7 列 `names`（无 iter/names 时留空字段占位）：

```
id	formula	grid	now	tags	iter	names
```

- `formula`：含前导 `=`，写入主临时表 `ZZ1`。
- `grid`：单元格以 `|` 分隔，每格 `ADDR=spec`，`ADDR` 见上文 grid 键规则；spec 形态：
  - 裸数字（不变式小数点），如 `2.675`
  - `t:文本`（文本型数字写 `t:3`）
  - `b:1` / `b:0`（布尔）
  - `e:#N/A`（错误值）
  - `f:=公式`（公式单元格）
  - `blank`（空白）
- `now`：空（不注入）或 `capture`（生成器在同一重算中经 `=NOW()` 辅助格捕获序列值；恢复时转为 15 位十进制写入 `now`）。
- `tags`：逗号分隔。
- `iter`（可选第 6 列）：`最大次数:最大变化`（如 `100:0.001`），空 = 迭代关闭。
  生成器对该用例临时启用 `Application.Iteration/MaxIterations/MaxChange`
  （并抑制循环引用弹窗），读取答案后立即还原；record 追加 `iter` 字段。
- `names`（可选第 7 列）：`Name1=Ref1|Name2=Ref2`。计算前以
  `ThisWorkbook.Names.Add` 加入工作簿（同名先删再加，比较不区分大小写），读取答案后
  全部删除；record 追加 `names` 字段。名称规则 `[A-Za-z_][A-Za-z0-9_]*`，且不得是
  单元格引用形（`A1`、`AB12`）或 R/C 引用形（`R1C1`），同名重复（大小写不敏感）也
  拒绝。未限定表名的引用（`$B$1`）绑定主临时表（生成器在加名称前激活主表）。
- 限制：文本值不得含 `|` 或制表符；网格地址见上文上限。

### 用例被跳过（skip）

单条用例不合法时**不中止整批**：该用例不写入 `cases/*.json`，而是在
`cases/<name>.skipped.txt` 记录一行 `id` 或 `id<TAB>原因`。会触发 skip 的情况：

- grid 键无法解析（空表名、地址不是 A1 形、缺 `=`）；
- 归一化后同一地址重复；
- 表名非法（长度不在 1..31、含 `: \ / ? * [ ] !`、含控制字符、首尾单引号）；
- 表名与工作簿中已有工作表冲突（主临时表名视为主表，不算冲突）；
- 定义名称非法 / 名称重复 / 同名已存在于工作簿且无法替换；
- Excel 在写入公式或计算时拒绝该用例（`excel-rejected: 错误号 描述`）。

新建的临时工作表与定义名称在正常、skip、错误三条路径上都会被删除/还原。

### 探针处置账（S3）

`corpus/dispositions/*.json` 与答案键目录分离，避免被 bench 当作 `mooncalc-corpus/1`
读取。每条 entered≠None 但未转入答案键的探针必须逐条登记：

```json
{
  "schema": "mooncalc-probe-dispositions/1",
  "records": [{
    "id": "probe-id",
    "source": "batch.results.json",
    "category": "clarification",
    "reason": "仅用于裁定语义；对应权威键已在具名批次",
    "evidence": ["batch.results.json"]
  }]
}
```

`category` 当前为 `clarification`、`stability-repeat`、`covered-elsewhere`、
`non-stationary`、`duplicate-id`、`excel-rejected`、`spec-rejected`、`documented-divergence`。证据型类别必须给出真实
文件且文件含该 id 或对应性质断言；`documented-divergence` 必须引用 ADR/PROVENANCE 的书面分歧；`covered-elsewhere` 可改为 `case_ids` 指向已存在答案键；
`excel-rejected` 必须对回 results 的全部运行 `entered=None`；`spec-rejected` 必须引用真实历史
VBA spec 行。随机 `property` 只允许 RAND/RANDBETWEEN/RANDARRAY（可被 INT 等确定运算包裹），
不得用于确定函数。`corpus/FROZEN-OUTPUTS.json` 同时保存全部 cases 文件路径与 SHA-256，
审计拒绝任何字节重排或内容篡改。freeze/spec/locale manifest 的自身 SHA-256 另由审计脚本
钉死，重签 manifest 不能绕过信任根；历史 spec fallback 只接受 manifest 内的文件且 generator
SHA 同时匹配。`covered-elsewhere` 在
disposition JSON 中使用 `case_ids` 字段；在 skipped TSV 的原因文本中必须写
`case_ids=[id1,id2]`，审计逐个验证真实存在。probe→case 校验按
`source + id + formula + grid + expected` 精确匹配；数组 anchor/setupArrays 与随机 property
分别校验，不允许裸 id 或后缀别名跨来源串账。同一 id 在不同 source 重复出现时按
`(source,id)` 去重，不伪造全局唯一性。

### 数组 / SEQUENCE 批（独立生成器）

数组/交集/并集/`@`/CSE/动态 spill/spill 引用记录由 `corpus/probes/arrays.tsv` 与
`corpus/probes/spill_ref.tsv` 驱动，SEQUENCE 记录由 `corpus/probes/sequence.tsv` 驱动，经
`corpus/probes/run_probes.ps1` 在真实桌面 Excel 上逐条写入并读取（`Range.Formula` /
`Formula2` / `FormulaArray`），再由 `corpus/probes/arrays_to_corpus.py` /
`sequence_to_corpus.py` **只读取** `*.results.json` 转成 `mooncalc-corpus/1`（不计算期望值）。
v3 生成器另写 `<OutPath>.meta.json` 版本指纹。来源、版本、SHA-256
与排除项见 `corpus/cases/PROVENANCE.md`。

#### M10–M14 探针运行器（v5.1）

`corpus/probes/run_probes3.ps1` 每条新建工作簿，TSV 为 7 列，第 8 列可选 JSON：
`{sheets,hostSheet,names,date1904,r1c1,external,iter}`。`mode` 支持 `normal`/`dynamic`/`cse`；
v5.1 新增 `evaluate`，用 `Application.Evaluate` 裁定 Excel 拒绝写入单元格但可求值的宿主函数。
`iter` 为 `{max_iterations,max_change}`，每条用例在 `finally` 中还原 Excel 迭代设置。
v5.1 的结果 sidecar 记录 runner 版本、Build 20625、规格/结果 SHA-256；历史 v5 批次保留原标签与
当时 SHA，当前磁盘 v5 字节已变化，不能据当前运行器冒充历史批次的精确生成字节。

## 当前缺口（不是书面排除）

M11 的 3D 引用、工作表级定义名称、外部工作簿链接与 R1C1 opt-in 已由
`m11.json` 覆盖；省略实参语法已通用化，各函数默认语义随 M10 探针逐族裁定。
R1C1 的增量/explain 使用显式全量回退/`oversized` 披露；其余新引用形态进入依赖图。
数组/交集/并集/CSE/动态 spill/`SEQUENCE` 与 M12 动态函数已分别由历史批与
`dynamic.json` 覆盖。

## 比较策略（bench）

- **match**：默认精确相等（数值按 Double 精确比较，文本/布尔/错误按值）。
- **excel-precision**（通过、单列披露）：数值相对差 ≤1e-14。Excel/VBA 只能以 15 位
  有效数字序列化答案，该量级的差异是表征差而非行为差。
- **clock-tolerance**（通过、单列披露）：带 `clock` 标签的用例且数值**绝对差** ≤
  `--clock-tol`（默认 1e-6 天）。`now` 由生成器在同一重算中捕获，派生运算的尾差在容差内。
- **financial-solver-tolerance**（通过、单列披露）：仅 RATE/IRR/XIRR/YIELD/ODDFYIELD/CUMIPMT/CUMPRINC 标签，数值绝对差 ≤ 1e-8，用于 Excel 迭代财务求解器的实机精度；白名单、证据与桶边界测试见 ADR 0014。不放宽其他函数或容差外差异。
- **complex-precision**（通过、单列披露）：仅 `IM*` 复数函数文本，实部与虚部绝对差均 ≤1e-12；用于近零分量的跨库尾差，不放宽普通文本或实数比较（ADR 0013）。
- **bessel-legacy-approximation**（通过、单列披露）：仅顶层 `BESSELI`/`BESSELJ`/`BESSELK`/`BESSELY` 调用，数值相对差 ≤1e-6，用于 Excel 自身低阶 Bessel 近似的实机精度（实测最大 4.728e-07）；白名单、逐键真值表与桶边界测试见 ADR 0026。不放宽嵌套调用、其他函数或容差外差异。
- **numeric-tolerance**（失败）：相对差介于 1e-14 与 `--tol`（默认 1e-9）之间，单独归因。
- 报告披露各桶计数与逐条失败（expected/actual）。
