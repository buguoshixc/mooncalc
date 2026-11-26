// W5 non-LAMBDA array shaping. The answer keys in corpus/cases/w5.json were
// produced by desktop Excel; in particular, generated blanks are zero while
// text serialization preserves an empty cell as an empty field.

///|
fn w5_values(ctx : Ctx, args : Array[Thunk]) -> Array[Value] {
  let saved_mode = ctx.mode
  ctx.mode = Array
  let vals = eager(args)
  ctx.mode = saved_mode
  vals
}

///|
fn w5_input(v : Value) -> Result[RangeValue, XlError] {
  match v {
    Err(e) => Err(e)
    Range(r) =>
      if r.is_union() || r.three_d {
        Err(XlError::Value)
      } else {
        Ok(r)
      }
    _ => Ok(as_range(v))
  }
}

///|
fn w5_shape_ok(rows : Int32, cols : Int32) -> Bool {
  rows > 0 && cols > 0 && rows <= sequence_max_cells / cols
}

///|
fn w5_array(rows : Int32, cols : Int32, cells : Array[Value]) -> Value {
  if !w5_shape_ok(rows, cols) {
    Value::Err(XlError::Value)
  } else {
    dynamic_array(rows, cols, cells)
  }
}

///|
fn w5_number(v : Value) -> Result[Double, XlError] {
  match to_number(scalarize(v)) {
    Ok(d) => if d.is_finite() { Ok(d) } else { Err(XlError::Num) }
    Err(e) => Err(e)
  }
}

///|
fn w5_int(v : Value) -> Result[Int32, XlError] {
  match w5_number(v) {
    Ok(d) => Ok(d.trunc().to_int())
    Err(e) => Err(e)
  }
}

///|
fn w5_optional(vals : Array[Value], i : Int32) -> Bool {
  i >= vals.length() || vals[i] == Blank
}

// TAKE and DROP share clamping and sign rules. The returned pair is the
// zero-based start and length of the retained axis.

///|
fn w5_axis(
  vals : Array[Value],
  i : Int32,
  size : Int32,
  dropping : Bool,
) -> Result[(Int32, Int32), XlError] {
  if w5_optional(vals, i) {
    return Ok((0, size))
  }
  let d = match w5_number(vals[i]) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  let n = d.trunc()
  if n == 0.0 {
    return if dropping { Ok((0, size)) } else { Err(XlError::Calc) }
  }
  let magnitude = n.abs()
  if magnitude >= size.to_double() {
    return if dropping { Err(XlError::Calc) } else { Ok((0, size)) }
  }
  let count = magnitude.to_int()
  if n < 0.0 {
    Ok(if dropping { (0, size - count) } else { (size - count, count) })
  } else {
    Ok(if dropping { (count, size - count) } else { (0, count) })
  }
}

///|
fn w5_choose_indices(
  vals : Array[Value],
  size : Int32,
) -> Result[Array[Int32], XlError] {
  let selected : Array[Int32] = []
  for i in 1..<vals.length() {
    match vals[i] {
      Range(r) =>
        if r.is_union() || r.three_d {
          return Err(XlError::Value)
        } else {
          for cell in r.cells {
            match w5_index(cell, size) {
              Ok(index) => selected.push(index)
              Err(e) => return Err(e)
            }
          }
        }
      cell =>
        match w5_index(cell, size) {
          Ok(index) => selected.push(index)
          Err(e) => return Err(e)
        }
    }
  }
  Ok(selected)
}

///|
fn w5_index(v : Value, size : Int32) -> Result[Int32, XlError] {
  let d = match w5_number(v) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  let n = d.trunc()
  let index = if n < 0.0 { size.to_double() + n + 1.0 } else { n }
  if index < 1.0 || index > size.to_double() {
    Err(XlError::Value)
  } else {
    Ok(index.to_int() - 1)
  }
}

///|
fn w5_pad(v : Value, default : Value) -> Result[Value, XlError] {
  match scalarize(v) {
    Range(_) => Err(XlError::Value)
    Blank => Ok(default)
    cell => Ok(cell)
  }
}

