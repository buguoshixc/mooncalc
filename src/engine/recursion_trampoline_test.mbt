// Real-Excel Q2 recursion boundaries and explicit-stack regressions.

///|
fn recursion_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
test "Q2 recursion boundaries are stable on both backends" {
  let g = @engine.new_grid()
  g.names["COUNTX"] = "=LAMBDA(n,IF(n=0,0,COUNTX(n-1)+1))"
  g.names["ACCX"] = "=LAMBDA(n,acc,IF(n=0,acc,ACCX(n-1,acc+1)))"
  g.names["EVENX"] = "=LAMBDA(n,IF(n=0,1,ODDX(n-1)))"
  g.names["ODDX"] = "=LAMBDA(n,IF(n=0,0,EVENX(n-1)))"
  g.names["LOOP"] = "=LAMBDA(n,LOOP(n))"
  assert_eq(recursion_eval("=COUNTX(8190)", g), @value.Value::Num(8190.0))
  assert_eq(recursion_eval("=COUNTX(8191)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=ACCX(5459,0)", g), @value.Value::Num(5459.0))
  assert_eq(recursion_eval("=ACCX(5460,0)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=EVENX(8190)", g), @value.Value::Num(1.0))
  assert_eq(recursion_eval("=EVENX(8191)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=LOOP(1)", g), @value.Value::Err(@value.XlError::Num))
}

///|
test "Q2 LET wrapper and self reference follow Excel" {
  let g = @engine.new_grid()
  g.names["COUNTX"] = "=LAMBDA(n,IF(n=0,0,COUNTX(n-1)+1))"
  assert_eq(recursion_eval("=LET(x,8189,COUNTX(x))", g), @value.Value::Num(8189.0))
  assert_eq(recursion_eval("=LET(x,8190,COUNTX(x))", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(
    recursion_eval("=LET(f,LAMBDA(n,IF(n=0,0,f(n-1)+1)),f(5))", g),
    @value.Value::Err(@value.XlError::Name),
  )
}
