// W5 regressions exercise the registered functions through the public engine
// API so the test package does not depend on package-private callbacks or types.

///|
fn w5_columns() -> Array[String] {
  [
    "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P",
  ]
}

///|
fn w5_grid(
  rows : Int32,
  cols : Int32,
  vals : Array[@value.Value],
) -> @engine.Grid raise {
  assert_eq(vals.length(), rows * cols)
  let grid = @engine.new_grid()
  let columns = w5_columns()
  for row in 0..<rows {
    for col in 0..<cols {
      grid.cells["\{columns[col]}\{row + 1}"] = @engine.Cell::Literal(
        vals[row * cols + col],
      )
    }
  }
  grid
}

///|
fn w5_nums(vals : Array[Double]) -> Array[@value.Value] {
  vals.map(v => @value.Value::Num(v))
}

///|
fn w5_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn w5_assert_spill(
  formula : String,
  grid : @engine.Grid,
  rows : Int32,
  cols : Int32,
  vals : Array[@value.Value],
) -> Unit raise {
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", formula)
  let out = @engine.recalc_arrays(grid, layout, { now: None, })
  assert_eq(out.ranges.get("D4"), Some((rows, cols)))
  let columns = w5_columns()
  for row in 0..<rows {
    for col in 0..<cols {
      let key = "\{columns[col + 3]}\{row + 4}"
      let actual = out.values.get(key)
      assert_eq(
        actual,
        Some(vals[row * cols + col]),
        msg="\{formula} at \{key}: \{actual}",
      )
    }
  }
}

///|
fn w5_assert_err(
  formula : String,
  grid : @engine.Grid,
  expected : @value.XlError,
) -> Unit raise {
  assert_eq(w5_eval(formula, grid), @value.Value::Err(expected))
}

///|
test "W5 ARRAYTOTEXT preserves strict shape types quotes and blanks" {
  let source = w5_grid(2, 2, [
    @value.Value::Num(1.0),
    @value.Value::Text("alpha"),
    @value.Value::Bool(true),
    @value.Value::Err(@value.XlError::NA),
  ])
  assert_eq(
    w5_eval("=ARRAYTOTEXT(A1:B2)", source),
    @value.Value::Text("1, alpha, TRUE, #N/A"),
  )
  assert_eq(
    w5_eval("=ARRAYTOTEXT(A1:B2,1)", source),
    @value.Value::Text("{1,\"alpha\";TRUE,#N/A}"),
  )
  let quoted = w5_grid(1, 2, [
    @value.Value::Text("a,b"),
    @value.Value::Text("a\"b"),
  ])
  assert_eq(
    w5_eval("=ARRAYTOTEXT(A1:B1,1)", quoted),
    @value.Value::Text("{\"a,b\",\"a\"\"b\"}"),
  )
  let blanks = w5_grid(2, 2, [
    @value.Value::Blank,
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
    @value.Value::Blank,
  ])
  assert_eq(
    w5_eval("=ARRAYTOTEXT(A1:B2)", blanks),
    @value.Value::Text(", 2, 3, "),
  )
  assert_eq(
    w5_eval("=ARRAYTOTEXT(A1:B2,1)", blanks),
    @value.Value::Text("{,2;3,}"),
  )
  assert_eq(w5_eval("=ARRAYTOTEXT(42,1)", source), @value.Value::Text("{42}"))
  assert_eq(w5_eval("=ARRAYTOTEXT(#N/A)", source), @value.Value::Text("#N/A"))
  assert_eq(
    w5_eval("=ARRAYTOTEXT(#N/A,1)", source),
    @value.Value::Text("{#N/A}"),
  )
  w5_assert_err("=ARRAYTOTEXT(1,2)", source, @value.XlError::Value)
}

///|
test "W5 VALUETOTEXT scalarizes and stringifies errors" {
  let grid = @engine.new_grid()
  assert_eq(
    w5_eval("=VALUETOTEXT(\"hello\")", grid),
    @value.Value::Text("hello"),
  )
  assert_eq(
    w5_eval("=VALUETOTEXT(\"hello\",1)", grid),
    @value.Value::Text("\"hello\""),
  )
  assert_eq(
    w5_eval("=VALUETOTEXT(#DIV/0!,1)", grid),
    @value.Value::Text("#DIV/0!"),
  )
  assert_eq(w5_eval("=VALUETOTEXT(,1)", grid), @value.Value::Text(""))
  assert_eq(w5_eval("=VALUETOTEXT({1,2;3,4})", grid), @value.Value::Text("1"))
  w5_assert_err("=VALUETOTEXT(1,-1)", grid, @value.XlError::Value)
}

