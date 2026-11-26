///|
test "SINGLE and legacy TAKE/DROP mode boundaries follow Excel" {
  let g = grid([
    ("A1", lit(1.0)),
    ("A2", lit(2.0)),
    ("A3", lit(3.0)),
    ("B1", lit(4.0)),
    ("B2", lit(5.0)),
    ("B3", lit(6.0)),
  ])
  assert_num(evg("=SINGLE(A1)", g), 1.0)
  assert_num(evg("=SINGLE({1,2})", g), 1.0)
  assert_err(evg("=SINGLE(A1:B2)", g), @value.XlError::Value)
  assert_err(evg("=TAKE(A1:B3,2,1)", g), @value.XlError::Value)
  assert_err(evg("=TAKE(A1:B3,2,0)", g), @value.XlError::Calc)
  assert_err(evg("=DROP(A1:B3,1,0)", g), @value.XlError::Value)

  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=TAKE(A1:B3,2,0)")
  let take_out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(take_out.cells["D4"].value, @value.Value::Err(@value.XlError::Calc))
  let layout2 = @engine.new_array_layout()
  layout2.set_dynamic("D4", "=DROP(A1:B3,1,0)")
  let drop_out = @engine.recalc_arrays(g, layout2, { now: None, })
  assert_num(drop_out.values["D4"], 2.0)
  assert_num(drop_out.values["E4"], 5.0)
  assert_num(drop_out.values["D5"], 3.0)
  assert_num(drop_out.values["E5"], 6.0)
}
