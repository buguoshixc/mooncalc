// LAMBDA/LET/callback regressions from real Excel 2611 W5 probes.

///|
fn lambda_ev(formula : String, g : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, g, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
test "lambda direct invocation and named recursion" {
  let g = @engine.new_grid()
  assert_eq(lambda_ev("=LAMBDA(x,x+1)(4)", g), @value.Value::Num(5.0))
  assert_eq(lambda_ev("=LAMBDA(a,b,a^2+b^2)(3,4)", g), @value.Value::Num(25.0))
  assert_eq(
    lambda_ev("=LAMBDA(txt,UPPER(txt))(\"mix\")", g),
    @value.Value::Text("MIX"),
  )
  g.names["SQUARE"] = "=LAMBDA(x,x^2)"
  g.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(7.0))
  assert_eq(lambda_ev("=SQUARE(A1)", g), @value.Value::Num(49.0))
  g.names["FACTX"] = "=LAMBDA(n,IF(n<=1,1,n*FACTX(n-1)))"
  assert_eq(lambda_ev("=FACTX(5)", g), @value.Value::Num(120.0))
}

///|
test "lambda omission identity differs from blank references" {
  let g = @engine.new_grid()
  assert_eq(
    lambda_ev("=LAMBDA(x,y,ISOMITTED(y))(1,)", g),
    @value.Value::Bool(true),
  )
  assert_eq(
    lambda_ev("=LAMBDA(x,y,ISOMITTED(y))(1,2)", g),
    @value.Value::Bool(false),
  )
  assert_eq(
    lambda_ev("=LAMBDA(x,ISOMITTED(x))()", g),
    @value.Value::Err(@value.XlError::Value),
  )
  g.names["OPTIONAL"] = "=LAMBDA(x,ISOMITTED(x))"
  assert_eq(
    lambda_ev("=OPTIONAL(1,)", g),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "let binds sequentially and preserves arrays" {
  let g = @engine.new_grid()
  g.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(4.0))
  assert_eq(lambda_ev("=LET(x,5,SUM(x,1))", g), @value.Value::Num(6.0))
  assert_eq(lambda_ev("=LET(x,A1,y,x*2,x+y)", g), @value.Value::Num(12.0))
  let layout = @engine.new_array_layout()
  layout.set_dynamic("F1", "=LET(v,{1,2;3,4},v*2)")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.ranges["F1"], (2, 2))
  assert_eq(out.values["F1"], @value.Value::Num(2.0))
  assert_eq(out.values["G2"], @value.Value::Num(8.0))
}

///|
test "map reduce and scan callbacks" {
  let g = @engine.new_grid()
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=MAP({1,2,3},LAMBDA(x,x^2))")
  layout.set_dynamic("H4", "=SCAN(0,{1,2,3},LAMBDA(a,x,a+x))")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["D4"], @value.Value::Num(1.0))
  assert_eq(out.values["F4"], @value.Value::Num(9.0))
  assert_eq(out.values["H4"], @value.Value::Num(1.0))
  assert_eq(out.values["J4"], @value.Value::Num(6.0))
  assert_eq(
    lambda_ev("=REDUCE(0,{1,2,3},LAMBDA(a,x,a+x))", g),
    @value.Value::Num(6.0),
  )
}

///|
test "lambda review edge cases" {
  let g = @engine.new_grid()
  assert_eq(
    lambda_ev("=LET(f,LAMBDA(n,IF(n<=1,1,n*f(n-1))),f(5))", g),
    @value.Value::Err(@value.XlError::Name),
  )
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=MAP({1,2},{10,20,30},LAMBDA(a,b,a+b))")
  layout.set_dynamic("H4", "=BYROW({1,2},LAMBDA(r,{9,9}))")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["D4"], @value.Value::Num(11.0))
  assert_eq(out.values["F4"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.values["H4"], @value.Value::Err(@value.XlError::Calc))
  assert_eq(
    lambda_ev("=MAP({1,2},LAMBDA(a,b,a+b))", g),
    @value.Value::Err(@value.XlError::NA),
  )
  assert_eq(
    lambda_ev("=LAMBDA(x,x)", g),
    @value.Value::Err(@value.XlError::Calc),
  )
}

///|
test "makearray byrow and bycol callbacks" {
  let g = @engine.new_grid()
  for (key, value) in [("A1", 1.0), ("B1", 2.0), ("A2", 3.0), ("B2", 4.0)] {
    g.cells[key] = @engine.Cell::Literal(@value.Value::Num(value))
  }
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=MAKEARRAY(2,2,LAMBDA(r,c,r*c))")
  layout.set_dynamic("H4", "=BYROW(A1:B2,LAMBDA(r,SUM(r)))")
  layout.set_dynamic("K4", "=BYCOL(A1:B2,LAMBDA(c,SUM(c)))")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["D4"], @value.Value::Num(1.0))
  assert_eq(out.values["E5"], @value.Value::Num(4.0))
  assert_eq(out.values["H4"], @value.Value::Num(3.0))
  assert_eq(out.values["H5"], @value.Value::Num(7.0))
  assert_eq(out.values["K4"], @value.Value::Num(4.0))
  assert_eq(out.values["L4"], @value.Value::Num(6.0))
}

