///|
test "W2 byte functions and text boundary profile" {
  assert_text(ev("=LEFTB(\"ｶﾀｶﾅ\",4)"), "ｶﾀ")
  assert_text(ev("=MIDB(\"ｶﾀｶﾅ\",1,2)"), "ｶ")
  assert_text(ev("=RIGHTB(\"ab漢字\")"), " ")
  assert_num(ev("=LENB(\"é\")"), 2.0)
  assert_text(ev("=TEXTBEFORE(\"ABab\",\"ab\",1,0)"), "AB")
  assert_text(ev("=TEXTBEFORE(\"ABab\",\"ab\",1,1)"), "")
  assert_text(ev("=PHONETIC(\"ひらがな\")"), "ヒラｶﾞナ")
  let g = @engine.new_grid()
  g.cells["A1"] = @engine.Cell::Formula("=A2")
  g.cells["A2"] = @engine.Cell::Literal(@value.Value::Text("漢字"))
  assert_text(evg("=PHONETIC(A1)", g), "")
}

///|
test "W2 OFFSET rejects union bases as values and preserves valid references" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["B1"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  grid.cells["A2"] = @engine.Cell::Literal(@value.Value::Num(3.0))
  assert_eq(
    evg("=OFFSET((A1,B1),0,0)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    evg("=OFFSET(1,0,0)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(evg("=OFFSET(A1,1,0)", grid), @value.Value::Num(3.0))
  assert_eq(
    evg("=AREAS(OFFSET(A:A,0,0))", grid),
    @value.Value::Num(1.0),
  )
}

///|
test "W2 TEXTSPLIT omitted row delimiter and delimiter arrays" {
  let layout = @engine.new_array_layout()
  layout.set_dynamic("F1", "=TEXTSPLIT(\"aXbXc\",\"x\",,FALSE,1)")
  let out = @engine.recalc_arrays(@engine.new_grid(), layout, { now: None, })
  assert_eq(out.ranges["F1"], (1, 3))
  assert_eq(out.values["F1"], @value.Value::Text("a"))
  assert_eq(out.values["G1"], @value.Value::Text("b"))
  assert_eq(out.values["H1"], @value.Value::Text("c"))

  let layout2 = @engine.new_array_layout()
  layout2.set_dynamic("E1", "=TEXTSPLIT(\"A,a;B,b\",{\",\",\";\"},,TRUE,1)")
  let out2 = @engine.recalc_arrays(@engine.new_grid(), layout2, { now: None, })
  assert_eq(out2.ranges["E1"], (1, 4))
  assert_eq(out2.values["E1"], @value.Value::Text("A"))
  assert_eq(out2.values["F1"], @value.Value::Text("a"))
  assert_eq(out2.values["G1"], @value.Value::Text("B"))
  assert_eq(out2.values["H1"], @value.Value::Text("b"))
}
