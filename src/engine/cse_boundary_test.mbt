// Real-Excel Q3 worksheet-edge CSE regressions.

///|
test "Q3 CSE selections stay valid through XFD and the last row" {
  let g = @engine.new_grid()
  let layout = @engine.new_array_layout()
  layout.set_cse("XFC1", "=SUM(XFC1)", 3, 2)
  layout.set_cse("XFD1", "=SUM(XFD1)", 1, 1)
  layout.set_cse("XFC1048576", "=SUM(XFC1048576)", 1, 2)
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.ranges["XFC1"], (3, 2))
  assert_eq(out.values["XFC1"], @value.Value::Num(0.0))
  assert_eq(out.values["XFD1"], @value.Value::Num(0.0))
  assert_eq(out.values["XFC2"], @value.Value::Num(0.0))
  assert_eq(out.values["XFD3"], @value.Value::Num(0.0))
  assert_eq(out.values["XFC1048576"], @value.Value::Num(0.0))
  assert_eq(out.values["XFD1048576"], @value.Value::Num(0.0))
}

///|
test "Q3 dynamic spill and invalid CSE overflow are contained" {
  let g = @engine.new_grid()
  let layout = @engine.new_array_layout()
  layout.set_dynamic("XFD1", "=SEQUENCE(1,2)")
  layout.set_cse("XFC1", "=SUM(XFC1)", 1, 3)
  layout.set_cse("XFC1048576", "=SUM(XFC1048576)", 2, 1)
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.cells["XFD1"].value, @value.Value::Err(@value.XlError::Spill))
  assert_eq(out.cells["XFC1"].value, @value.Value::Err(@value.XlError::Spill))
  assert_eq(out.cells["XFC1048576"].value, @value.Value::Err(@value.XlError::Spill))
}