// Text conversion -----------------------------------------------------------

///|
fn w5_text_cell(v : Value, strict : Bool) -> Result[String, XlError] {
  match scalarize(v) {
    Num(d) =>
      if d.is_finite() {
        Ok(number_to_text(d))
      } else {
        Err(XlError::Num)
      }
    Text(s) =>
      if strict {
        Ok("\"" + s.replace(old="\"", new="\"\"") + "\"")
      } else {
        Ok(s)
      }
    Bool(b) => Ok(if b { "TRUE" } else { "FALSE" })
    Blank | Omitted => Ok("")
    Err(e) => Ok(e.to_string())
    Callable(_) => Err(XlError::Value)
    Range(_) => Err(XlError::Value)
  }
}

///|
fn w5_format_arg(vals : Array[Value], i : Int32) -> Result[Bool, XlError] {
  if w5_optional(vals, i) {
    return Ok(false)
  }
  match w5_int(vals[i]) {
    Ok(0) => Ok(false)
    Ok(1) => Ok(true)
    Ok(_) => Err(XlError::Value)
    Err(e) => Err(e)
  }
}

///|
fn w5_array_text(r : RangeValue, strict : Bool) -> Result[String, XlError] {
  let mut out = if strict { "{" } else { "" }
  for row in 0..<r.rows {
    if row > 0 {
      let row_sep = if strict { ";" } else { ", " }
      out = out + row_sep
    }
    for col in 0..<r.cols {
      if col > 0 {
        let col_sep = if strict { "," } else { ", " }
        out = out + col_sep
      }
      let cell = match w5_text_cell(r.cells[row * r.cols + col], strict) {
        Ok(s) => s
        Err(e) => return Err(e)
      }
      out = out + cell
    }
  }
  if strict {
    out = out + "}"
  }
  if out.length() > 32767 {
    Err(XlError::Calc)
  } else {
    Ok(out)
  }
}

///|
/// ARRAYTOTEXT(array, [format]): concise flattening by default, or a strict
/// Excel array literal preserving rows, columns, types, errors and blanks.
fn fn_arraytotext(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let strict = match w5_format_arg(vals, 1) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let array = match vals[0] {
    Err(_) => RangeValue::array(1, 1, [vals[0]])
    v =>
      match w5_input(v) {
        Ok(r) => r
        Err(e) => return Value::Err(e)
      }
  }
  match w5_array_text(array, strict) {
    Ok(s) => Value::Text(s)
    Err(e) => Value::Err(e)
  }
}

///|
/// VALUETOTEXT(value, [format]) is scalar. In legacy normal mode Excel applies
/// implicit intersection before this call; array values have no reference
// position, so their top-left value is used.
fn fn_valuetotext(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let strict = match w5_format_arg(vals, 1) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let input = if ctx.mode == Normal {
    match vals[0] {
      Range(r) if r.is_ref => implicit_intersect(ctx, r)
      Range(r) => r.cells[0]
      v => v
    }
  } else {
    scalarize(vals[0])
  }
  match w5_text_cell(input, strict) {
    Ok(s) => Value::Text(s)
    Err(e) => Value::Err(e)
  }
}

// Selection and slicing -----------------------------------------------------

///|
fn fn_choosecols(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let indices = match w5_choose_indices(vals, array.cols) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  if !w5_shape_ok(array.rows, indices.length()) {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in 0..<array.rows {
    for index in indices {
      cells.push(array.cells[row * array.cols + index])
    }
  }
  dynamic_array(array.rows, indices.length(), cells)
}

///|
fn fn_chooserows(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let indices = match w5_choose_indices(vals, array.rows) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  if !w5_shape_ok(indices.length(), array.cols) {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for index in indices {
    for col in 0..<array.cols {
      cells.push(array.cells[index * array.cols + col])
    }
  }
  dynamic_array(indices.length(), array.cols, cells)
}

///|
fn fn_single(ctx : Ctx, args : Array[Thunk]) -> Value {
  match args[0]() {
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Value)
      } else if r.is_ref && ctx.mode == Normal {
        implicit_intersect(ctx, r)
      } else if r.is_ref && r.rows * r.cols != 1 {
        Value::Err(XlError::Value)
      } else {
        r.cells[0]
      }
    v => scalarize(v)
  }
}

