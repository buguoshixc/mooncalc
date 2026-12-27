// Corpus record decoding (mooncalc-corpus/1).

/// 数组公式用例元数据：`kind` = `cse` / `dynamic`，`anchor` 为左上角。
pub(all) struct CaseArray {
  kind : String
  anchor : String
  rows : Int
  cols : Int
} derive(Show, Debug)

/// 主公式之外的布局预置锚点（`#` 观测用例：被引用 spill 锚点的公式/尺寸）。
///
/// 只有 `kind=cse` 使用 `rows`/`cols`；`dynamic` 由引擎求值得到尺寸，
/// 这里写 0/0 表示未指定。
pub(all) struct CaseSetupArray {
  kind : String
  anchor : String
  formula : String
  rows : Int
  cols : Int
} derive(Show, Debug)

/// 随机函数性质断言；不参与精确值比较。
pub(all) struct CaseProperty {
  kind : String
  min : Double
  max : Double
  max_inclusive : Bool
  integer : Bool
  mean_min : Double?
  mean_max : Double?
  min_unique : Int
} derive(Show, Debug)

/// 语料用例（mooncalc-corpus/1 schema，见 corpus/schema.md）。
pub(all) struct CaseRecord {
  /// 用例唯一标识（如 `math-round-0001`）。
  id : String
  /// 被求值的公式。
  formula : String
  /// 输入单元格网格。
  grid : Grid
  /// 注入时钟（Excel 序列日）；`clock` 标签用例由生成器经 `=NOW()` 辅助格捕获。
  now : Double?
  /// 权威期望值（真实 Excel 计算结果）。
  expected : Value
  /// 分类标签（族、边界、clock 等）。
  tags : Array[String]
  /// 来源（`excel-2024` 权威 / `manual` 过渡）。
  source : String
  /// 裁定备注（可空）。
  notes : String
  /// 迭代计算设置（spec 可选第 6 列 `iter`）；`None` = 迭代关闭（Excel 默认）。
  iter : @facade.IterOptions?
  /// 工作簿级定义名称（spec 可选第 7 列 `names`；已并入 `grid.names` 供求值使用）。
  names : Map[String, String]
  /// 数组公式元数据（可选；普通标量用例为 `None`）。
  array : CaseArray?
  /// 布局预置锚点（可选；观测 `#` 时用，主公式写在 `anchor` 格）。
  setup_arrays : Array[CaseSetupArray]
  /// 宿主格（可选；缺省 `ZZ1`，隐式交集/@ 依赖它）。
  anchor : String?
  /// 随机函数性质断言（可选；与 exact expected 互斥）。
  property : CaseProperty?
} derive(Show, Debug)

pub fn validate_array_shape(rows : Int, cols : Int, allow_zero : Bool, label : String) -> Unit raise CodecError {
  if rows < 0 || cols < 0 || (!allow_zero && (rows == 0 || cols == 0)) {
    raise CodecError(label + " rows/cols must be " + (if allow_zero { "non-negative" } else { "positive" }))
  }
  if rows > @value.max_row || cols > @value.max_col ||
      rows.to_int64() * cols.to_int64() > 16_777_216L {
    raise CodecError(label + " exceeds the 16777216-cell array guard")
  }
}

fn decode_setup_arrays(j : Json) -> Array[CaseSetupArray] raise CodecError {
  let arr = match json_array_opt(j) {
    Some(a) => a
    None => raise CodecError("setupArrays must be an array")
  }
  let out : Array[CaseSetupArray] = []
  for item in arr {
    let kind = jstr(jfield(item, "kind"))
    if kind != "cse" && kind != "dynamic" {
      raise CodecError("setupArrays.kind must be cse or dynamic")
    }
    let anchor = jstr(jfield(item, "anchor"))
    let formula = jstr(jfield(item, "formula"))
    let rows = jnum(jfield(item, "rows")).to_int()
    let cols = jnum(jfield(item, "cols")).to_int()
    validate_array_shape(rows, cols, kind == "dynamic", "setupArrays")
    out.push({ kind, anchor, formula, rows, cols })
  }
  out
}

fn decode_optional_double(j : Json, field : String) -> Double? raise CodecError {
  match jget(j, field) {
    Some(v) =>
      match v {
        Json::Null => None
        _ => Some(jnum(v))
      }
    None => None
  }
}