///|
test "lambda identifiers arity and LET omissions follow Excel review" {
  let g = @engine.new_grid()
  g.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(7.0))
  assert_eq(lambda_ev("=LAMBDA(参数,参数+1)(4)", g), @value.Value::Num(5.0))
  assert_eq(
    lambda_ev("=LAMBDA(x,x+1)(1,2)", g),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(lambda_ev("=LAMBDA(A1,A1)(7)", g), @value.Value::Num(7.0))
  assert_eq(
    lambda_ev("=LAMBDA(A1,A1)(A1)", g),
    @value.Value::Err(@value.XlError::Name),
  )
  assert_eq(lambda_ev("=LET(A1,2,A1+1)", g), @value.Value::Num(3.0))
  assert_eq(
    lambda_ev("=LET(A1,2,SUM(A1,A1:A2))", g),
    @value.Value::Err(@value.XlError::Name),
  )
  assert_eq(lambda_ev("=LET(x,,ISOMITTED(x))", g), @value.Value::Bool(true))
  assert_eq(lambda_ev("=LET(x,,ISBLANK(x))", g), @value.Value::Bool(true))
}

///|
test "named lambdas use workbook scope rather than caller LET scope" {
  let g = @engine.new_grid()
  g.names["X"] = "=5"
  g.names["F"] = "=LAMBDA(y,X+y)"
  g.names["G"] = "=X"
  assert_eq(lambda_ev("=LET(X,10,F(3))", g), @value.Value::Num(8.0))
  assert_eq(lambda_ev("=LET(X,10,G)", g), @value.Value::Num(5.0))
}

///|
test "MAP does not broadcast singleton arrays and callbacks return scalars" {
  let g = @engine.new_grid()
  g.cells["A1"] = @engine.Cell::Literal(@value.Value::Blank)
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=MAP({1,2},{2},LAMBDA(a,b,a+b))")
  layout.set_dynamic("H4", "=MAP({1,2},2,LAMBDA(a,b,a+b))")
  layout.set_dynamic("L4", "=SCAN(A1,{1,2},LAMBDA(a,x,a+x))")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.values["D4"], @value.Value::Num(3.0))
  assert_eq(out.values["E4"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.cells["H4"].value, @value.Value::Err(@value.XlError::Value))
  assert_eq(out.values["L4"], @value.Value::Num(1.0))
  assert_eq(out.values["M4"], @value.Value::Num(3.0))
  assert_eq(
    lambda_ev("=REDUCE(,{7},1)", g),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    lambda_ev("=MAKEARRAY(2.5,2,LAMBDA(r,c,r+c))", g),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "MAP mixed shapes use shared bounds and flattened result indices" {
  let g = @engine.new_grid()
  let layout = @engine.new_array_layout()
  layout.set_dynamic("D4", "=MAP({1,2;3,4},{10;20;30},LAMBDA(x,y,y))")
  layout.set_dynamic("H4", "=MAP({1,2;3,4},{11,12,13;14,15,16},LAMBDA(x,y,x))")
  layout.set_dynamic("M4", "=MAP(7,{10;20;30},LAMBDA(x,y,x+y))")
  layout.set_dynamic("Q4", "=MAP({1,#N/A;3,4},{10;20;30},LAMBDA(x,y,IF(ISNUMBER(x),x+y,999)))")
  let out = @engine.recalc_arrays(g, layout, { now: None, })
  assert_eq(out.ranges["D4"], (3, 2))
  assert_eq(out.values["D4"], @value.Value::Num(10.0))
  assert_eq(out.values["E4"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.values["D5"], @value.Value::Num(30.0))
  assert_eq(out.values["D6"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.ranges["H4"], (2, 3))
  assert_eq(out.values["H4"], @value.Value::Num(1.0))
  assert_eq(out.values["I4"], @value.Value::Num(2.0))
  assert_eq(out.values["H5"], @value.Value::Num(4.0))
  assert_eq(out.values["I5"], @value.Value::Num(4.0))
  assert_eq(out.values["J4"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.values["M4"], @value.Value::Num(17.0))
  assert_eq(out.values["M5"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.values["Q4"], @value.Value::Num(11.0))
  assert_eq(out.values["R4"], @value.Value::Err(@value.XlError::NA))
  assert_eq(out.values["Q5"], @value.Value::Num(33.0))
  assert_eq(out.values["R5"], @value.Value::Err(@value.XlError::NA))
}

///|
test "lambda recursion uses an explicit stack at Excel boundaries" {
  let g = @engine.new_grid()
  g.names["COUNTX"] = "=LAMBDA(n,IF(n=0,0,COUNTX(n-1)+1))"
  g.names["ACCX"] = "=LAMBDA(n,acc,IF(n=0,acc,ACCX(n-1,acc+1)))"
  g.names["LOOP"] = "=LAMBDA(n,LOOP(n))"
  assert_eq(lambda_ev("=COUNTX(5000)", g), @value.Value::Num(5000.0))
  assert_eq(lambda_ev("=COUNTX(8190)", g), @value.Value::Num(8190.0))
  assert_eq(lambda_ev("=COUNTX(8191)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(lambda_ev("=ACCX(5459,0)", g), @value.Value::Num(5459.0))
  assert_eq(lambda_ev("=ACCX(5460,0)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(lambda_ev("=LOOP(1)", g), @value.Value::Err(@value.XlError::Num))
}
