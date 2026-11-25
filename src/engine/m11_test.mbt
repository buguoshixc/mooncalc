// M11 reference regressions; expectations come from real Excel 2611 probes.

///|
fn m11_grid(cells : Array[(String, @value.Value)]) -> @engine.Grid {
  let g = @engine.new_grid()
  for (key, value) in cells {
    g.cells[key] = @engine.Cell::Literal(value)
  }
  g
}

///|
fn m11_eval(formula : String, g : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, g, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
test "3d references follow sheet order and reject scalar output" {
  let g = m11_grid([
    ("ZETA!A1", @value.Value::Num(1.0)),
    ("ALPHA!A1", @value.Value::Num(2.0)),
    ("MID!A1", @value.Value::Num(3.0)),
  ])
  g.sheet_order = ["ZETA", "ALPHA", "MID"]
  assert_eq(m11_eval("=SUM(Zeta:Mid!A1)", g), @value.Value::Num(6.0))
  assert_eq(m11_eval("=SUM(Alpha:Mid!A1)", g), @value.Value::Num(5.0))
  assert_eq(m11_eval("=SUM(Mid:Zeta!A1)", g), @value.Value::Num(6.0))
  assert_eq(m11_eval("=Zeta:Mid!A1", g), @value.Value::Err(@value.XlError::Ref))
  assert_eq(
    m11_eval("=SUM(Zeta:Nope!A1)", g),
    @value.Value::Err(@value.XlError::Name),
  )
}

///|
test "3d ranges and whole columns aggregate across sheets" {
  let g = m11_grid([
    ("ZETA!A1", @value.Value::Num(1.0)),
    ("ZETA!A2", @value.Value::Num(10.0)),
    ("ALPHA!A1", @value.Value::Num(2.0)),
    ("ALPHA!A2", @value.Value::Num(20.0)),
    ("MID!A1", @value.Value::Num(3.0)),
    ("MID!A2", @value.Value::Num(30.0)),
    ("ZETA!B1", @value.Value::Num(4.0)),
    ("ALPHA!B1", @value.Value::Num(5.0)),
    ("MID!B1", @value.Value::Num(6.0)),
  ])
  g.sheet_order = ["ZETA", "ALPHA", "MID"]
  assert_eq(m11_eval("=SUM(Zeta:Mid!A1:A2)", g), @value.Value::Num(66.0))
  assert_eq(m11_eval("=SUM(Zeta:Mid!B:B)", g), @value.Value::Num(15.0))
}

///|
test "sheet scoped names shadow workbook names and detect cycles" {
  let g = m11_grid([
    ("S1!A1", @value.Value::Num(7.0)),
    ("S2!A1", @value.Value::Num(70.0)),
  ])
  g.sheet_order = ["S1", "S2"]
  g.names["S1!SHADOW"] = "$A$1"
  g.names["SHADOW"] = "S2!$A$1"
  assert_eq(m11_eval("=S1!Shadow", g), @value.Value::Num(7.0))
  g.cells["S1!F1"] = @engine.Cell::Formula("=Shadow")
  g.cells["S2!F1"] = @engine.Cell::Formula("=Shadow")
  let out = @engine.recalc(g, { now: None, })
  assert_eq(out.cells["S1!F1"].value, @value.Value::Num(7.0))
  assert_eq(out.cells["S2!F1"].value, @value.Value::Num(70.0))
  g.names["S1!SELF"] = "Self"
  g.cells["S1!G1"] = @engine.Cell::Formula("=Self")
  let out2 = @engine.recalc(g, { now: None, })
  assert_eq(out2.cells["S1!G1"].value, @value.Value::Err(@value.XlError::Name))
}

///|
test "omitted arguments use function-specific Excel defaults" {
  let g = @engine.new_grid()
  assert_eq(m11_eval("=SUM(1,,2)", g), @value.Value::Num(3.0))
  assert_eq(m11_eval("=IF(TRUE,,2)", g), @value.Value::Num(0.0))
  assert_eq(m11_eval("=ROUND(1.5,)", g), @value.Value::Num(2.0))
  assert_eq(m11_eval("=LEFT(\"abc\",)", g), @value.Value::Text(""))
  assert_eq(m11_eval("=POWER(2,)", g), @value.Value::Num(1.0))
  assert_eq(m11_eval("=TEXT(1.5,)", g), @value.Value::Text(""))
  assert_eq(
    m11_eval("=INDEX(A1:B2,1,)", g),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "external workbook links are host injected and zero IO" {
  let g = m11_grid([("[BOOK.XLSX]DATA!A1", @value.Value::Num(7.0))])
  assert_eq(m11_eval("=[Book.xlsx]Data!A1", g), @value.Value::Num(7.0))
  assert_eq(
    m11_eval("=[Missing.xlsx]Data!A1", g),
    @value.Value::Err(@value.XlError::Ref),
  )
  assert_eq(m11_eval("=[Book.xlsx]Nope!A1", g), @value.Value::Num(7.0))
  let blank = m11_grid([("[BOOK.XLSX]DATA!A1", @value.Value::Blank)])
  assert_eq(m11_eval("=[Book.xlsx]Data!A1", blank), @value.Value::Num(0.0))
}

///|
test "r1c1 is opt in and resolves relative references at the host" {
  let g = m11_grid([
    ("A1", @value.Value::Num(1.0)),
    ("B1", @value.Value::Num(2.0)),
    ("A2", @value.Value::Num(4.0)),
    ("B2", @value.Value::Num(5.0)),
    ("D3", @value.Value::Num(9.0)),
  ])
  g.reference_style = "r1c1"
  g.cells["F1"] = @engine.Cell::Formula("=R1C1")
  g.cells["F2"] = @engine.Cell::Formula("=R2C2")
  g.cells["F3"] = @engine.Cell::Formula("=R[1]C[2]")
  g.cells["F4"] = @engine.Cell::Formula("=R1C1+A1")
  let out = @engine.recalc(g, { now: None, })
  assert_eq(out.cells["F1"].value, @value.Value::Num(1.0))
  assert_eq(out.cells["F2"].value, @value.Value::Num(5.0))
  assert_eq(out.cells["F3"].value, @value.Value::Num(0.0))
  assert_eq(out.cells["F4"].value, @value.Value::Err(@value.XlError::Name))
}

///|
test "r1c1 row column and range forms" {
  let g = m11_grid([
    ("A1", @value.Value::Num(1.0)),
    ("B1", @value.Value::Num(2.0)),
    ("C1", @value.Value::Num(3.0)),
    ("A2", @value.Value::Num(4.0)),
    ("B2", @value.Value::Num(5.0)),
    ("C2", @value.Value::Num(6.0)),
    ("A3", @value.Value::Num(7.0)),
    ("B3", @value.Value::Num(8.0)),
    ("C3", @value.Value::Num(9.0)),
  ])
  g.reference_style = "r1c1"
  g.cells["F5"] = @engine.Cell::Formula("=SUM(R1C1:R3C3)")
  g.cells["F6"] = @engine.Cell::Formula("=SUM(R[-5]C[-5]:R[-3]C[-3])")
  g.cells["F7"] = @engine.Cell::Formula("=SUM(R1)")
  g.cells["F8"] = @engine.Cell::Formula("=SUM(C1)")
  let out = @engine.recalc(g, { now: None, })
  assert_eq(out.cells["F5"].value, @value.Value::Num(45.0))
  assert_eq(out.cells["F6"].value, @value.Value::Num(45.0))
  assert_eq(out.cells["F7"].value, @value.Value::Num(6.0))
  assert_eq(out.cells["F8"].value, @value.Value::Num(12.0))
}

///|
test "incremental tracks 3d scoped and external precedents" {
  let g = m11_grid([
    ("ZETA!A1", @value.Value::Num(1.0)),
    ("ALPHA!A1", @value.Value::Num(2.0)),
    ("MID!A1", @value.Value::Num(3.0)),
    ("S1!A1", @value.Value::Num(4.0)),
    ("[BOOK.XLSX]DATA!A1", @value.Value::Num(7.0)),
  ])
  g.sheet_order = ["ZETA", "ALPHA", "MID", "S1"]
  g.names["S1!LOCAL"] = "ZETA!$A$1"
  g.cells["F1"] = @engine.Cell::Formula("=SUM(Zeta:Mid!A1)")
  g.cells["F2"] = @engine.Cell::Formula("=[Book.xlsx]Data!A1")
  g.cells["S1!F1"] = @engine.Cell::Formula("=S1!Local")
  let (state, _) = @engine.recalc_init(g, { now: None, })
  g.cells["ZETA!A1"] = @engine.Cell::Literal(@value.Value::Num(6.0))
  g.cells["ALPHA!A1"] = @engine.Cell::Literal(@value.Value::Num(5.0))
  g.cells["[BOOK.XLSX]DATA!A1"] = @engine.Cell::Literal(@value.Value::Num(9.0))
  let (out, report) = @engine.recalc_update_report(
    state,
    g,
    ["ZETA!A1", "ALPHA!A1", "[BOOK.XLSX]DATA!A1"],
    { now: None, },
  )
  assert_false(report.full_fallback)
  assert_eq(out.cells["F1"].value, @value.Value::Num(14.0))
  assert_eq(out.cells["F2"].value, @value.Value::Num(9.0))
  assert_eq(out.cells["S1!F1"].value, @value.Value::Num(6.0))
}

///|
test "explain traverses 3d scoped and external precedents" {
  let g = m11_grid([
    ("ZETA!A1", @value.Value::Err(@value.XlError::NA)),
    ("ALPHA!A1", @value.Value::Num(2.0)),
    ("MID!A1", @value.Value::Num(3.0)),
    ("S1!A1", @value.Value::Err(@value.XlError::Div0)),
    ("[BOOK.XLSX]DATA!A1", @value.Value::Err(@value.XlError::Value)),
  ])
  g.sheet_order = ["ZETA", "ALPHA", "MID", "S1"]
  g.names["S1!LOCAL"] = "$A$1"
  g.cells["F1"] = @engine.Cell::Formula("=SUM(Zeta:Mid!A1)")
  g.cells["S1!F1"] = @engine.Cell::Formula("=S1!Local")
  g.cells["F2"] = @engine.Cell::Formula("=[Book.xlsx]Data!A1")
  let three = @engine.explain_at_key("F1", g, { now: None, })
  assert_false(three.oversized)
  assert_true(three.sources.contains("ZETA!A1"))
  let scoped = @engine.explain_at_key("S1!F1", g, { now: None, })
  assert_true(scoped.sources.contains("S1!A1"))
  let external = @engine.explain_at_key("F2", g, { now: None, })
  assert_true(external.sources.contains("[BOOK.XLSX]DATA!A1"))
}

///|
test "incremental and explain disclose r1c1 fallback" {
  let g = m11_grid([("A1", @value.Value::Num(1.0))])
  g.reference_style = "r1c1"
  g.cells["F1"] = @engine.Cell::Formula("=R1C1+1/0")
  let (state, _) = @engine.recalc_init(g, { now: None, })
  g.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  let (_, report) = @engine.recalc_update_report(state, g, ["A1"], {
    now: None,
  })
  assert_true(report.full_fallback)
  assert_true(@engine.explain_at_key("F1", g, { now: None, }).oversized)
}