///|
test "W5 CHOOSECOLS and CHOOSEROWS flatten indices and resolve negatives" {
  let grid = w5_grid(2, 3, w5_nums([1.0, 2.0, 3.0, 4.0, 5.0, 6.0]))
  w5_assert_spill("=CHOOSECOLS(A1:C2,-1,1)", grid, 2, 2, [
    @value.Value::Num(3.0),
    @value.Value::Num(1.0),
    @value.Value::Num(6.0),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=CHOOSECOLS(A1:C2,{1,3})", grid, 2, 2, [
    @value.Value::Num(1.0),
    @value.Value::Num(3.0),
    @value.Value::Num(4.0),
    @value.Value::Num(6.0),
  ])
  w5_assert_spill("=CHOOSEROWS(A1:C2,-1,-2)", grid, 2, 3, [
    @value.Value::Num(4.0),
    @value.Value::Num(5.0),
    @value.Value::Num(6.0),
    @value.Value::Num(1.0),
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
  ])
  w5_assert_err("=CHOOSECOLS(A1:C2,0)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSEROWS(A1:C2,3)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSECOLS(A1:C2,\"x\")", grid, @value.XlError::Value)
}

///|
test "W5 CHOOSE guards negative boundaries and extreme indices" {
  let grid = w5_grid(2, 3, w5_nums([1.0, 2.0, 3.0, 4.0, 5.0, 6.0]))
  w5_assert_spill("=CHOOSECOLS(A1:C2,-3)", grid, 2, 1, [
    @value.Value::Num(1.0),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=CHOOSECOLS(A1:C2,-1.9)", grid, 2, 1, [
    @value.Value::Num(3.0),
    @value.Value::Num(6.0),
  ])
  w5_assert_spill("=CHOOSEROWS(A1:C2,{-1,1})", grid, 2, 3, [
    @value.Value::Num(4.0),
    @value.Value::Num(5.0),
    @value.Value::Num(6.0),
    @value.Value::Num(1.0),
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
  ])
  w5_assert_err("=CHOOSECOLS(A1:C2,-4)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSEROWS(A1:C2,-3)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSECOLS(A1:C2,-1E308)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSEROWS(A1:C2,-1E308)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSECOLS(A1:C2,1E308)", grid, @value.XlError::Value)
  w5_assert_err("=CHOOSEROWS(A1:C2,1E308)", grid, @value.XlError::Value)
}

///|
test "W5 TAKE and DROP clamp signs and reject empty results" {
  let grid = w5_grid(
    4,
    3,
    w5_nums([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0]),
  )
  w5_assert_spill("=TAKE(A1:C4,-2,-2)", grid, 2, 2, [
    @value.Value::Num(8.0),
    @value.Value::Num(9.0),
    @value.Value::Num(11.0),
    @value.Value::Num(12.0),
  ])
  w5_assert_spill(
    "=TAKE(A1:C4,,99)",
    grid,
    4,
    3,
    w5_nums([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0]),
  )
  w5_assert_spill("=DROP(A1:C4,1,1)", grid, 3, 2, [
    @value.Value::Num(5.0),
    @value.Value::Num(6.0),
    @value.Value::Num(8.0),
    @value.Value::Num(9.0),
    @value.Value::Num(11.0),
    @value.Value::Num(12.0),
  ])
  w5_assert_spill("=DROP(A1:C4,-1,-1)", grid, 3, 2, [
    @value.Value::Num(1.0),
    @value.Value::Num(2.0),
    @value.Value::Num(4.0),
    @value.Value::Num(5.0),
    @value.Value::Num(7.0),
    @value.Value::Num(8.0),
  ])
  w5_assert_err("=TAKE(A1:C4,0)", grid, @value.XlError::Calc)
  w5_assert_err("=TAKE(A1:C4,1,0)", grid, @value.XlError::Calc)
  w5_assert_err("=DROP(A1:C4,99)", grid, @value.XlError::Calc)
}

