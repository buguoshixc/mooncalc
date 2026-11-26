///|
test "declared empty sheets behave as blank worksheets" {
  let g = grid([("DATA!A1", lit(5.0))])
  g.sheet_order = ["EMPTY", "DATA"]
  assert_num(evg("=Empty!A1", g), 0.0)
  assert_num(evg("=SUM(Empty!A:A)", g), 0.0)
  assert_eq(evg("=ISBLANK(Empty!A1)", g), @value.Value::Bool(true))
  assert_num(evg("=ROWS(Empty!A:A)", g), 1_048_576.0)
  assert_num(evg("=COLUMNS(Empty!1:1)", g), 16_384.0)
  assert_num(evg("=SUM(Empty:Data!A1)", g), 5.0)
  assert_err(evg("=NoSuch!A1", g), @value.XlError::Ref)
  g.cells["F1"] = f("=Empty!A1+1")
  let (state, init) = @engine.recalc_init(g, { now: None, })
  assert_num(init.cells["F1"].value, 1.0)
  g.cells["EMPTY!A1"] = lit(7.0)
  let out = @engine.recalc_update(state, g, ["EMPTY!A1"], { now: None, })
  assert_num(out.cells["F1"].value, 8.0)
}

///|
test "INDEX whole axes use full grid bounds with lazy blank reads" {
  let g = grid([
    ("A1", lit(1.0)),
    ("A3", lit(3.0)),
    ("B2", lit(2.0)),
  ])
  assert_num(evg("=INDEX(A:A,4)", g), 0.0)
  assert_num(evg("=INDEX(A:A,1048576)", g), 0.0)
  assert_err(evg("=INDEX(A:A,1048577)", g), @value.XlError::Ref)
  assert_err(evg("=INDEX(A:A,-1)", g), @value.XlError::Value)
  assert_err(evg("=INDEX(A:A,0,-1)", g), @value.XlError::Value)
  assert_num(evg("=ROWS(INDEX(A:A,0,1))", g), 1_048_576.0)
  assert_num(evg("=SUM(INDEX(A:A,0,1))", g), 4.0)
  assert_num(evg("=INDEX(1:1,16384)", g), 0.0)
  assert_err(evg("=INDEX(1:1,16385)", g), @value.XlError::Ref)
  assert_num(evg("=COLUMNS(INDEX(1:1,0,1))", g), 1.0)
  assert_num(evg("=INDEX(A:XFD,1048576,16384)", g), 0.0)
  assert_num(evg("=COLUMNS(INDEX(A:B,0,0))", g), 2.0)
  assert_err(evg("=INDEX(NoSuch!A:A,1)", g), @value.XlError::Ref)
}
