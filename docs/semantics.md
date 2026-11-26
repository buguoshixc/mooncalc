# MoonCalc 语义规范（v2：目标完整符合性，当前覆盖见里程碑）

本文档记录引擎**已实现**的语义与显式契约。凡与 Excel 可能有出入的条目集中在[语料裁定结果](#语料裁定结果m5excel-2024-已裁决)；实现位置以 `src/` 为准；本文随实现更新。引擎为 **MoonBit**（`src/**/*.mbt`）；`corpus/excel/generate_corpus.bas` 只是 Excel 侧答案键生成器。

## 值模型（src/value）

- `Value = Num(Double) | Text(String) | Bool | Err(XlError) | Blank | Range`。
- **Blank 与 Num(0) 严格区分**：空白格是 `Blank`，不是 0；参与运算/比较时按下方规则转换。
- **公式结果永不为真空白**：输出边界把 Blank 归一为 `Num(0)`（Excel 中 `=A1` 引用空白格得 0，公式格的 ISBLANK 恒为 FALSE）；`""` 是空文本不是空白。Blank 只作为网格输入状态存在。
- `Range` 行主序保留形状（rows×cols），并区分**引用通道**与**数组通道**：引用结果（`is_ref=true`）携带表名与左上角坐标，可参与交集/并集/隐式交集；数组结果（数组字面量、逐元素运算、CSE/动态数组）`is_ref=false`，没有可寻址的宿主矩形。并集用 `RangeValue.areas` 保留多区域与重复格。
- **标量上下文**（公式输出、二元/一元运算的操作数）按以下规则取值：引用 → 隐式交集；数组 → 左上角；并集 → `#VALUE!`；空白 → 0（仅输出边界）。隐式交集规则见「数组与交集/并集语义」。
- **11 种错误值**：`#DIV/0! #N/A #NAME? #NULL! #NUM! #REF! #VALUE! #SPILL! #CALC! #GETTING_DATA #BLOCKED!`；后两种用于宿主数据获取与资源策略阻断（ADR 0012）。
- 地址上限 XFD（16384 列）/ 1048576 行；`$` 绝对标记解析保真（v1 无复制填充场景）。
- **解析失败走独立通道**：`eval_formula` 返回 `Result[_, ParseError]`；网格重算把失败格记入 `parse_errors` 并使该格值为 `#VALUE!`，不混入正常结果。

## 解析器与优先级（src/syntax）

Excel 优先级（高→低）：

| 级 | 运算符 | 备注 |
|---|---|---|
| 85 | `#` 溢出后缀 | `D4#` 引用动态数组 spill 区域 |
| 80 | `:` 区域 | 仅 引用:引用；B2:A1 归一化为 A1:B2 |
| 78 | 空格交集 | 仅 引用 空格 引用；公共矩形，空 → `#NULL!` |
| 76 | `,` 并集 | 仅括号/聚合上下文；函数实参仍是逗号分隔 |
| 70 | `%` 后缀 | `50%` = 0.5 |
| 60 | 一元 `-` / `+` | **`-2^2 = 4`**（负号先于乘方）；**一元 `+` 是恒等运算**（`+"3"` = 文本 `"3"`、`+TRUE` = TRUE，不强制转换；只有一元 `-` 与 `%` 走数值转换） |
| 50 | `^` | **左结合：`2^3^2 = 64`** |
| 40 | `* /` | |
| 30 | `+ -` | |
| 20 | `&` | 文本连接 |
| 10 | `= <> < <= > >=` | |

- 字面量：数字/科学计数、字符串（`""` 转义）、TRUE/FALSE（大小写不敏感）、7 种错误字面量。
- **数字字面量按 Excel 录入精度存储**：最多 15 位有效十进制数字，超出部分直接置零（不四舍五入），如 `123456789012345678` 存为 `123456789012345000`。
- 形如引用但后随 `(` 的记号按函数名处理（如 `LOG10(` 不是单元格）；支持带点号的现代函数名与 `_xlfn.`/`_xlws.` 内部前缀归一。
- 前导 `=` 可有可无。
- **M8 起支持**：跨表引用 `Sheet1!A1`、带引号表名 `'My Sheet'!A1`（`''` 转义单引号）、工作簿级定义名称（`=Rate*2`）、整列/整行 `A:A`、`2:2` 及其组合 `Sheet1!A:B`。
- **M12 起支持**：数组字面量 `{1,2;3,4}`、空格交集、括号内逗号并集、`@` 显式交集、`#` 溢出运算符；`FILTER`/`SORT`/`SORTBY`/`UNIQUE`/`RANDARRAY` 与 `SEQUENCE` 支持省略/尾随实参。
- **M11 起支持**：3D 引用、工作表级定义名称、外部工作簿链接、显式 `referenceStyle="r1c1"`；函数调用省略实参语法通用化，默认语义由各函数实机探针裁定。
- **M15 起支持**：未加引号的数字开头表名及 3D 表名（如 `2024Data!A1`、`SUM(2024Data:2025Data!A1)`）；词法仅在后续 `!` 明确为表名时优先于数字/科学计数法。
- **当前公开缺口**：尚未覆盖的 locale/格式码；这些不是“验收范围外”。

### 公式限制（复刻 Excel，超限返回 ParseError）

| 限制 | 值 | 说明 |
|---|---|---|
| 公式长度 | ≤ 8192 | UTF-16 码元计数（与 Excel 公式栏一致；非 BMP 字符计 2） |
| 嵌套深度 | ≤ 64 | 括号、一元 `+`/`-`、函数调用共用同一深度计数 |
| 单元格地址 | 行 ≤ 1048576、列 ≤ 16384 | 越界地址按解析错误处理（`parse_addr` 返回 `None`） |

这两条限制同时是**不崩溃保证**：任何输入（含恶意构造的超长/超深公式）都只会得到
`ParseError` 或错误值，不会栈溢出。左结合二元链与一元链（含不计入嵌套深度的后缀
`%` 链）在求值期均按迭代折叠（`eval_binary` / `eval_expr` 的 Unary 分支收集算符脊
后自内向外折叠），因此 8192 字符内的长链（约 4000 项）在 native 与 wasm-gc
上均安全；求值顺序与「最左错误优先」传播语义与递归版完全一致。回归与确定性 fuzz
（xorshift32，随机记号汤 + 种子公式变异）见 `src/syntax/limits_test.mbt`、
`src/engine/robustness_test.mbt`。

## 核心引用语义（M8：跨表 / 定义名称 / 整列整行，src/value + src/engine/eval.mbt）

**键契约**：网格键为 `SHEET!A1`。表名归一为 ASCII 大写，单引号表名解 `''` 转义；**默认表用空表名＋裸键 `A1`**（旧网格/旧语料 1,169 条零改动）。表名 1–31 字符，禁 `: \ / ? * [ ] !`。`Value` 层提供 `sheet_key / split_key / valid_sheet_name / parse_qualified_addr / parse_column / parse_row`；CLI `--names` 与 codec 的 grid 保留成员 `names` 走同一契约。

**宿主表**：每个公式格在其所属表的上下文中求值——`cell_value` 按宿主键前缀设 `Ctx.current_sheet`；`Sheet(sheet, expr)` 包装器 save/set/restore；迭代计算与 explain 探针入口同样设置。因此 `Data!B1` 里的裸引用 `A1` 指 `Data!A1`，不是默认表。

**工作簿级与工作表级定义名称**：`Grid.names : Map[String,String]`。工作簿级键为 `NAME`，工作表级键为 `SHEET!NAME`（均 ASCII 大写）。求值优先当前表的局部名称，再回退工作簿级名称；局部名称体以定义表为宿主，工作簿级名称体以默认表为宿主。递归上限 32；环守卫键包含作用域，环上与未知名称均→`#NAME?`；名称体解析失败→`#VALUE!`。

**整列/整行**：`A:A` / `2:2` 按**该表 used-range**（`grid.cells` 中该表键的 min/max）展开，不静默截断；默认空表按 1 行×1 列；整列可与其他区域组合（`SUM(A:B)`）。M12 起区域值额外保留完整维度标记，`ROWS(A:A)`/`COLUMNS(2:2)` 返回 Excel 的 1,048,576/16,384，而聚合仍只遍历 used-range。非默认表由 `Grid.sheet_order` 声明存在时，即使没有单元格也按空白表处理（引用返回 0/TRUE/FALSE 等空白语义）；表序和网格均未声明的表才返回 `#REF!`。

**增量/解释联动**：`expr_refs` 解析限定引用、3D、外部链接与作用域名称（名称递归独立 visited＋深度帽）；整列/整行、名称环等不可枚举情形返回 `false` —— 增量重算退化为全量（`RecalcReport.full_fallback=true`），explain 退化为纯错误前驱链并标 `oversized`，均不静默丢前驱。`RecalcState` 持名称、表序、日期系统与引用风格快照，变化触发全量；R1C1 因宿主相关 AST 不缓存，增量/explain 直接走披露回退。

**已披露偏差**：外部工作簿存在但目标工作表缺失时，Excel 2024 回退到该工作簿首个可用表，引擎按 m11-ex012 复刻。空工作表与整轴 INDEX 的旧偏差已由 M16 关闭。

## 引用完整性（M11，真实 Excel 2611）

- **3D 引用**：`Start:Finish!A1` 按 `Grid.sheetOrder` 的标签顺序展开起止表之间的所有表；
  反向书写等价。聚合函数按多区域并集展开，直接标量输出为 `#REF!`；起止表不存在→`#NAME?`。
- **工作表级名称**：`SHEET!NAME` 或当前表裸 `NAME` 优先解析局部名称，再回退工作簿级；
  局部名称体继承定义表宿主。局部遮蔽、大小写不敏感、名称链与环均有答案键。
- **外部工作簿链接**：`[Book.xlsx]Sheet!A1` 使用网格键 `[BOOK.XLSX]SHEET!A1` 注入缓存值，
  核心不做 IO。工作簿缺失→`#REF!`；源表缺失时按 Excel 2024 回退到该源工作簿首个可用表。
- **R1C1**：仅 `Grid.referenceStyle="r1c1"` 时启用；`R1C1`/`RC`/`R[±n]C[±m]` 按公式宿主解析，
  `R1`/`C1` 表示整行/整列。A1 写法在 R1C1 模式按 Excel 返回 `#NAME?`。增量与 explain
  对 R1C1 显式全量回退/`oversized`，不静默丢失依赖。
- **省略实参**：解析器通用支持中置/尾随空位，以 `Lit(Blank)` 与空白单元格引用区分。
  已探针函数按各自默认处理：如 `SUM(1,,2)=3`、`ROUND(1.5,)=2`、`LEFT("abc",)=""`、
  `POWER(2,)=1`、`INDEX(A1:B2,1,)=#VALUE!`；其余函数随 M10 逐族探针。
- 语料 `corpus/cases/m11.json`：81 条（3D 16、作用域名称 16、省略实参 18、R1C1 15、
  外部链接 16）；1 条越界 R1C1 被 Excel 拒录，记 `m11.skipped.txt`。

## 强制转换（src/engine/coerce.mbt，唯一入口）

**locale 不变式**：小数点恒为 `.`；接受**严格千分位分组**（`"1,000"`）、**ISO 日期文本**（`YYYY-MM-DD` / `YYYY/M/D`，可带 ` HH:MM[:SS]`）与钉死 zh-CN 的 `YYYY年M月D日`；其余 locale 形式（货币符号、US 日期顺序如 `"11/14/2026"`、其他 locale 日期格式）一律 `#VALUE!`（不猜 locale）。

### to_number（算术运算、数值参数）

| 输入 | 结果 |
|---|---|
| Num | 原值 |
| Blank | 0 |
| Bool | TRUE→1，FALSE→0 |
| Text | 裁剪空白后按 Excel 文本→数字解析：可选符号；整数部分可带严格千分位（首组 1–3 位、其后每组恰好 3 位）；可选小数；可选科学计数；可选 `%`；或 ISO 日期/时间文本（转 Excel 序列日）。**解析结果再按 15 位有效数字录入精度截断**。失败 → `#VALUE!` |
| Err | 原样传播 |
| Range | 1×1 递归；否则 `#VALUE!` |

### to_text（`&`、文本参数）

| 输入 | 结果 |
|---|---|
| Num | **Excel General 隐式转换**：先四舍五入到 15 位有效数字；十进制指数在 −18..19 内用定点（整数补零、去尾零），超出用科学计数（尾数去尾零、指数 `E±n` 不补零）。例：`1E19&""`→`"10000000000000000000"`、`1E20&""`→`"1E+20"`、`SQRT(2)&""`→`"1.4142135623731"`、`1E-19&""`→`"1E-19"`。非有限值 → `#NUM!` |
| Text | 原值 |
| Bool | `"TRUE"` / `"FALSE"` |
| Blank | `""` |
| Err | 传播 |
| Range | 1×1 递归；否则 `#VALUE!` |

### to_bool（逻辑参数）

| 输入 | 结果 |
|---|---|
| Bool | 原值 |
| Num | ≠0 → TRUE |
| Blank | FALSE |
| Text | 仅 `"TRUE"`/`"FALSE"`（大小写不敏感）；其余 `#VALUE!` |
| Err | 传播 |
| Range | 1×1 递归；否则 `#VALUE!` |

## 比较排序（`=` `<` 等，**不强制转换**）

- 跨类型全序：**数字 < 文本 < 布尔**，故 `"1" = 1` → FALSE、`1 < "a"` → TRUE。
- 文本比较**大小写不敏感**、逐码点字典序（MoonBit 原生 String 比较是长度优先，已用自定义 lex_compare 替换）；大小写折叠用 Unicode 简单小写映射（BMP 查表），非 BMP 原样。
- Blank 与对方同化：对数字视为 0、对文本视为 `""`、对布尔视为 FALSE；Blank=Blank → TRUE。
- 错误值参与比较 → 传播（左先）。

## 引用 vs 字面量双通道

通道划分以**引用/字面量**为界，不是以单格/区域为界：单格引用 `A1` 同样走引用通道（实现上引用统一包成 1×1 Range，强制转换函数自动解包）。

- **字面量参数**走强制转换：`SUM("3",4) = 7`、`SUM(TRUE,1) = 2`。
- **引用参数**（含单格引用）：SUM/AVERAGE/MIN/MAX/MEDIAN/SUMPRODUCT 等忽略文本与布尔（不转换、不报错），故 `SUM(A1,4)`（A1 为文本）= 4、`AVERAGE(A1)`（A1 为文本）= `#DIV/0!`；**COUNT 只数数字**；**COUNTA 数一切非空**（含公式产生的 `""`）。
- **AND/OR 的引用参数**：数字格按 ≠0 参与、布尔格参与、**文本与空白忽略**；**字面量参数**：数字/布尔参与，文本 `TRUE`/`FALSE`（大小写不敏感）参与、其余文本忽略；**全部参数都没有逻辑值 → `#VALUE!`**（`AND(A1,A2)` 两格均为文本/空白时即如此）。
- 引用内的错误值传播（见下）；**例外**：COUNT 忽略错误参数（含字面量，`COUNT(#N/A) = 0`）、COUNTA 把错误参数计为非空（`COUNTA(#N/A) = 1`）；COUNTIF/SUMIF 的条件区域内错误格只是不匹配、不传播，criteria 参数为错误才传播；SUMIF 求和区域的错误格在被选中求和时传播。SUMPRODUCT 的直接错误参数传播。

## 错误传播与求值顺序

- 二元运算/急切函数：**从左到右最先出现的错误胜出**（`1/0 + #N/A` → `#DIV/0!`）。
- **惰性**：IF（只求值被选分支）、IFERROR（第一参数无错则不求值第二参数）。`IF(TRUE,1,1/0) = 1`。
- **急切**：AND/OR 及其余全部函数。`AND(TRUE,1/0)` → `#DIV/0!`。
- 未知函数 → `#NAME?`；参数个数不符 → `#VALUE!`（显式契约；Excel 实际在录入时拒绝，语料无法覆盖此差异）。

## 网格重算与循环引用（src/engine/eval.mbt）

- `eval_formula`（单公式）/ `eval_at`（单格）/ `recalc`（全网格）共享同一 DFS：引用递归 + cache 记忆化 + on_stack 环检测。
- **循环引用复刻 Excel 默认（迭代计算关闭）：环上每个单元格 = 0**，结果元数据 `circular: true`。
- 只标记 DFS 路径中的**环后缀**：`=D1+1` 自环的 D1 标 circular；依赖环的 `D2==D1+5` 得 5 且 circular=false（与 Excel 一致：依赖格拿到 0 继续算）。
- 无系统时钟：时钟经注入；随机函数使用核心随机源，同一输入不保证同一随机输出（Excel 易变函数语义），范围/形状按 ADR 0011 验收。

## 函数边界语义（当前 497 已实现＋12 书面降级）

### 逻辑（7）
IF / IFERROR / IFS / SWITCH 惰性；AND/OR 急切、引用参数见双通道（数字/布尔参与、文本空白忽略，无逻辑值 → `#VALUE!`）；NOT 走 to_bool。

- **IFS**：条件/值成对，逐条件 `to_bool`（条件错误传播），首个 TRUE 返回对应值且不继续求值；无匹配 → `#N/A`；奇数参数 → `#VALUE!`。注意：真实 Excel 拒绝录入奇数参数的 IFS（VBA 1004），无法产生答案键；该输入是 Excel 拒绝录入的非法参数，本身没有标准语义；spec 标 `subset-out`，不进入基准分母，但不表示 IFS 标准语义被排除。
- **SWITCH**：表达式只求值一次；候选值逐个求值并用 `=` 语义比较（`cell_eq`，大小写不敏感、无通配）；**表达式或任一已求值候选为错误值时立即传播该错误**（语料 `logic-switch-0008/0009`），命中后只求值命中结果；末尾落单参数是默认值（未命中才求值）；无匹配且无默认 → `#N/A`。

### 数学（12）
- **ROUND/ROUNDUP/ROUNDDOWN：half-away-from-zero，十进制字符串修正**——`ROUND(2.675,2) = 2.68`（朴素 double 会得 2.67）；负位数作用于整数位。
- **MOD 符号随除数**：`MOD(-3,2) = 1`、`MOD(3,-2) = -1`；除数 0 → `#DIV/0!`。
- **POWER/`^`**：`0^0 = #NUM!`；`0^负数` → `#DIV/0!`；负底数仅接受整数次幂（`(-8)^3 = -512`）或**奇数倒数**次幂（`(-8)^(1/3) = -2`、`(-32)^0.2 = -2`），其余（`(-8)^(2/3)`、`(-4)^0.5`）→ `#NUM!`。
- INT 向下取整（`INT(-2.5) = -3`）；ABS 平凡。
- SUM/SUMIF/SUMPRODUCT：SUMIF criteria 支持比较符前缀（`">2"`、`"<>x"`）与通配符 `* ? ~`；空条件 `""`/`"="` 匹配空白格与空文本格，`"<>"` 匹配一切非空白格（含公式产生的空文本，语料 `math-sumif-0116/0117/0118`）；条件为错误值时与同值错误格匹配（无匹配则 0，匹配到和区域中的错误则传播，语料 `math-sumif-0125`–`0128`、`gen-sumif-0002`）；SUMPRODUCT 形状不齐 → `#VALUE!`，区域内非数值按 0。
- 溢出/非有限结果 → `#NUM!`。
- **SEQUENCE（M12.1 新增）**：`SEQUENCE(rows,[columns],[start],[step])` 生成 `rows×columns` 数组，行主序 `start+(r*columns+c)*step`；默认 `columns=1`、`start=1`、`step=1`。维度参数先做数值强制（文本型数字/布尔可转，非数字→`#VALUE!`，错误传播），非负值截断（2.9→2），截断后为 0→`#CALC!`，原始负值→`#VALUE!`；`rows>1,048,576`→`#VALUE!`，`columns` 不按 16,384 预拒绝（`SUM(SEQUENCE(1,16385))` 可算，dynamic 越界由 spill 判 `#SPILL!`）。`start`/`step` 非有限→`#NUM!`。省略实参（`,,` 或尾随逗号）表示默认值，与空白单元格引用（→0）区分。普通公式按数组左上角标量化（`SEQUENCE(3)`→1，`SUM(SEQUENCE(3))`→6）；dynamic 锚点按 spill 展开，1×1 结果（如 `SEQUENCE(TRUE)`）不产生 spill。引擎另有 16,777,216 单元资源护栏（超出→`#VALUE!`），属本引擎限制、非 Excel 语义。语料 `sequence.json`（75 条，sq001–sq064 + p071–p079/q003/q004）。

### 动态数组函数（M12，真实 Excel 2611）

- **FILTER**：`include` 为行向量时按行筛选，为列向量时按列筛选；标量逻辑值广播到行。
  形状不匹配或二维 include→`#VALUE!`；无命中且未提供 `if_empty`→`#CALC!`，提供则返回该值
  （可为数组）。普通公式仍取结果左上角，但参数在数组上下文求值。空白结果归一为 0。
- **SORT**：默认按第 1 行/列升序稳定排序；`sort_index` 截断，`sort_order` 仅接受 ±1，
  `by_col=TRUE` 时按列排序。类型序为数字 < 文本 < 布尔 < 空白 < 错误；文本大小写不敏感，
  错误按错误值种类排在末尾。动态结果中的空白归一为 0。
- **SORTBY**：按一个或多个等长键向量排序，顺序稳定；键错误不传播，按错误种类排在末尾，
  空白键排在普通值之后。水平数组不能作为被排序矩阵；键长度不匹配→`#VALUE!`。
- **UNIQUE**：默认按行去重，`by_col=TRUE` 按列去重；文本大小写不敏感，数字/文本/布尔/
  空白/错误保持类型区别（空白与 0、空文本均不同），保留首次出现顺序。`exactly_once=TRUE`
  只保留恰好出现一次的行/列；无结果→`#CALC!`。
- **RANDARRAY**：维度截断，0→`#CALC!`、负值→`#VALUE!`；默认 `[0,1)` 连续值，
  `whole=TRUE` 时在截断后的整数端点间均匀取值（含两端）；`min>max`→`#VALUE!`。
  精确随机值不作答案键，改用 `random-property` 桶检查形状、区间、整数性、均值与
  最少不同值数量（ADR 0011）。spill 阻塞仍为 `#SPILL!`。
- **ROWS/COLUMNS**：标量/错误外均返回 1；区域返回行/列数，整列/整行保留 Excel 完整
  维度（1,048,576 行 / 16,384 列），并集→`#REF!`，spill 引用按实际溢出形状。
- 语料 `corpus/cases/dynamic.json`：128 条（FILTER 24、SORT 18、SORTBY 17、UNIQUE 17、
  RANDARRAY 22、ROWS 15、COLUMNS 15），其中 14 条随机性质记录。5 条 Excel 拒录、
  5 条 Formula2 内联数组常量非稳态探针、2 条 TRANSPOSE 普通模式交互（留 M10 W5）
  记入 `dynamic.skipped.txt`，不静默丢弃。

### LAMBDA 与回调数组（M10 W5）

- `LAMBDA` 创建内部闭包，支持后置调用；`LET` 顺序绑定并支持递归闭包。闭包与环境只存在
  于求值上下文，不作为公开值序列化；裸闭包输出为 `#CALC!`。
- `MAP` 按数组形状广播/补 `#N/A` 后逐格调用；`REDUCE`/`SCAN` 按行主序归约；
  `MAKEARRAY` 接收 1 基行列号；`BYROW`/`BYCOL` 向回调传行/列数组。
- `ISOMITTED` 只识别直接 LAMBDA 调用中的省略尾参；命名 LAMBDA 的省略参数按 Excel 返回
  `#VALUE!`。回调参数不足返回 `#N/A`，回调返回多格数组时 MAP/MAKEARRAY/BYROW/BYCOL
  返回 `#CALC!`。
- 增量依赖图对 LAMBDA/LET/回调族保守全量回退，避免闭包环境造成陈旧依赖。

### 统计（7）
AVERAGE 无数值 → `#DIV/0!`；MIN/MAX 无数值 → 0；COUNT/COUNTA 见双通道；COUNTIF 同 SUMIF criteria（含空条件/错误条件规则，语料 `stat-countif-0118/0119/0121/0125`）；MEDIAN 偶数个取中点均值。

### 文本（13）
- **LEFT/RIGHT 按 Unicode 码点计**（`LEFT("😀abc",1)` = `"😀"`）；**MID 按 UTF-16 码元计**（`MID("a😀b",2,1)` 为孤立代理项，`LEN(...)=1`）；n<0 / start<1 → `#VALUE!`；越界裁剪不报错。
- **LEN 数 UTF-16 码元**：`LEN("😀") = 2`、`LEN("a😀b") = 4`。
- **UPPER/LOWER 用 Unicode 简单大小写映射**（逐字符、无展开）：`LOWER("CAFÉ") = "café"`、`LOWER("İ") = "i"`、`UPPER("straße") = "STRAßE"`（ß 保持，与 Excel 一致）；实现为 BMP 区间/映射表，非 BMP 原样。
- **TRIM 仅压缩 ASCII 空格**（去两端、内部连续压成一个；不动 tab/全角空格）。
- **FIND 大小写敏感、无通配符**；位置按 UTF-16 码元计（`FIND("b","a😀b") = 4`）；找不到 → `#VALUE!`；空 needle 返回 start。
- SUBSTITUTE 第 4 参指定第几次出现（<1 → `#VALUE!`）；空 old 原样返回。
- CONCAT 区域逐格拼接；VALUE 走 to_number 的文本解析，错误参数原样传播（`VALUE(#N/A)` → `#N/A`）。
- **TEXTJOIN**：`TEXTJOIN(delimiter, ignore_empty, text1, …)`，区域按行主序逐格 `to_text` 拼接；`ignore_empty=TRUE` 跳过空白格与空文本（含公式产生的 `""`），FALSE 时空白格贡献空串；错误（分隔符/ignore_empty/区域格）传播；结果长度 >32767 个 UTF-16 码元 → **`#CALC!`**（Excel 2024 动态数组计算错误，语料 `text-textjoin-0021`）；全部被跳过 → `""`。
- TEXT 见专节。

### 查找（5）
- **XLOOKUP**：`XLOOKUP(lookup_value, lookup_array, return_array, [if_not_found], [match_mode], [search_mode])`。lookup_array/return_array 必须是**行向量或列向量**且长度相同（否则 `#VALUE!`）；match_mode：0 精确（默认）、-1 精确或次小、1 精确或次大、2 通配符（仅文本，大小写不敏感，`* ? ~`）；search_mode：1 从前往后（默认）、-1 从后往前、2 升序二分、-2 降序二分。命中返回对应 return 格，空白结果归一为 0；未命中时才求值 `if_not_found`，缺省 → `#N/A`。**二分模式按标准 lower_bound 实现**（排序假设；无序输入可能落到未命中，语料 `lookup-xlookup-0027`–`0048`；降序重复键取降序小端最近的一次，符合 2024 实测）；**二分 + 通配符不组合（`#VALUE!`）**；match_mode/search_mode 必须为整数，小数 → `#VALUE!`（语料 `lookup-xlookup-0036`）。可选参数中间不能省略（空实参是其他函数的 M11 缺口；`SEQUENCE` 除外），需要 search_mode 时须显式给出 if_not_found 占位值。
- VLOOKUP/HLOOKUP：第 4 参 FALSE/0 精确（找不到 `#N/A`）；TRUE/省略近似（首列/行升序假设，取 ≤lookup 的最后一项，小于最小值 → `#N/A`）。col/row_index <1 → `#VALUE!`，超出表宽 → `#REF!`。
- MATCH：0 精确（支持通配符）、1 升序近似、-1 降序近似；找不到 `#N/A`。精确匹配空文本时空白格不算命中（`MATCH("",{"abc",blank,""},0)=3`，语料 `lookup-match-0107/0111/0112`）；XLOOKUP 空查找同规则。
- INDEX：row/col = 0 返回整列/整行（Range 值）；顶层标量上下文下**单列结果取第 1 行**（`=INDEX(A1:C3,0,1)` → 1）、行/二维结果 → `#VALUE!`（见值模型）；普通区域越界 → `#REF!`。base 为整列/整行时按完整网格边界索引，used-range 内的空白格返回 0，超过 1,048,576/16,384 才 `#REF!`；整轴负索引按实机返回 `#VALUE!`（M16）。

### 日期（7）
- **EOMONTH**：`EOMONTH(start_date, months)` 返回 `start_date` 之后 `months` 个月那个月的最后一天序列日。两个参数都走 `date_arg`（trunc；`|d|>1e7` → `#NUM!`）；实现为 `serial_to_ymd(start)` 后按月算术得到目标年/月，再取**公历月末**（1900 年不是闰年）并映射回序列日。因此 `EOMONTH(60,0)=59`（不是幻影日 60）、`EOMONTH(1,-1)=#NUM!`、`EOMONTH(0,0)=31`、`EOMONTH(DATE(9999,12,1),0)=2958465`、`EOMONTH(2958465,1)=#NUM!`（语料 `date-eomonth-0016`–`0021`）。

- **1900 日期系统 + Lotus bug**：serial 60 = 幻影 1900-02-29；1..59 用 epoch 1899-12-31，≥61 用 1899-12-30；serial 0 → DAY=0。
- **1904 日期系统**：`Grid.date1904=true` 时 serial 0 = 1904-01-01，无幻影日，上界 2957003；与 1900 系统相差 1462 日。DATE/YEAR/MONTH/DAY/WEEKDAY/ISOWEEKNUM/WEEKNUM/YEARFRAC/EOMONTH/EDATE/WORKDAY/NETWORKDAYS/TEXT/DATEVALUE/TIMEVALUE 与算术文本日期转换均读取该开关；1904 下 1900-02-29 等早于纪元日期返回 `#NUM!`。旧 `recalc` 契约不变，codec 已解析该可选字段。
- **DATE 算法（按 Excel 实测）**：年参数 0..1899 先 +1900；再按月溢出归一化（`DATE(2026,13,1)` → 2027-01-01；归一化落到 1899 → `#NUM!`，故 `DATE(1900,0,1)` = `#NUM!`）；序列 = 该月 1 日的 Excel 序列（1900 年 1–2 月按幻影日之前的历法，其余按含幻影日的历法）+ (d−1)。因此 **`DATE(1900,2,29)=60`、`DATE(1900,3,0)=60`、`DATE(1900,2,30)=61`、`DATE(1900,1,0)=0`、`DATE(1900,3,-1)=59`**。年 >9999 或参数使序列越界（<0 或 >2958465）→ `#NUM!`。
- **文本日期**：`YEAR/MONTH/DAY` 等数值参数走 to_number，因此接受 ISO 日期文本（`YEAR("2026-11-14")=2026`）与 zh-CN `YYYY年M月D日`（`DATEVALUE("2024年2月29日")=45351`）；日期文本必须能按当前纪元历往返（1900 下 `"1900-02-29"` 接受，`"2026-02-30"` → `#VALUE!`）。
- 负 serial / ≥2958466 → `#NUM!`。
- **时钟注入契约**：`EvalOptions { now : Double? }`（序列日含小数）。TODAY=INT(now)、NOW=now；**未注入 → `#NUM!`**（核心不读系统时钟，CLI `--now` 在壳层转换 ISO/serial）。

## TEXT 子集（src/engine/text_format.mbt，M6 加深并由 Excel 2024 裁定）

- 数字段：`0 # ? . , %`、引号字面量、`\` 转义、`*` 填充字符；最多 3 分段 `正;负;零`。
- **分数（M15）**：`# ?/?`、`??/??`、`0 0/0` 等按有界连分数求最接近分母；`?` 分子左补空格、分母右补空格，`0` 补零，`#` 不补位。无整数位时输出假分数（`TEXT(1.125,"?/?")="9/8"`）；可选分数为零时省略斜杠并保留占位空格。
- **locale/货币前缀（M15）**：`[$-409]`、`[$-804]`、`[$-809]` 与 `[$-F800]`/`[$-F400]` 系统日期时间；`[$€-407]`、`[$$-409]` 等保留货币符号。locale ID 按十六进制解释；日期名称覆盖英文、简中、日文、韩文，未知 locale 回退系统简中。单元格公式中的颜色码 `[Red]`/`[ColorN]` 按实机返回 `#VALUE!`；`Application.Evaluate` 接受颜色码属不同宿主 API，不进入单元格公式分母。
- **科学计数（M6 解锁）**：`E+`/`E-` 标记（`0.00E+00`、`0.00E-00`）。`E+` 正指数显式带 `+`；`E-` 仅负指数带 `-`。指数占位符个数是最小宽度（实际指数更宽时不截断）。尾数为「1 位整数 + 格式指定的小数位」；舍入进位会调整指数（`TEXT(9.99,"0.0E+00")="1.0E+01"`）。裸 `E`（无符号）与指数段再次出现 `.`/`,` 等 → `#VALUE!`。
- **累计时长（M6 解锁）**：`[h] [hh] [m] [mm] [s] [ss]` 按序列日累计渲染（天×24 小时等，**不** mod 24/60）；双字母补零到 2 位。`[h]:mm:ss` 组合按累计小时 + 当天时分秒渲染。
  - 负值时：**单段且仅含一个累计 token**（如 `TEXT(-0.5,"[h]")="-12"`）→ 带负号渲染；单段组合累计格式（`[h]:mm`、`[m]:ss`）→ `#VALUE!`；多段时按符号选段、对累计格式渲染绝对值（`TEXT(-2,"[h];[m]")="2880"`）。均为 Excel 2024 实测（语料 `text-text-0122/0123/0153`）。
- **条件分段（M6 解锁）**：分段前缀 `[op num]`（`>= <= <> > < =`，可省略 `=`）。选择规则（Excel 2024 实测，语料 `text-text-0125`–`0161`）：
  1. 无任何条件段：正数取第 1 段、负数取第 2 段（缺则第 1 段并自动加负号）、零取第 3 段（缺则第 1 段）。
  2. 有条件段：按顺序取**首个命中**的条件段；无条件的段仅作为「所有条件都不命中」时的默认段。
  3. 全部段都是条件段且都不命中：仅一段时回退到 Excel 的 General 数字文本（如 `TEXT(50,"[>100]0.00")="50"`），多段时 `#VALUE!`（`text-text-0126/0145`–`0161`）。General 回退对负值的自动负号规则：条件可能匹配负数（阈值为负，或 `[>0]/[>=0]/[<0]/[<=0]` 符号边界）时省略负号，否则保留（`TEXT(-50,"[>-10]0.0")="50"` vs `TEXT(-50,"[>1]0.0")="-50"`）。M15 按 253 条实机探针复刻大数/小数科学计数切换、6 位与 15 位有效数字表征，不再对 `|x| >= 1e11` 统一报错。
  4. **符号标记段**（`>`/`>=`/`<`/`<=` 与 0 比较）渲染绝对值并抑制自动负号；其他条件段命中时负号照常保留（`TEXT(-50,"[<100]0.0")="-50.0"`）。默认段/无条件下自动负号按常规规则（`TEXT(-50,"[>100]0;0.0")="-50.0"`）。
- **日期时间子集**（格式串含 y/m/d/h/s 字母或 `[h]/[m]/[s]` 即按日期时间渲染）：`yyyy yy m mm mmm mmmm d dd ddd dddd aaa aaaa h hh m mm（时/分语境）s ss AM/PM A/P`，支持 `: / - . 空格` 字面量与引号/转义；默认 `mmm/mmmm/ddd/dddd` 为英文，默认 `aaa/aaaa` 为简中（`aaa` 单字周名，`[$-804]aaa` 为“周六”），显式 locale 可切换简中/英文/日文/韩文；m/mm 在已出现 h/s（含累计时长 token）之后的时区段按分钟解释，或在分隔符后紧跟 s 时按分钟解释。例：`TEXT(5,"yyyy")="1900"`、`TEXT(60,"yyyy-mm-dd")="1900-02-29"`、`TEXT(0.5,"[m]:ss")="720:00"`。
  - **日期格式也支持 `;` 分段与条件前缀**（M6 裁定，语料 `text-text-0139/0141/0158/0160`）：正数取第 1 段，负数取第 2 段但**负序列日的日期渲染为 `#VALUE!`**（负累计时长除外），零取第 3 段；条件前缀与符号标记规则同上；混用数字段时按选中段语义分派（`TEXT(1.5,"[h];0")="36"`、`TEXT(-5,"0;yyyy")=#VALUE!`）。
- 文本输入原样返回；TRUE/FALSE 转大写词。
- **`TEXT(...,"General")` → `#VALUE!`**（zh-CN Excel 实测行为；与普通数字→文本的 General 隐式转换不同）。
- **颜色码**：单元格 `Formula/Formula2` 中的 `[Red]`、`[ColorN]` 返回 `#VALUE!`，引擎保持一致；引号字面量 `"[Red]"` 原样输出。其余未覆盖格式仍响亮 `#VALUE!`，不静默降级。

## 数组与交集/并集语义（M9，2026-11-21）

本节契约由真实 Excel 2610 的 338 条探针（M9 数组批 238 + spill 引用批 25 + SEQUENCE 批 75）与 336 条答案键裁定；语料编号见 `corpus/cases/arrays.json` / `sequence.json`，来源指纹见 `corpus/cases/PROVENANCE.md`。

### 引用通道与数组通道

- 公式中的 `A1`、`A1:B3`、`Sheet!A1:A3`、整列/整行、`INDEX` 返回的引用、`OFFSET/INDIRECT` 属于**引用通道**；数组字面量、逐元素运算结果、CSE/动态数组结果属于**数组通道**。
- 引用通道的值可被寻址：保留表名、左上角、行列数；数组通道只保留形状与值。并集保留多个矩形（`RangeArea`），聚合函数按区域展开，重复格重复计数。
- **标量上下文**：引用按宿主格做隐式交集；数组取左上角；并集 `#VALUE!`。函数参数按函数契约选择通道（聚合函数展开引用/并集，标量函数取标量上下文）。

### 隐式交集（implicit intersection）

公式格拥有宿主地址（`Ctx.host_row/host_col`；CLI `--addr`/`eval_at_key` 可指定）。普通（非 CSE、非动态）公式中的引用在标量上下文按 Excel 规则隐式交集：

- 1×1 引用：直接取值。
- N×1（单列）引用：宿主行必须落在引用的行区间内，取该行；否则 `#VALUE!`。
- 1×N（单行）引用：宿主列必须落在列区间内，取该列；否则 `#VALUE!`。
- 2D 引用：宿主行与宿主列都必须落在矩形内（宿主格在引用内），否则 `#VALUE!`。
- `@` 显式交集：无论 CSE/动态模式，都按上述规则强制隐式交集；`@` 作用于数组仍取左上角，作用于并集 `#VALUE!`。
- 数组通道不参与隐式交集（取左上角）。`=A1:A3+0` 在宿主行 2 得 A2+0；在宿主行 4 得 `#VALUE!`；`=SUM(A1:A3*2)` 先在引用上隐式交集再求和；CSE/动态模式下不做隐式交集，按数组逐元素计算。
- 顶层单公式无宿主格时按 ZZ1（`eval_formula` 兼容旧契约）；`eval_formula_at`/`eval_at_key` 用真实宿主。

### 交集（空格）

- 语法：仅允许引用型操作数之间（`A1:B2 B2:C3`、`SUM(A1:B2 B2:C3)`、`(A1:B2) (B2:C3)`）；`=1 2`、`=A1 2` 按解析错误拒绝（与 Excel 1004 同类失败）。
- 几何：同表矩形交集 = 共享列 × 共享行；空交集 → `#NULL!`（`=A1:A2 B1:B2`、`SUM(A1:A2 B1:B2)`）。
- 多格交集在普通公式中若宿主格不在交集内 → `#VALUE!`；在 CSE/动态模式保留矩形（如 `A1:B3 B2:C4` → `B2:B3`），CSE 按选区广播。链式交集逐次取矩形（`SUM(A1:C3 B1:C3 B3:D4)` = 21）。
- 并集参与交集时按区域叉积展开，重复格保留（`SUM((A1:B2,B2:C3) B2)` = 10）。

### 并集（逗号）

- 仅在括号内或聚合函数实参中生效：`=(A1,B1)`、`SUM((A1:A2,B1:B2))`、`SUM(A1:B1,B1:C1)`（后者是函数实参，聚合函数分别展开；两者数值可相同但语法路径不同）。
- 函数实参仍按逗号分隔，不得把 `SUM(A1,B1)` 误解析为并集；并集需要额外括号 `SUM((A1,B1))`。
- 顶层/标量上下文的并集 → `#VALUE!`（`=A1,B1`、`=(A1,B1)`、动态 `=(A1,B1)`）；动态模式下并集结果按区域格数产生 `#VALUE!` 错误格。
- 聚合函数支持并集并按区域展开，重复格重复计数：`SUM((A1:A2,B1:B2))`、`COUNT`、`MIN/MAX/AVERAGE/PRODUCT` 等；`SUMIF/COUNTIF/SUMPRODUCT` 等拒绝并集 → `#VALUE!`（Excel 实测）；`INDEX` 第 4 参数 `area_num` 选择并集区域。
- 交集/并集与 `@` 的组合按上述通道规则；`@(A1,B1)` → `#VALUE!`。

### 数组字面量、逐元素运算与广播

- 语法：`{1,2;3,4}`；逗号分列、分号分行；必须非空且矩形，`{1,2;3}`、`{}`、`{1,2,}` 解析错误（Excel 拒绝录入）。
- 逐元素运算：结果维度 = max(行)、max(列)；单行/单列/标量广播；越界位置为 `#N/A`（`{1,2;3,4}+{1,2,3}` → 2×3，第三列 `#N/A`）。
- 运算符级强制转换与标量运算一致（文本型数字参与算术，非数字 → `#VALUE!`；布尔参与算术为 1/0）；数组常量在聚合函数中忽略文本/布尔/空白，错误传播。
- `IF` 支持数组条件/分支（逐元素、广播、越界 `#N/A`）；`SUMPRODUCT` 要求维度完全一致，否则 `#VALUE!`。
- 数组字面量在普通公式中输出左上角；在 CSE/动态模式下按选区/spill 展开。

### CSE 多格公式与动态数组

- **CSE（`ArrayLayout.cse`）**：锚点 + 选区 rows×cols，表达式在数组模式求值一次，按选区填充。规则（真实 Excel 实测）：
  - 结果与选区同形 → 逐格；
  - 标量 → 填满选区；
  - 单行/单列结果 → 沿缺失维度广播；
  - 结果大于选区 → 截断；
  - 选区多出的列 → `#N/A`（数组/引用结果一致；引用结果按广播规则处理）；
  - 阻塞（选区非锚点格已有网格值/公式）→ 锚点 `#SPILL!`。
- **动态数组（`ArrayLayout.dynamic`）**：锚点普通公式在数组模式求值，结果 >1 格时向右下 spill；任一目标格已占用（网格、之前的 spill、缓存、另一个数组锚点）→ 锚点 `#SPILL!`；spill 格可被后续公式引用（`=D5`、`SUM(D4:D6)`），`D4#` 引用整个 spill 区域（语义见下节「spill 引用」）。
- CSE/动态入口是**侧契约** `ArrayLayout` + `recalc_arrays`，不改变旧 `recalc`/`RecalcOutput` 的标量契约；`ArrayRecalcOutput` 暴露 `values`（锚点与 spill 格）与 `ranges`（锚点→rows,cols）。
- 已知写入限制：mbtexcel 0.3.2 可写 `t="array"`/`ref`（CSE）并读回校验 `formula_type`/`range_ref`，但没有动态 spill 元数据；公式格的缓存值仍只能写文本（`t="str"`），而数组 demo 的 CSE/spill follower 按值类型写真正的数值/布尔/文本，读回按 `Value` 相等性比对并在 `docs/demo.md` 披露。

### SEQUENCE（M12.1，2026-11-21）

`SEQUENCE` 是动态数组函数族中第一个注册的函数（第 62 个函数），其契约由 `sequence.json` 75 条真实 Excel 答案键裁定：

- 形状：`SEQUENCE(rows,[columns],[start],[step])`，rows×columns，行主序 `start+(r*columns+c)*step`；`SEQUENCE(2,3)`=`[[1,2,3],[4,5,6]]`，`SEQUENCE(3,2,1,0.5)`=`[[1,1.5],[2,2.5],[3,3.5]]`。
- 默认：`columns=1`、`start=1`、`step=1`；空实参 `SEQUENCE(3,,5)`→`[5;6;7]`、`SEQUENCE(,2)`→`[1,2]`、尾随逗号同样按省略处理。解析器用 `Lit(Blank)` 表示省略，与空白单元格引用（`to_number`→0）区分；M12 起同一语法也开放给 FILTER/SORT/SORTBY/UNIQUE/RANDARRAY，其余函数仍按解析错误处理。
- 强制与错误：文本型数字 `"3"`→3、`"10"`/`"2"` 可作 start/step，`TRUE`→1；非数字文本→`#VALUE!`，错误值传播；非负参数截断，0→`#CALC!`，原始负值→`#VALUE!`；`rows>1,048,576`→`#VALUE!`；`columns=16,385` 可生成（普通公式仍取左上角），dynamic 锚点越界→`#SPILL!`；`start`/`step` 非有限→`#NUM!`。
- 模式：普通公式顶层取左上角（不 spill）；dynamic 锚点按 `recalc_arrays` spill，目标格占用/越界→`#SPILL!`；CSE 选区按既有 CSE 填充规则（截断/广播/`#N/A`）。spill 格与 `D4#` 引用走 M9/M9.1 契约。
- 资源护栏：`sequence_max_cells=16,777,216`，超过时返回 `#VALUE!`；这是引擎为避免失控分配的限制，不是 Excel 行为，已在此披露。

### spill 引用（`#` 运算符，M9.1，2026-11-21）

`D4#` 引用锚点 `D4` 的 spill 区域，结果是**引用通道**（保留表名、左上角与行列数），因此参与隐式交集与区域展开：

- 普通（非 CSE、非动态）公式按宿主格做隐式交集：N×1 看宿主行、1×N 看宿主列、2D 需行列都落在矩形内，否则 `#VALUE!`（探针 s01/s02/s03/s15/s16/s17/s20）。
- 聚合函数展开整个区域：`SUM(D4#)`（s04/s14/s25 与 s19 的 `SUM(D4#,1)`）、`COUNT(D4#)`（s23/s24）；`@D4#` 仍按显式交集（s06）。
- CSE/动态模式下保留区域并按数组逐元素计算（s07/s18）。
- 锚点没有 spill 区域时：锚点值为错误则传播该错误（`#SPILL!` s09、`#DIV/0!` s13），否则 `#REF!`（s08）。
- CSE 锚点的选区、1×1 动态锚点的单格 spill 都构成可被 `#` 引用的区域（s10/s11/s20/s21/s22）。
- CSE 与动态锚点共用依赖图并按拓扑顺序求值（M16）：直接锚点、CSE 选区 follower、普通公式前驱、spill follower 与嵌套 `INDIRECT` 均纳入；软依赖只在不会闭合硬依赖环时加入。布局录入顺序决定无依赖溢出冲突的胜者。硬锚点环与 CSE follower 自环按 Excel 默认返回 0 并标 `circular:true`；`ROWS/COLUMNS/AREAS/ISREF/CELL("address")` 等元数据引用不制造值依赖。

### 有意分歧

- `=SUM (A1:A2)` / `=SUM  (A1:A2)`：真实 Excel 判 `#NAME?`；本引擎按用户明确要求把 `Ident + 空白 + (` 识别为函数调用（`SUM (A1)` 合法）。该条不进入权威答案键分母，探针与 PROVENANCE 书面记录。

默认重算（迭代关闭，Excel 默认）下环上单元格 = 0 并标 `circular:true`；启用迭代计算走 opt-in API（见「迭代计算」一节）。跨表/名称/整列整行的增量与解释为“不可枚举即回退全量/降级披露”，不改变结果语义。

## 数值对照策略（bench）

- **match**：数值精确相等（Double 位相等），文本/布尔/错误按值相等。
- **excel-precision**（通过，单列披露）：数值相对差 ≤ 1e-14。来源是 Excel/VBA 只能以 **15 位有效数字**序列化答案（`CStr`），因此 15 位表征差不算行为差异（当前 1,731 条中 16 条，历史 M5 首条为 `SQRT`）。
- **clock-tolerance**（通过，单列披露）：用例带 `clock` 标签且数值**绝对差 ≤ `--clock-tol`（默认 1e-6 天 ≈0.086 s）**。`now` 由生成器在同一重算中经 `=NOW()` 辅助格捕获（见 `corpus/cases/PROVENANCE.md`），派生运算的尾差在此容差内（当前 3 条）。
- **financial-solver-tolerance**（通过，单列披露）：仅 RATE/IRR/XIRR/YIELD/ODDFYIELD/CUMIPMT/CUMPRINC 标签，数值**绝对差 ≤ 1e-8**。Excel 对这些函数使用迭代求根/余额差分，官方精度的量级为 1e-8～1e-7；答案键保留实机非精确根。该桶不放宽公式语义，容差外的差异仍归入 numeric-tolerance 或 value-mismatch。
- **numeric-tolerance**（失败）：相对差介于 1e-14 与 `--tol`（默认 1e-9）之间，单独归因。
- **value-mismatch / type-mismatch / parse-error**：失败并逐条列出 expected/actual。

## 语料裁定结果（M5，Excel 2024 已裁决）

以下条目由 `corpus/spec/` 埋点、真实 Excel 2024（16.0.20527.20196, zh-CN）回答；引擎已按裁定修正，当前语料（1,169 条）全部通过。

1. **COUNT/COUNTA 的错误参数**：COUNT 忽略一切错误参数（`COUNT(#N/A)=0`、`COUNT(1/0)=0`），COUNTA 把错误参数计为非空（`COUNTA(#N/A)=1`）——直接错误参数也如此（原实现错误地传播）。
2. **AND/OR 的引用通道**：数字格按 ≠0 参与（`AND(1,1)=TRUE`、`AND(1,0)=FALSE`）；文本格忽略；全无逻辑值 → `#VALUE!`；字面文本仅 `TRUE/FALSE` 参与，其余忽略（`AND("0",TRUE)=TRUE`）。
3. **一元 `+` 是恒等运算**：`+"3"="3"`、`+TRUE=TRUE`、`+"abc"="abc"`（原实现错误地强制转数值）。
4. **POWER(0,0) = `#NUM!`**（`0^0` 同）；负底数**奇数倒数**次幂可得负根（`(-8)^(1/3)=-2`），其余非整数次幂 `#NUM!`。
5. **INDEX 的 0 行/列**：`INDEX(range,0,n)` 返回整列**引用**，在公式宿主格按隐式交集取值（`=INDEX(A1:C3,0,1)` 在 C3 → 7）；`INDEX(range,1,0)` 返回整行引用；`INDEX(range,0,0)` 返回整表引用；顶层无宿主时按 ZZ1。`SUM(INDEX(range,0,0))=SUM(整表)`。
6. **LEN/LEFT/RIGHT/MID/FIND 的 UTF-16 语义**：LEN 数码元（`LEN("😀")=2`）；LEFT/RIGHT 数码点；MID 数码元（可产出孤立代理项）；FIND 返回码元位置（`FIND("b","a😀b")=4`）。
7. **VALUE 的错误传播与文本解析**：`VALUE(#N/A)` → `#N/A`（不吞成 `#VALUE!`）；接受严格千分位（`VALUE("1,000")=1000`）与 ISO 日期文本（`VALUE("2026-11-14")=46340`），拒绝 `"1,00"`、`"11/14/2026"`。
8. **数字→文本（General 隐式转换）**：15 位有效数字四舍五入；指数 −18..19 定点、其余科学计数；`123456789012345678&"" = "123456789012345000"`（字面量录入精度截断 + 表征）。数字字面量按 15 位截断入引擎。
9. **TEXT**：zh-CN 下 `TEXT(123,"General")=#VALUE!`；日期时间、分数、locale/货币前缀与条件 General 回退已实现；单元格公式颜色码与其余未覆盖格式仍 `#VALUE!`。
10. **DATE 的 Lotus 幻影日与年偏移**：`DATE(1900,2,29)=60`、`DATE(1900,3,0)=60`、`DATE(1900,2,30)=61`、`DATE(1900,0,1)=#NUM!`、`DATE(1899,12,31)=693962`（年 1899→3799）。
11. **文本日期参与数值转换**：`YEAR("2026-11-14")=2026`（ISO 形式），US 顺序 `"11/14/2026"` → `#VALUE!`。
12. **时钟基准**：`now` 必须与答案格同一次重算的 `NOW()` 值一致；生成器改用 `=NOW()` 辅助格捕获后，所有时钟用例在容差内一致。
13. **浮点尾差**：15 位表征差单列 `excel-precision` 桶并通过；时钟派生尾差用 `clock_tol`（绝对天数）单列 `clock-tolerance` 桶并通过。无未归因失败。

## M6 语料裁定结果（Excel 2024，1,001/1,001 通过）

以下探针由 `corpus/spec/*.tsv` 埋点、真实 Excel 2024（16.0.20527.20196, zh-CN）回答；引擎已按裁定修正，`corpus/reports/real.json` 通过率 100%，容差桶 996 match + 4 clock-tolerance + 1 excel-precision。

1. **TEXTJOIN 超长**：`=LEN(TEXTJOIN("",TRUE,A1:B1))`（40,000 字符）→ **`#CALC!`**（不是 `#VALUE!`）；生成器错误码映射与引擎 `XlError` 均已扩展（`text-textjoin-0021`）。
2. **EOMONTH 边界**：`EOMONTH(1,-1)=#NUM!`、`EOMONTH(60,0)=59`（公历 2 月，不是幻影日 60）、`EOMONTH(0,0)=31`、`EOMONTH(DATE(9999,12,1),0)=2958465`、`EOMONTH(2958465,1)=#NUM!`（`date-eomonth-0016`–`0021`）。
3. **TEXT 条件分段/累计时长/日期分段**：见 TEXT 专节；关键实测：单条件不命中回退 General（`TEXT(50,"[>100]0.00")="50"`）、符号标记段抑制负号、负值单 token 累计时长带负号、负数日期段 `#VALUE!`、日期格式支持 `;` 分段（`text-text-0122`–`0139`、`0141`、`0145`–`0161`）。
4. **criteria 空条件/错误条件**：`""`/`"="` 匹配空白格与空文本格；`"<>"` 匹配非空白格（含公式空文本）；错误条件与同值错误格匹配，SUMIF 会传播匹配到的和区域错误（`math-sumif-0116`–`0118`、`0125`–`0128`、`stat-countif-0118/0119/0121/0125`、`gen-sumif-0002`）。
5. **MATCH/XLOOKUP 空查找**：精确匹配 `""` 命中空文本格、不命中空白格（`lookup-match-0107/0111/0112`、`lookup-xlookup-0050`）。
6. **XLOOKUP 二分 search_mode ±2**：实现为标准 lower_bound（升序/降序，降序通过反转索引），命中/未命中/近似/重复键/无序输入均按 2024 实测（`lookup-xlookup-0027`–`0048`）；二分+通配符与小数模式显式 `#VALUE!`（`0036`）。
7. **SWITCH 错误传播**：表达式或已求值候选为错误值时立即传播；命中结果/默认值仍惰性（`logic-switch-0008/0009`）。
8. **IFS 奇数参数**：Excel 拒绝录入（VBA 1004），无答案键；引擎按 `#VALUE!` 处理并显式标为 `subset-out`（`logic-ifs-0005/0015`，跳过日志见 `corpus/cases/logic.skipped.txt`）。

## M7 新增函数（已由真实 Excel 语料裁定，150/150 通过）

ADR 0007 扩列 10 函数，实现见 `src/engine/fn_batch4.mbt`，150 条规格全部生成答案键
并通过（stat/text/math/lookup/logic.tsv）。关键裁定：

- **STDEV/VAR**（样本，n-1）：双通道同 AVERAGE；n<2 → `#DIV/0!`；两遍法。
  精度差走 excel-precision 桶（15 位表征）。
- **PERCENTILE**（inclusive）：rank=k(n-1) 线性插值；空数组/k∉[0,1] → `#NUM!`，
  k 非数 → `#VALUE!`；区域忽略文本/布尔/空白，错误传播。
- **REPLACE**：按 UTF-16 码元；start<1/count<0 → `#VALUE!`；半代理对切割保留原码元
  （引擎内部 UTF-16 忠实），VBA 答案键将孤代理对序列化为 U+FFFD——单列
  `surrogate-representation` 桶披露通过（text-replace-0006）。
- **SEARCH**：FIND 的大小写不敏感 + 通配符版（`*`/`?`/`~`，子串 glob）；位置按码元。
- **PROPER**：词边界 = 非字母；**ß 是字母**（"ßeta"→"ßeta"，text-proper-0011 裁定）；
  字母判定 = 有大小写映射 ∪ ASCII 字母 ∪ 恒等映射字母集（ß/ŉ/ǰ/ΐ/ΰ/ẖ-ẛ/ὐ系列/ﬀ-ﬆ/ﬓ-ﬗ）。
- **CEILING/FLOOR**（legacy）：商经 15 位四舍五入归一后 ceil/floor 再乘回；
  number>0 且 sig<0 → `#NUM!`；**CEILING(x,0)=0 而 FLOOR(x,0)=#DIV/0!（不对称，
  math-floor-0006/0007 裁定）**；双负远离零、负正趋向零（CEILING）/远离零（FLOOR）。
- **CHOOSE**：index trunc 1-based，惰性；越界 → `#VALUE!`。
- **XOR**：TRUE 个数奇 → TRUE；急切通道同 AND/OR（XOR(TRUE,1/0)=`#DIV/0!` 已裁定）。

## 迭代计算（opt-in，已由 iter 语料裁定 18/18）

`recalc_iterative` / `eval_formula_iterative` 对齐 Excel「启用迭代计算」，裁定语义
（iter-self-diverge/single/max-count/maxchange/text-cycle 等）：

- **围栏**：初始 1 轮计算 + 至多 `max_iterations` 轮迭代（N=100 的自增环得 101）；
  收敛检查在每轮迭代后，初始轮不检查。
- **收敛**：一轮内所有格的最大**数值**绝对变化 < `max_change`（默认 0.001）即停；
  **非数值变化不阻止收敛**（文本环 A1==A1&"x" 在初始+1 轮后停，得 "0xx"）；
  原始值先解包 1×1 引用 Range 再比较。
- 环上格 `circular: true` 但值为迭代结果；非环格与 `recalc` 一致；`now` 注入一次跨轮不变。
- 默认 `recalc` 路径不变（迭代关闭是 Excel 默认，环上为 0）。
- 语料管线：spec 可选第 6 列 `iter=N:C`；生成器临时设置
  `Application.Iteration/MaxIterations/MaxChange` 并抑制弹窗，读后还原；record 附 `iter` 字段。
- 控制用例 `iter-off-control-0016`：原环上设计撞 VBA 单步 `Application.Calculate`
  瞬态（迭代刚关闭时返回 1），已改为非环控制（`=A1*2`, A1=5）并重新生成，通过。

## 零 IO 与确定性

核心（src/、web/、facade.mbt）禁 `@fs`/`@sys`/`println`/`extern "C"`，由 scripts/check.sh 机械守卫；双目标（native + wasm-gc）编译保证无平台依赖。唯一 IO 点是 cmd/main 壳层。同输入同输出，时钟经显式注入。
