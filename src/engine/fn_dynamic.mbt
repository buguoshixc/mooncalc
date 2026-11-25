// 动态数组函数。SEQUENCE 的语义由 2026-11-21 真实 Excel
// (16.0.20527, zh-CN) 的 corpus/probes/sequence.tsv 75 条探针裁定。

///|
/// 单次 SEQUENCE 的单元格资源护栏（生成 cells 前检查）。Excel 对同尺寸
/// 只受可用内存限制，探针未覆盖超大数组；这是引擎容量护栏，不是 Excel 语义。
let sequence_max_cells : Int32 = 16777216

///|
/// 读取第 i 个数值实参：缺省或省略实参（Lit(Blank)）取 default。
/// 空白单元格引用是 Range(Blank)，不在此走默认，而按 to_number → 0 处理。
fn sequence_number_arg(
  vals : Array[Value],
  i : Int32,
  default : Double,
) -> Result[Double, XlError] {
  if i >= vals.length() {
    return Ok(default)
  }
  match vals[i] {
    Blank => Ok(default)
    v => to_number(scalarize(v))
  }
}

///|
/// rows/columns 维度转换：负值（含 -0.5）→ #VALUE!；非负截断；0 → #CALC!。
/// `limit` 为 0 表示不按该维度设上限（columns 不受 16384 预检）。
fn sequence_dim(
  vals : Array[Value],
  i : Int32,
  default : Double,
  limit : Int32,
) -> Result[Int32, XlError] {
  let d = match sequence_number_arg(vals, i, default) {
    Ok(x) => x
    Err(e) => return Err(e)
  }
  if !d.is_finite() {
    return Err(XlError::Num)
  }
  if d < 0.0 {
    return Err(XlError::Value)
  }
  let n = d.trunc()
  if n == 0.0 {
    return Err(XlError::Calc)
  }
  if limit > 0 && n > limit.to_double() {
    return Err(XlError::Value)
  }
  if n > sequence_max_cells.to_double() {
    return Err(XlError::Value)
  }
  Ok(n.to_int())
}

