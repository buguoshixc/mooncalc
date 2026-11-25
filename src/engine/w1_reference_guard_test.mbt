// R1 reference guards: metadata-only functions must not materialize worksheet grids.

///|
fn reference_guard_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(output) => output.value
    Err(_) => panic()
  }
}

///|
fn reference_guard_grid() -> @engine.Grid {
  let grid = @engine.new_grid()
  // Make used-range metadata span the worksheet without populating the grid.
  grid.cells["XFD1048576"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid
}

///|
test "AREAS counts full-grid and whole-axis references without cells" {
  let grid = reference_guard_grid()
  assert_eq(
    reference_guard_eval("=AREAS(A1:XFD1048576)", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(1:1048576)", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(reference_guard_eval("=AREAS(A:XFD)", grid), @value.Value::Num(1.0))
  assert_eq(reference_guard_eval("=AREAS(1:1)", grid), @value.Value::Num(1.0))
  assert_eq(reference_guard_eval("=AREAS(A:A)", grid), @value.Value::Num(1.0))
  assert_eq(reference_guard_eval("=AREAS(A1:B2)", grid), @value.Value::Num(1.0))
}

///|
test "AREAS preserves union duplicate and intersection counts" {
  let grid = reference_guard_grid()
  assert_eq(
    reference_guard_eval("=AREAS((A1:A3,B1:B3,C1:C3))", grid),
    @value.Value::Num(3.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS((A1:A3,A1:A3))", grid),
    @value.Value::Num(2.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS((A1:XFD1048576,1:1))", grid),
    @value.Value::Num(2.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(A1:XFD1048576 A1:B2)", grid),
    @value.Value::Num(1.0),
  )
}

///|
test "AREAS keeps reference-producing arguments in metadata mode" {
  let grid = reference_guard_grid()
  assert_eq(
    reference_guard_eval("=AREAS(INDIRECT(\"A1:XFD1048576\"))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(OFFSET(A1,0,0,1048576,16384))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(INDEX(A1:XFD1048576,1,1))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(CHOOSE(1,A1:XFD1048576))", grid),
    @value.Value::Num(1.0),
  )
}

///|
test "AREAS metadata mode still evaluates value-producing subexpressions" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["A2"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  assert_eq(
    reference_guard_eval("=AREAS(OFFSET(A1,SUM(A1:A2),0,1,1))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(IF(SUM(A1:A2)=3,A1:XFD1048576,A1))", grid),
    @value.Value::Num(1.0),
  )
  grid.cells["B1"] = @engine.Cell::Formula("=A1:XFD1048576+0")
  assert_eq(reference_guard_eval("=AREAS(B1)", grid), @value.Value::Num(1.0))
  grid.cells["D1"] = @engine.Cell::Formula("=2")
  grid.cells["D2"] = @engine.Cell::Formula("=\"A1:XFD1048576\"")
  grid.cells["D3"] = @engine.Cell::Formula("=1")
  grid.cells["D4"] = @engine.Cell::Formula("=TRUE()")
  assert_eq(
    reference_guard_eval("=AREAS(OFFSET(A1,0,0,D1,1))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(INDIRECT(D2))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(CHOOSE(D3,A1:XFD1048576,A1))", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=AREAS(IF(D4,(A1,B1),A1))", grid),
    @value.Value::Num(2.0),
  )
}

///|
test "AREAS retains scalar error and invalid-reference behavior" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(
    @value.Value::Err(@value.XlError::NA),
  )
  assert_eq(reference_guard_eval("=AREAS(A1)", grid), @value.Value::Num(1.0))
  assert_eq(
    reference_guard_eval("=AREAS(1)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    reference_guard_eval("=AREAS(MISSING!A1:XFD1048576)", grid),
    @value.Value::Err(@value.XlError::Ref),
  )
}

///|
test "reference metadata functions use full worksheet dimensions" {
  let grid = reference_guard_grid()
  assert_eq(
    reference_guard_eval("=ROWS(A1:XFD1048576)", grid),
    @value.Value::Num(@value.max_row.to_double()),
  )
  assert_eq(
    reference_guard_eval("=COLUMNS(A1:XFD1048576)", grid),
    @value.Value::Num(@value.max_col.to_double()),
  )
  assert_eq(reference_guard_eval("=ROWS(1:1)", grid), @value.Value::Num(1.0))
  assert_eq(
    reference_guard_eval("=COLUMNS(1:1)", grid),
    @value.Value::Num(@value.max_col.to_double()),
  )
  assert_eq(
    reference_guard_eval("=ROWS(A:A)", grid),
    @value.Value::Num(@value.max_row.to_double()),
  )
  assert_eq(reference_guard_eval("=COLUMNS(A:A)", grid), @value.Value::Num(1.0))
  assert_eq(
    reference_guard_eval("=ISREF(A1:XFD1048576)", grid),
    @value.Value::Bool(true),
  )
  assert_eq(reference_guard_eval("=ISREF(1)", grid), @value.Value::Bool(false))
  assert_eq(
    reference_guard_eval("=SHEET(A1:XFD1048576)", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=SHEETS(A1:XFD1048576)", grid),
    @value.Value::Num(1.0),
  )
  assert_eq(
    reference_guard_eval("=ROWS((A1:A2,B1:B2))", grid),
    @value.Value::Err(@value.XlError::Ref),
  )
  let empty_grid = @engine.new_grid()
  assert_eq(
    reference_guard_eval("=COLUMNS(1:1 A:XFD)", empty_grid),
    @value.Value::Num(@value.max_col.to_double()),
  )
  assert_eq(
    reference_guard_eval("=ROWS(A:XFD 1:1)", empty_grid),
    @value.Value::Num(1.0),
  )
}

///|
test "AREAS callback counts metadata-only ranges and unions" {
  let full_grid = @value.Value::Range(
    @value.RangeValue::reference("", 1, 1, @value.max_row, @value.max_col, []),
  )
  assert_eq(
    @engine.w1_test_call("fn_areas", [full_grid], @engine.new_grid()),
    @value.Value::Num(1.0),
  )
  let full_row = @value.Value::Range(
    @value.RangeValue::reference("", 1, 1, 1, @value.max_col, []),
  )
  assert_eq(
    @engine.w1_test_call("fn_areas", [full_row], @engine.new_grid()),
    @value.Value::Num(1.0),
  )
  let area : @value.RangeArea = {
    sheet: "",
    row: 1,
    col: 1,
    rows: @value.max_row,
    cols: @value.max_col,
    cells: [],
  }
  let union = @value.Value::Range(@value.RangeValue::union([area, area]))
  assert_eq(
    @engine.w1_test_call("fn_areas", [union], @engine.new_grid()),
    @value.Value::Num(2.0),
  )
}

///|
test "value-consuming oversized references fail before allocation" {
  let grid = reference_guard_grid()
  assert_eq(
    reference_guard_eval("=SUM(A1:XFD1048576)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    reference_guard_eval("=OFFSET(A1,0,0,1048576,16384)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    reference_guard_eval("=FORMULATEXT(A1:XFD1048576)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "array callbacks and matrix products guard expanded output shapes" {
  let grid = reference_guard_grid()
  assert_eq(
    reference_guard_eval("=MAP(A:A,1:1,LAMBDA(a,b,a))", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    reference_guard_eval("=MMULT(SEQUENCE(16384,1),SEQUENCE(1,16384))", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    reference_guard_eval("=MUNIT(5000)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "W1 error arrays reject worksheet-sized output dimensions" {
  let pair = @value.Value::Range(
    @value.RangeValue::array(2, 1, [
      @value.Value::Num(1.0),
      @value.Value::Num(2.0),
    ]),
  )
  let huge_new_x = @value.Value::Range(
    @value.RangeValue::array(@value.max_row, @value.max_col, [
      @value.Value::Err(@value.XlError::NA),
    ]),
  )
  assert_eq(
    @engine.w1_test_call(
      "fn_trend",
      [pair, pair, huge_new_x],
      @engine.new_grid(),
    ),
    @value.Value::Err(@value.XlError::Value),
  )
}