///|
test "W5 EXPAND pads without replacing source blanks or errors" {
  let grid = w5_grid(2, 2, [
    @value.Value::Blank,
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
    @value.Value::Err(@value.XlError::NA),
  ])
  w5_assert_spill("=EXPAND(A1:B2,3,3,0)", grid, 3, 3, [
    @value.Value::Num(0.0),
    @value.Value::Num(2.0),
    @value.Value::Num(0.0),
    @value.Value::Num(3.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(0.0),
    @value.Value::Num(0.0),
    @value.Value::Num(0.0),
    @value.Value::Num(0.0),
  ])
  w5_assert_spill("=EXPAND(A1:B2,3)", grid, 3, 2, [
    @value.Value::Num(0.0),
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Err(@value.XlError::NA),
  ])
  w5_assert_err("=EXPAND(A1:B2,1)", grid, @value.XlError::Value)
  w5_assert_err("=EXPAND(A1:B2,0)", grid, @value.XlError::Value)
}

///|
test "W5 HSTACK and VSTACK pad short axes with N/A and broadcast scalars" {
  let grid = w5_grid(2, 1, w5_nums([1.0, 2.0]))
  w5_assert_spill("=HSTACK(A1:A2,{10,20})", grid, 2, 3, [
    @value.Value::Num(1.0),
    @value.Value::Num(10.0),
    @value.Value::Num(20.0),
    @value.Value::Num(2.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Err(@value.XlError::NA),
  ])
  w5_assert_spill("=HSTACK(A1:A2,9)", grid, 2, 2, [
    @value.Value::Num(1.0),
    @value.Value::Num(9.0),
    @value.Value::Num(2.0),
    @value.Value::Err(@value.XlError::NA),
  ])
  w5_assert_spill("=VSTACK(A1:A2,9)", grid, 3, 1, [
    @value.Value::Num(1.0),
    @value.Value::Num(2.0),
    @value.Value::Num(9.0),
  ])
  let matrix = w5_grid(2, 2, w5_nums([1.0, 2.0, 3.0, 4.0]))
  w5_assert_spill("=VSTACK(A1:B2,{5})", matrix, 3, 2, [
    @value.Value::Num(1.0),
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
    @value.Value::Num(4.0),
    @value.Value::Num(5.0),
    @value.Value::Err(@value.XlError::NA),
  ])
}

///|
test "W5 TOCOL and TOROW support scan order and all ignore modes" {
  let grid = w5_grid(2, 2, [
    @value.Value::Num(1.0),
    @value.Value::Blank,
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=TOCOL(A1:B2)", grid, 4, 1, [
    @value.Value::Num(1.0),
    @value.Value::Num(0.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=TOCOL(A1:B2,0,TRUE)", grid, 4, 1, [
    @value.Value::Num(1.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(0.0),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=TOCOL(A1:B2,3)", grid, 2, 1, [
    @value.Value::Num(1.0),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=TOROW(A1:B2,1)", grid, 1, 3, [
    @value.Value::Num(1.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(4.0),
  ])
  w5_assert_spill("=TOROW(A1:B2,2,TRUE)", grid, 1, 3, [
    @value.Value::Num(1.0),
    @value.Value::Num(0.0),
    @value.Value::Num(4.0),
  ])
  w5_assert_err("=TOCOL(A1:B2,4)", grid, @value.XlError::Value)
}

///|
test "W5 TRANSPOSE swaps shape and normalizes source blanks" {
  let grid = w5_grid(2, 3, [
    @value.Value::Blank,
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Text("x"),
    @value.Value::Bool(true),
    @value.Value::Num(5.0),
    @value.Value::Num(6.0),
  ])
  w5_assert_spill("=TRANSPOSE(A1:C2)", grid, 3, 2, [
    @value.Value::Num(0.0),
    @value.Value::Bool(true),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(5.0),
    @value.Value::Text("x"),
    @value.Value::Num(6.0),
  ])
}

///|
test "W5 TRANSPOSE normal mode returns the top-left array value" {
  let grid = w5_grid(3, 1, w5_nums([1.0, 2.0, 3.0]))
  assert_eq(w5_eval("=TRANSPOSE(A1:A3)", grid), @value.Value::Num(1.0))
  let grid2 = w5_grid(2, 2, w5_nums([1.0, 2.0, 3.0, 4.0]))
  w5_assert_err("=TRANSPOSE(A1:B2)", grid2, @value.XlError::Value)
  assert_eq(w5_eval("=1+TRANSPOSE(A1:A3)", grid), @value.Value::Num(2.0))
  w5_assert_err("=SUM(TRANSPOSE(A1:A3))", grid, @value.XlError::Value)
  w5_assert_err("=TRANSPOSE(1/0)", grid, @value.XlError::Div0)
}

///|
test "W5 WRAPCOLS and WRAPROWS use distinct fill orders and validate width" {
  let grid = w5_grid(1, 7, w5_nums([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]))
  w5_assert_spill("=WRAPCOLS(A1:G1,3)", grid, 3, 3, [
    @value.Value::Num(1.0),
    @value.Value::Num(4.0),
    @value.Value::Num(7.0),
    @value.Value::Num(2.0),
    @value.Value::Num(5.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Num(3.0),
    @value.Value::Num(6.0),
    @value.Value::Err(@value.XlError::NA),
  ])
  w5_assert_spill("=WRAPROWS(A1:G1,3)", grid, 3, 3, [
    @value.Value::Num(1.0),
    @value.Value::Num(2.0),
    @value.Value::Num(3.0),
    @value.Value::Num(4.0),
    @value.Value::Num(5.0),
    @value.Value::Num(6.0),
    @value.Value::Num(7.0),
    @value.Value::Err(@value.XlError::NA),
    @value.Value::Err(@value.XlError::NA),
  ])
  w5_assert_spill(
    "=WRAPCOLS(A1:G1,10)",
    grid,
    7,
    1,
    w5_nums([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]),
  )
  let matrix = w5_grid(2, 2, w5_nums([1.0, 2.0, 3.0, 4.0]))
  w5_assert_err("=WRAPCOLS(A1:B2,2)", matrix, @value.XlError::Value)
  w5_assert_err("=WRAPROWS(A1:G1,0)", grid, @value.XlError::Num)
  w5_assert_err("=WRAPROWS(A1:G1,-1)", grid, @value.XlError::Num)
  w5_assert_err("=WRAPROWS(A1:G1,\"x\")", grid, @value.XlError::Value)
}