fn decode_property(j : Json) -> CaseProperty raise CodecError {
  let kind = jstr(jfield(j, "kind"))
  if kind != "random-range" {
    raise CodecError("unsupported property kind: " + kind)
  }
  let min_unique = match jget(j, "min_unique") {
    Some(v) => jnum(v).to_int()
    None => 0
  }
  if min_unique < 0 {
    raise CodecError("property.min_unique must be non-negative")
  }
  {
    kind,
    min: jnum(jfield(j, "min")),
    max: jnum(jfield(j, "max")),
    max_inclusive: match json_bool_opt(jfield(j, "max_inclusive")) {
      Some(b) => b
      None => raise CodecError("property.max_inclusive must be bool")
    },
    integer: match json_bool_opt(jfield(j, "integer")) {
      Some(b) => b
      None => raise CodecError("property.integer must be bool")
    },
    mean_min: decode_optional_double(j, "mean_min"),
    mean_max: decode_optional_double(j, "mean_max"),
    min_unique,
  }
}

fn decode_record(j : Json) -> CaseRecord raise CodecError {
  let id = jstr(jfield(j, "id"))
  let formula = jstr(jfield(j, "formula"))
  let grid = decode_grid(jfield(j, "grid"))
  let names = match jget(j, "names") {
    Some(nj) => decode_names(nj)
    None => Map::new()
  }
  for name, ref in names {
    grid.names[name] = ref
  }
  let now = match jget(j, "now") {
    Some(nj) => Some(jnum(nj))
    None => None
  }
  let expected = decode_value(jfield(j, "expected"))
  let tags : Array[String] = match jget(j, "tags") {
    Some(tj) =>
      match json_array_opt(tj) {
        Some(arr) => {
          let out : Array[String] = []
          for t in arr {
            out.push(jstr(t))
          }
          out
        }
        None => raise CodecError("tags must be an array")
      }
    None => []
  }
  let source = jstr(jfield(j, "source"))
  let notes = match jget(j, "notes") {
    Some(nj) => jstr(nj)
    None => ""
  }
  let iter = match jget(j, "iter") {
    Some(ij) => {
      let mi_number = match jget(ij, "max_iterations") {
        Some(nj) => jnum(nj)
        None => raise CodecError("iter.max_iterations required")
      }
      let mi = mi_number.to_int()
      if !mi_number.is_finite() || mi < 1 || mi > 32767 || mi.to_double() != mi_number {
        raise CodecError("iter.max_iterations must be an integer between 1 and 32767")
      }
      let mc = match jget(ij, "max_change") {
        Some(nj) => jnum(nj)
        None => raise CodecError("iter.max_change required")
      }
      if !mc.is_finite() || mc <= 0.0 {
        raise CodecError("iter.max_change must be finite and positive")
      }
      let opts : @facade.IterOptions = { max_iterations: mi, max_change: mc }
      Some(opts)
    }
    None => None
  }
  let array = match jget(j, "array") {
    Some(aj) => {
      let kind = jstr(jfield(aj, "kind"))
      if kind != "cse" && kind != "dynamic" {
        raise CodecError("array.kind must be cse or dynamic")
      }
      let anchor = jstr(jfield(aj, "anchor"))
      let rows = jnum(jfield(aj, "rows")).to_int()
      let cols = jnum(jfield(aj, "cols")).to_int()
      validate_array_shape(rows, cols, false, "array")
      Some({ kind, anchor, rows, cols })
    }
    None => None
  }
  let anchor = match jget(j, "anchor") {
    Some(aj) => Some(jstr(aj))
    None => None
  }
  let setup_arrays = match jget(j, "setupArrays") {
    Some(sj) => decode_setup_arrays(sj)
    None => []
  }
  let property = match jget(j, "property") {
    Some(pj) => Some(decode_property(pj))
    None => None
  }
  {
    id,
    formula,
    grid,
    now,
    expected,
    tags,
    source,
    notes,
    iter,
    names,
    array,
    setup_arrays,
    anchor,
    property,
  }
}

/// JSON → 单条语料用例；字段缺失/类型不符返回 `Err(消息)`。
pub fn record_from_json(j : Json) -> Result[CaseRecord, String] {
  try Ok(decode_record(j)) catch {
    CodecError(m) => Err(m)
  }
}

fn decode_corpus(j : Json) -> Array[CaseRecord] raise CodecError {
  let schema = jstr(jfield(j, "schema"))
  if schema != "mooncalc-corpus/1" {
    raise CodecError("unsupported corpus schema: " + schema)
  }
  let arr = match json_array_opt(jfield(j, "records")) {
    Some(a) => a
    None => raise CodecError("records must be an array")
  }
  let out : Array[CaseRecord] = []
  for r in arr {
    out.push(decode_record(r))
  }
  out
}

/// JSON → 语料文件（校验 `schema == "mooncalc-corpus/1"`，逐条解码 `records`）。
pub fn corpus_from_json(j : Json) -> Result[Array[CaseRecord], String] {
  try Ok(decode_corpus(j)) catch {
    CodecError(m) => Err(m)
  }
}