///|
fn fn_take(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  fn_take_impl(ctx, vals)
}

fn fn_take_impl(ctx : Ctx, vals : Array[Value]) -> Value {
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let (row_start, rows) = match w5_axis(vals, 1, array.rows, false) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  let (col_start, cols) = match w5_axis(vals, 2, array.cols, false) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  if ctx.mode == Normal && vals.length() >= 3 {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in row_start..<(row_start + rows) {
    for col in col_start..<(col_start + cols) {
      cells.push(array.cells[row * array.cols + col])
    }
  }
  w5_array(rows, cols, cells)
}

///|
fn fn_drop(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  fn_drop_impl(ctx, vals)
}

fn fn_drop_impl(ctx : Ctx, vals : Array[Value]) -> Value {
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let (row_start, rows) = match w5_axis(vals, 1, array.rows, true) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  let (col_start, cols) = match w5_axis(vals, 2, array.cols, true) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  if ctx.mode == Normal && vals.length() >= 3 {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in row_start..<(row_start + rows) {
    for col in col_start..<(col_start + cols) {
      cells.push(array.cells[row * array.cols + col])
    }
  }
  w5_array(rows, cols, cells)
}

// Resizing and concatenation ------------------------------------------------

///|
fn fn_expand(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let rows = if w5_optional(vals, 1) {
    array.rows
  } else {
    match w5_int(vals[1]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  }
  let cols = if w5_optional(vals, 2) {
    array.cols
  } else {
    match w5_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  }
  if rows < array.rows ||
    cols < array.cols ||
    rows < 1 ||
    cols < 1 ||
    rows > @value.max_row ||
    cols > @value.max_col ||
    !w5_shape_ok(rows, cols) {
    return Value::Err(XlError::Value)
  }
  let pad = if vals.length() >= 4 {
    match w5_pad(vals[3], Value::Err(XlError::NA)) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    Value::Err(XlError::NA)
  }
  let cells : Array[Value] = []
  for row in 0..<rows {
    for col in 0..<cols {
      if row < array.rows && col < array.cols {
        cells.push(array.cells[row * array.cols + col])
      } else {
        cells.push(pad)
      }
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn fn_hstack(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let arrays : Array[RangeValue] = []
  let mut rows = 0
  let mut cols = 0
  for v in vals {
    let array = match w5_input(v) {
      Ok(r) => r
      Err(e) => return Value::Err(e)
    }
    if array.rows > rows {
      rows = array.rows
    }
    cols += array.cols
    arrays.push(array)
  }
  if !w5_shape_ok(rows, cols) {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for row in 0..<rows {
    for array in arrays {
      for col in 0..<array.cols {
        if row < array.rows {
          cells.push(array.cells[row * array.cols + col])
        } else {
          cells.push(Value::Err(XlError::NA))
        }
      }
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn fn_vstack(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let arrays : Array[RangeValue] = []
  let mut rows = 0
  let mut cols = 0
  for v in vals {
    let array = match w5_input(v) {
      Ok(r) => r
      Err(e) => return Value::Err(e)
    }
    rows += array.rows
    if array.cols > cols {
      cols = array.cols
    }
    arrays.push(array)
  }
  if !w5_shape_ok(rows, cols) {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for array in arrays {
    for row in 0..<array.rows {
      for col in 0..<cols {
        if col < array.cols {
          cells.push(array.cells[row * array.cols + col])
        } else {
          cells.push(Value::Err(XlError::NA))
        }
      }
    }
  }
  dynamic_array(rows, cols, cells)
}

// Flattening and transposition ---------------------------------------------

///|
fn w5_ignore_arg(vals : Array[Value]) -> Result[Int32, XlError] {
  if w5_optional(vals, 1) {
    return Ok(0)
  }
  match w5_int(vals[1]) {
    Ok(n) => if n >= 0 && n <= 3 { Ok(n) } else { Err(XlError::Value) }
    Err(e) => Err(e)
  }
}

///|
fn w5_ignored(v : Value, mode : Int32) -> Bool {
  ((mode == 1 || mode == 3) && scalarize(v) is Blank) ||
  ((mode == 2 || mode == 3) && scalarize(v) is Err(_))
}

///|
fn fn_tocol(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let ignore = match w5_ignore_arg(vals) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let by_col = match dynamic_bool_arg(vals, 2, false) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let cells : Array[Value] = []
  if by_col {
    for col in 0..<array.cols {
      for row in 0..<array.rows {
        let v = array.cells[row * array.cols + col]
        if !w5_ignored(v, ignore) {
          cells.push(v)
        }
      }
    }
  } else {
    for v in array.cells {
      if !w5_ignored(v, ignore) {
        cells.push(v)
      }
    }
  }
  if cells.length() == 0 {
    Value::Err(XlError::Calc)
  } else {
    dynamic_array(cells.length(), 1, cells)
  }
}

///|
fn fn_torow(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let ignore = match w5_ignore_arg(vals) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let by_col = match dynamic_bool_arg(vals, 2, false) {
    Ok(b) => b
    Err(e) => return Value::Err(e)
  }
  let cells : Array[Value] = []
  if by_col {
    for col in 0..<array.cols {
      for row in 0..<array.rows {
        let v = array.cells[row * array.cols + col]
        if !w5_ignored(v, ignore) {
          cells.push(v)
        }
      }
    }
  } else {
    for v in array.cells {
      if !w5_ignored(v, ignore) {
        cells.push(v)
      }
    }
  }
  if cells.length() == 0 {
    Value::Err(XlError::Calc)
  } else {
    dynamic_array(1, cells.length(), cells)
  }
}

///|
fn fn_transpose(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  let cells : Array[Value] = []
  for col in 0..<array.cols {
    for row in 0..<array.rows {
      cells.push(array.cells[row * array.cols + col])
    }
  }
  if ctx.mode == Normal && array.rows * array.cols > 1 {
    if ctx.function_names.length() > 1 {
      let outer = ctx.function_names[ctx.function_names.length() - 2]
      if outer == "COLUMNS" {
        return dynamic_cell(cells[0])
      }
      return Value::Err(XlError::Value)
    }
    return Value::Range(
      RangeValue::reference(
        ctx.current_sheet,
        1,
        1,
        array.cols,
        array.rows,
        cells.map(dynamic_cell),
      ),
    )
  }
  w5_array(array.cols, array.rows, cells)
}

// Wrapping ------------------------------------------------------------------

///|
fn fn_wrap(ctx : Ctx, args : Array[Thunk], by_col : Bool) -> Value {
  let vals = w5_values(ctx, args)
  let array = match w5_input(vals[0]) {
    Ok(r) => r
    Err(e) => return Value::Err(e)
  }
  if array.rows != 1 && array.cols != 1 {
    return Value::Err(XlError::Value)
  }
  let requested = match w5_int(vals[1]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if requested <= 0 {
    return Value::Err(XlError::Num)
  }
  let count = array.cells.length()
  // Excel does not emit trailing all-padding rows/columns when the requested
  // wrap length exceeds the number of values.
  let wrap = if requested < count { requested } else { count }
  let rows = if by_col { wrap } else { (count + wrap - 1) / wrap }
  let cols = if by_col { (count + wrap - 1) / wrap } else { wrap }
  if !w5_shape_ok(rows, cols) {
    return Value::Err(XlError::Value)
  }
  let pad = if vals.length() >= 3 {
    match w5_pad(vals[2], Value::Err(XlError::NA)) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    Value::Err(XlError::NA)
  }
  let cells : Array[Value] = []
  for row in 0..<rows {
    for col in 0..<cols {
      let index = if by_col { row + col * rows } else { row * cols + col }
      cells.push(if index < count { array.cells[index] } else { pad })
    }
  }
  dynamic_array(rows, cols, cells)
}

///|
fn fn_wrapcols(ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_wrap(ctx, args, true)
}

///|
fn fn_wraprows(ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_wrap(ctx, args, false)
}