///|
/// `SEQUENCE(rows, [columns], [start], [step])`
///
/// 结果按行主序填充：`start + (r * columns + c) * step`。
/// normal 模式由 scalar_output_at 取左上角（不 spill）；dynamic 模式由
/// recalc_arrays 登记 spill 区域并检查 #SPILL!。columns 可超过网格宽
/// 16384（=SUM(SEQUENCE(1,16385)) = 134242305），只有动态锚点放不下时
/// 才由 recalc_arrays 报 #SPILL!。
fn fn_sequence(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let rows = match sequence_dim(vals, 0, 1.0, @value.max_row) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let cols = match sequence_dim(vals, 1, 1.0, 0) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if rows > sequence_max_cells / cols {
    return Value::Err(XlError::Value)
  }
  let start = match sequence_number_arg(vals, 2, 1.0) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  let step = match sequence_number_arg(vals, 3, 1.0) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  if !start.is_finite() || !step.is_finite() {
    return Value::Err(XlError::Num)
  }
  let cells : Array[Value] = []
  for r in 0..<rows {
    for c in 0..<cols {
      let v = start + (r * cols + c).to_double() * step
      if !v.is_finite() {
        return Value::Err(XlError::Num)
      }
      cells.push(Value::Num(v))
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn dynamic_cell(v : Value) -> Value {
  match v {
    Range(r) =>
      if r.rows == 1 && r.cols == 1 {
        dynamic_cell(r.cells[0])
      } else {
        v
      }
    Blank => Value::Num(0.0)
    _ => v
  }
}

///|
fn dynamic_array(rows : Int32, cols : Int32, cells : Array[Value]) -> Value {
  let normalized = cells.map(dynamic_cell)
  Value::Range(RangeValue::array(rows, cols, normalized))
}

///|
fn dynamic_bool_arg(
  vals : Array[Value],
  i : Int32,
  default : Bool,
) -> Result[Bool, XlError] {
  if i >= vals.length() || vals[i] == Blank {
    return Ok(default)
  }
  to_bool(scalarize(vals[i]))
}

///|
fn include_value(v : Value) -> Result[Bool, XlError] {
  to_bool(scalarize(v))
}

///|
fn fn_filter(ctx : Ctx, args : Array[Thunk]) -> Value {
  let saved_mode = ctx.mode
  ctx.mode = Array
  let vals = eager(args)
  ctx.mode = saved_mode
  let array = as_range(vals[0])
  if array.is_union() {
    return Value::Err(XlError::Value)
  }
  let include = as_range(vals[1])
  if include.is_union() {
    return Value::Err(XlError::Value)
  }
  let by_row = if include.rows == 1 && include.cols == 1 {
    true
  } else if include.rows == array.rows && include.cols == 1 {
    true
  } else if include.cols == array.cols && include.rows == 1 {
    false
  } else {
    return Value::Err(XlError::Value)
  }
  let selected : Array[Int32] = []
  let lines = if by_row { array.rows } else { array.cols }
  for i in 0..<lines {
    let cell = if include.rows == 1 && include.cols == 1 {
      include.cells[0]
    } else if by_row {
      include.cells[i]
    } else {
      include.cells[i]
    }
    match include_value(cell) {
      Ok(true) => selected.push(i)
      Ok(false) => ()
      Err(e) => return Value::Err(e)
    }
  }
  if selected.length() == 0 {
    if vals.length() < 3 || vals[2] == Blank {
      return Value::Err(XlError::Calc)
    }
    return scalarize(vals[2])
  }
  let rows = if by_row { selected.length() } else { array.rows }
  let cols = if by_row { array.cols } else { selected.length() }
  let cells : Array[Value] = []
  for r in 0..<rows {
    for c in 0..<cols {
      let sr = if by_row { selected[r] } else { r }
      let sc = if by_row { c } else { selected[c] }
      cells.push(array.cells[sr * array.cols + sc])
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn sort_type_rank(v : Value) -> Int32 {
  match v {
    Num(_) => 0
    Text(_) => 1
    Bool(_) => 2
    Blank => 3
    Err(e) =>
      match e {
        Div0 => 4
        NA => 5
        Name => 6
        Null => 7
        Num => 8
        Ref => 9
        Value => 10
        Calc => 11
        Spill => 12
        GettingData => 13
        Blocked => 14
      }
    Range(_) => 13
    Callable(_) => 14
    Omitted => 15
  }
}

///|
fn sort_cell_compare(a : Value, b : Value, descending : Bool) -> Int32 {
  let ra = sort_type_rank(a)
  let rb = sort_type_rank(b)
  let ord = if ra != rb {
    if ra < rb {
      -1
    } else {
      1
    }
  } else {
    match (a, b) {
      (Num(x), Num(y)) => if x < y { -1 } else if x > y { 1 } else { 0 }
      (Text(x), Text(y)) =>
        lex_compare(@value.unicode_lower(x), @value.unicode_lower(y))
      (Bool(x), Bool(y)) => if x == y { 0 } else if !x { -1 } else { 1 }
      (Err(x), Err(y)) => if x == y { 0 } else { -1 }
      _ => 0
    }
  }
  if descending {
    -ord
  } else {
    ord
  }
}

///|
fn stable_sort_indices(
  n : Int32,
  compare : (Int32, Int32) -> Int32,
) -> Array[Int32] {
  let mut src : Array[Int32] = []
  for i in 0..<n {
    src.push(i)
  }
  let mut width = 1
  while width < n {
    let dst : Array[Int32] = []
    for _ in 0..<n {
      dst.push(0)
    }
    let mut start = 0
    while start < n {
      let mid = if start + width < n { start + width } else { n }
      let stop = if start + 2 * width < n { start + 2 * width } else { n }
      let mut left = start
      let mut right = mid
      let mut out = start
      while left < mid || right < stop {
        if left < mid && (right >= stop || compare(src[left], src[right]) <= 0) {
          dst[out] = src[left]
          left += 1
        } else {
          dst[out] = src[right]
          right += 1
        }
        out += 1
      }
      start += 2 * width
    }
    src = dst
    width *= 2
  }
  src
}

///|
fn fn_sort(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let array = as_range(vals[0])
  if array.is_union() {
    return Value::Err(XlError::Value)
  }
  if array.rows == 1 && array.cols == 1 {
    match array.cells[0] {
      Err(e) => return Value::Err(e)
      _ => ()
    }
  }
  let by_col = match dynamic_bool_arg(vals, 3, false) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let lines = if by_col { array.cols } else { array.rows }
  let width = if by_col { array.rows } else { array.cols }
  let index = match sequence_number_arg(vals, 1, 1.0) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  if index < 1 || index > width {
    return Value::Err(XlError::Value)
  }
  let order = match sequence_number_arg(vals, 2, 1.0) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  if order != 1 && order != -1 {
    return Value::Err(XlError::Value)
  }
  let key = (line : Int32) => {
    if by_col {
      array.cells[(index - 1) * array.cols + line]
    } else {
      array.cells[line * array.cols + (index - 1)]
    }
  }
  let indices = stable_sort_indices(lines, (a, b) => {
    sort_cell_compare(key(a), key(b), order < 0)
  })
  let cells : Array[Value] = []
  for r in 0..<array.rows {
    for c in 0..<array.cols {
      let sr = if by_col { r } else { indices[r] }
      let sc = if by_col { indices[c] } else { c }
      cells.push(array.cells[sr * array.cols + sc])
    }
  }
  dynamic_array(array.rows, array.cols, cells)
}

///|
fn fn_sortby(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let array = as_range(vals[0])
  if array.is_union() || (array.rows == 1 && array.cols > 1) {
    return Value::Err(XlError::Value)
  }
  let keys : Array[RangeValue] = []
  let orders : Array[Int32] = []
  let mut i = 1
  while i < vals.length() {
    let key = as_range(vals[i])
    if key.is_union() || key.cols != 1 || key.rows != array.rows {
      return Value::Err(XlError::Value)
    }
    let order = if i + 1 < vals.length() {
      match sequence_number_arg(vals, i + 1, 1.0) {
        Ok(d) => d.trunc().to_int()
        Err(e) => return Value::Err(e)
      }
    } else {
      1
    }
    if order != 1 && order != -1 {
      return Value::Err(XlError::Value)
    }
    keys.push(key)
    orders.push(order)
    i += 2
  }
  let compare = (a : Int32, b : Int32) => {
    for k in 0..<keys.length() {
      let ord = sort_cell_compare(
        keys[k].cells[a],
        keys[k].cells[b],
        orders[k] < 0,
      )
      if ord != 0 {
        return ord
      }
    }
    0
  }
  let indices = stable_sort_indices(array.rows, compare)
  let cells : Array[Value] = []
  for r in 0..<array.rows {
    for c in 0..<array.cols {
      cells.push(array.cells[indices[r] * array.cols + c])
    }
  }
  dynamic_array(array.rows, array.cols, cells)
}

///|
fn unique_cell_key(v : Value) -> String {
  let (tag, payload) = match v {
    Num(d) => ("n", if d == 0.0 { "0" } else { d.to_string() })
    Text(s) => ("t", @value.unicode_lower(s))
    Bool(b) => ("b", if b { "1" } else { "0" })
    Err(e) => ("e", e.to_string())
    Blank => ("z", "")
    _ => ("x", "")
  }
  tag + payload.length().to_string() + ":" + payload
}

///|
fn unique_line_key(
  array : RangeValue,
  by_col : Bool,
  line : Int32,
  width : Int32,
) -> String {
  let mut key = ""
  for k in 0..<width {
    let v = if by_col {
      array.cells[k * array.cols + line]
    } else {
      array.cells[line * array.cols + k]
    }
    key = key + unique_cell_key(v)
  }
  key
}

///|
fn fn_unique(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let array = as_range(vals[0])
  if array.is_union() {
    return Value::Err(XlError::Value)
  }
  let by_col = match dynamic_bool_arg(vals, 1, false) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let exactly_once = match dynamic_bool_arg(vals, 2, false) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let lines = if by_col { array.cols } else { array.rows }
  let width = if by_col { array.rows } else { array.cols }
  let keys : Array[String] = []
  let entries : Map[String, (Int32, Int32)] = Map::new()
  for i in 0..<lines {
    let key = unique_line_key(array, by_col, i, width)
    keys.push(key)
    match entries.get(key) {
      Some((first, count)) => entries[key] = (first, count + 1)
      None => entries[key] = (i, 1)
    }
  }
  let selected : Array[Int32] = []
  for i in 0..<lines {
    let (first, count) = entries[keys[i]]
    if (exactly_once && count == 1) || (!exactly_once && first == i) {
      selected.push(i)
    }
  }
  if selected.length() == 0 {
    return Value::Err(XlError::Calc)
  }
  let rows = if by_col { array.rows } else { selected.length() }
  let cols = if by_col { selected.length() } else { array.cols }
  let cells : Array[Value] = []
  for r in 0..<rows {
    for c in 0..<cols {
      let sr = if by_col { r } else { selected[r] }
      let sc = if by_col { selected[c] } else { c }
      cells.push(array.cells[sr * array.cols + sc])
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn fn_randarray(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let rows = match sequence_dim(vals, 0, 1.0, @value.max_row) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let cols = match sequence_dim(vals, 1, 1.0, @value.max_col) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if rows > sequence_max_cells / cols {
    return Value::Err(XlError::Value)
  }
  let min = match sequence_number_arg(vals, 2, 0.0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let max = match sequence_number_arg(vals, 3, 1.0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let whole = match dynamic_bool_arg(vals, 4, false) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  if !min.is_finite() || !max.is_finite() {
    return Value::Err(XlError::Num)
  }
  if min > max {
    return Value::Err(XlError::Value)
  }
  let span = if whole {
    if min != min.trunc() || max != max.trunc() {
      return Value::Err(XlError::Value)
    }
    let lo = min.trunc()
    let hi = max.trunc()
    if lo > hi {
      return Value::Err(XlError::Value)
    }
    if hi - lo > 2147483646.0 {
      return Value::Err(XlError::Num)
    }
    lo
  } else {
    min
  }
  let cells : Array[Value] = []
  for _ in 0..<rows {
    for _ in 0..<cols {
      let v = if whole {
        let width = max.trunc() - span + 1.0
        if width <= 0.0 {
          return Value::Err(XlError::Value)
        }
        span + ctx.random.int(limit=width.to_int()).to_double()
      } else {
        ctx.random.double(min=span, max~)
      }
      if !v.is_finite() {
        return Value::Err(XlError::Num)
      }
      cells.push(Value::Num(v))
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn fn_rows(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  match vals[0] {
    Err(e) => Value::Err(e)
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Ref)
      } else {
        Value::Num(
          (if r.full_height { @value.max_row } else { r.rows }).to_double(),
        )
      }
    _ => Value::Num(1.0)
  }
}

///|
fn fn_columns(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  match vals[0] {
    Err(e) => Value::Err(e)
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Ref)
      } else {
        Value::Num(
          (if r.full_width { @value.max_col } else { r.cols }).to_double(),
        )
      }
    _ => Value::Num(1.0)
  }
}
