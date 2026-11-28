// M12 dynamic-array regression tests; expectations come from real Excel 2611 probes.

///|
fn dyn_grid(cells : Array[(String, @value.Value)]) -> @engine.Grid {
  let g = @engine.new_grid()
  for (key, value) in cells {
    g.cells[key] = @engine.Cell::Literal(value)
  }
  g
}

///|
fn dyn_key(col : Int32, row : Int32) -> String {
  let labels = [
    "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P",
    "Q", "R", "S", "T",
  ]
  labels[col - 1] + row.to_string()
}

///|
fn dyn_eval(formula : String, g : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, g, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
test "filter selects rows and columns and handles empty results" {
  let g = dyn_grid([
    ("A1", @value.Value::Num(1.0)),
    ("A2", @value.Value::Num(2.0)),
    ("A3", @value.Value::Num(3.0)),
    ("B1", @value.Value::Num(4.0)),
    ("B2", @value.Value::Num(5.0)),
    ("B3", @value.Value::Num(6.0)),
    ("C1", @value.Value::Num(7.0)),
    ("C2", @value.Value::Num(8.0)),
    ("C3", @value.Value::Num(0.0)),
  ])
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=FILTER(A1:C3,A1:A3>1)")
  layout.set_dynamic("H4", "=FILTER(A1:C2,A3:C3)")
  layout.set_dynamic("M4", "=FILTER(A1:A3,A1:A3>9)")
  layout.set_dynamic("R4", "=FILTER(A1:A3,A1:A3>9,0)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.ranges["D4"], (2, 3))
  assert_eq(out.values["D4"], @value.Value::Num(2.0))
  assert_eq(out.values["F5"], @value.Value::Num(0.0))
  assert_eq(out.ranges["H4"], (2, 2))
  assert_eq(out.values["H4"], @value.Value::Num(1.0))
  assert_eq(out.values["I5"], @value.Value::Num(5.0))
  assert_eq(out.cells["M4"].value, @value.Value::Err(@value.XlError::Calc))
  assert_eq(out.cells["R4"].value, @value.Value::Num(0.0))
  assert_eq(dyn_eval("=FILTER(A1:A3,A1:A3>1)", g), @value.Value::Num(2.0))
}

///|
test "sort is stable and uses Excel type and error ordering" {
  let g = dyn_grid([
    ("A1", @value.Value::Num(3.0)),
    ("A2", @value.Value::Num(1.0)),
    ("A3", @value.Value::Num(2.0)),
    ("A4", @value.Value::Num(1.0)),
  ])
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=SORT(A1:A4)")
  layout.set_dynamic("H4", "=SORT(A1:A4,1,-1)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["D4"], @value.Value::Num(1.0))
  assert_eq(out.values["D5"], @value.Value::Num(1.0))
  assert_eq(out.values["D6"], @value.Value::Num(2.0))
  assert_eq(out.values["D7"], @value.Value::Num(3.0))
  assert_eq(out.values["H4"], @value.Value::Num(3.0))
  assert_eq(out.values["H7"], @value.Value::Num(1.0))
  let mixed = dyn_grid([
    ("A1", @value.Value::Text("a")),
    ("A2", @value.Value::Bool(false)),
    ("A3", @value.Value::Num(2.0)),
    ("A4", @value.Value::Blank),
    ("A5", @value.Value::Bool(true)),
    ("A6", @value.Value::Text("0")),
  ])
  let lm = @engine.new_array_layout()
  lm.set_dynamic("D4", "=SORT(A1:A6)")
  let om = @engine.recalc_arrays(mixed, lm, { now: None, })
  assert_eq(om.values["D4"], @value.Value::Num(2.0))
  assert_eq(om.values["D5"], @value.Value::Text("0"))
  assert_eq(om.values["D7"], @value.Value::Bool(false))
  assert_eq(om.values["D8"], @value.Value::Bool(true))
  assert_eq(om.values["D9"], @value.Value::Num(0.0))
}

///|
test "sortby supports multiple keys and stable ties" {
  let g = dyn_grid([
    ("A1", @value.Value::Num(10.0)),
    ("A2", @value.Value::Num(20.0)),
    ("A3", @value.Value::Num(30.0)),
    ("A4", @value.Value::Num(40.0)),
    ("B1", @value.Value::Num(1.0)),
    ("B2", @value.Value::Num(1.0)),
    ("B3", @value.Value::Num(2.0)),
    ("B4", @value.Value::Num(2.0)),
    ("C1", @value.Value::Num(3.0)),
    ("C2", @value.Value::Num(1.0)),
    ("C3", @value.Value::Num(4.0)),
    ("C4", @value.Value::Num(2.0)),
  ])
  let layout = @engine.new_array_layout()
  layout.set_dynamic("F4", "=SORTBY(A1:A4,B1:B4,1,C1:C4,-1)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["F4"], @value.Value::Num(10.0))
  assert_eq(out.values["F5"], @value.Value::Num(20.0))
  assert_eq(out.values["F6"], @value.Value::Num(30.0))
  assert_eq(out.values["F7"], @value.Value::Num(40.0))
}

///|
test "unique preserves types, folds text case and filters exactly-once rows" {
  let g = dyn_grid([
    ("A1", @value.Value::Text("1")),
    ("A2", @value.Value::Num(1.0)),
    ("A3", @value.Value::Bool(true)),
    ("A4", @value.Value::Blank),
    ("A5", @value.Value::Text("")),
    ("A6", @value.Value::Text("Alpha")),
    ("A7", @value.Value::Text("alpha")),
    ("A8", @value.Value::Num(1.0)),
  ])
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=UNIQUE(A1:A8)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.ranges["D4"], (6, 1))
  assert_eq(out.values["D4"], @value.Value::Text("1"))
  assert_eq(out.values["D5"], @value.Value::Num(1.0))
  assert_eq(out.values["D6"], @value.Value::Bool(true))
  assert_eq(out.values["D7"], @value.Value::Num(0.0))
  assert_eq(out.values["D8"], @value.Value::Text(""))
  assert_eq(out.values["D9"], @value.Value::Text("Alpha"))
  let once = dyn_grid([
    ("A1", @value.Value::Num(1.0)),
    ("A2", @value.Value::Num(2.0)),
    ("A3", @value.Value::Num(1.0)),
  ])
  assert_eq(dyn_eval("=UNIQUE(A1:A3,,TRUE)", once), @value.Value::Num(2.0))
}

///|
test "rows and columns preserve whole-axis and spill dimensions" {
  let g = dyn_grid([
    ("A1", @value.Value::Num(1.0)),
    ("A5", @value.Value::Num(5.0)),
  ])
  assert_eq(dyn_eval("=ROWS(A:A)", g), @value.Value::Num(1048576.0))
  assert_eq(dyn_eval("=ROWS(2:5)", g), @value.Value::Num(4.0))
  assert_eq(dyn_eval("=COLUMNS(A:C)", g), @value.Value::Num(3.0))
  assert_eq(
    dyn_eval("=ROWS((A1:A2,B1:B3))", g),
    @value.Value::Err(@value.XlError::Ref),
  )
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=SEQUENCE(3,2)")
  g.cells["F1"] = @engine.Cell::Formula("=ROWS(D4#)")
  g.cells["F2"] = @engine.Cell::Formula("=COLUMNS(D4#)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.cells["F1"].value, @value.Value::Num(3.0))
  assert_eq(out.cells["F2"].value, @value.Value::Num(2.0))
}

///|
test "randarray shape and numeric properties" {
  let g = @engine.new_grid()
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=RANDARRAY(20,4)")
  layout.set_dynamic("J4", "=RANDARRAY(20,1,1,10,TRUE)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.ranges["D4"], (20, 4))
  assert_eq(out.ranges["J4"], (20, 1))
  for r in 0..<20 {
    for c in 0..<4 {
      let key = dyn_key(4 + c, 4 + r)
      match out.values[key] {
        Num(v) => assert_true(v >= 0.0 && v < 1.0)
        _ => panic()
      }
    }
    let key = dyn_key(10, 4 + r)
    match out.values[key] {
      Num(v) => assert_true(v >= 1.0 && v <= 10.0 && v == v.trunc())
      _ => panic()
    }
  }
}

///|
test "randarray defaults to a 1x1 random number in normal and dynamic modes" {
  let grid = @engine.new_grid()
  for _ in 0..<64 {
    match dyn_eval("=RANDARRAY()", grid) {
      Num(v) => assert_true(v >= 0.0 && v < 1.0)
      _ => panic()
    }
  }
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=RANDARRAY()")
  layout.set_dynamic("J4", "=RANDARRAY(,,5,9,TRUE)")
  let out = @engine.recalc_arrays(grid, layout, { now: None, })
  assert_eq(out.ranges["D4"], (1, 1))
  assert_eq(out.ranges["J4"], (1, 1))
  match out.values["D4"] {
    Num(v) => assert_true(v >= 0.0 && v < 1.0)
    _ => panic()
  }
  match out.values["J4"] {
    Num(v) => assert_true(v >= 5.0 && v <= 9.0 && v == v.trunc())
    _ => panic()
  }
}

///|
test "randarray errors and spill blocking match Excel" {
  assert_eq(
    dyn_eval("=RANDARRAY(0)", @engine.new_grid()),
    @value.Value::Err(@value.XlError::Calc),
  )
  assert_eq(
    dyn_eval("=RANDARRAY(-1)", @engine.new_grid()),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    dyn_eval("=RANDARRAY(2,2,10,1)", @engine.new_grid()),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    dyn_eval("=RANDARRAY(2,2,1.9,5.9,TRUE)", @engine.new_grid()),
    @value.Value::Err(@value.XlError::Value),
  )
  let g = dyn_grid([("E4", @value.Value::Num(99.0))])
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=RANDARRAY(2,2,1,2,TRUE)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.cells["D4"].value, @value.Value::Err(@value.XlError::Spill))
}

///|
test "dynamic functions integrate with spill references and omitted arguments" {
  let g = dyn_grid([
    ("A1", @value.Value::Num(3.0)),
    ("A2", @value.Value::Num(1.0)),
    ("A3", @value.Value::Num(2.0)),
  ])
  g.cells["F1"] = @engine.Cell::Formula("=SUM(D4#)")
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=SORT(A1:A3,,,FALSE)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["D4"], @value.Value::Num(1.0))
  assert_eq(out.values["D6"], @value.Value::Num(3.0))
  assert_eq(out.cells["F1"].value, @value.Value::Num(6.0))
  assert_eq(dyn_eval("=UNIQUE(A1:A3,TRUE)", g), @value.Value::Num(3.0))
}
