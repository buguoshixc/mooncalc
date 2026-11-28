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
test "S2 recursion guard uses parameter and structural LET units" {
  let g = @engine.new_grid()
  g.names["SELF3"] = "=LAMBDA(a,b,c,IF(a=0,b+c,SELF3(a-1,b+1,c+1)))"
  g.names["SELF4"] = "=LAMBDA(a,b,c,d,IF(a=0,b+c+d,SELF4(a-1,b+1,c+1,d+1)))"
  g.names["SELFL"] = "=LAMBDA(n,LET(k,n,IF(k=0,0,SELFL(k-1)+1)))"
  g.names["SELFH"] = "=LAMBDA(n,IF(n=0,0,SELFH(n-1)+LEN(\"abcd\")+SQRT(4)))"
  g.names["SELF5"] = "=LAMBDA(a,b,c,d,e,IF(a=0,b+c+d+e,SELF5(a-1,b+1,c+1,d+1,e+1)))"
  g.names["SELF6"] = "=LAMBDA(a,b,c,d,e,f,IF(a=0,b+c+d+e+f,SELF6(a-1,b+1,c+1,d+1,e+1,f+1)))"
  assert_eq(recursion_eval("=SELF3(4094,0,0)", g), @value.Value::Num(8188.0))
  assert_eq(recursion_eval("=SELF3(4095,0,0)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=SELF4(3275,0,0,0)", g), @value.Value::Num(9825.0))
  assert_eq(recursion_eval("=SELF4(3276,0,0,0)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=SELFL(5459)", g), @value.Value::Num(5459.0))
  assert_eq(recursion_eval("=SELFL(5460)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=SELFH(8190)", g), @value.Value::Num(49140.0))
  assert_eq(recursion_eval("=SELFH(8191)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=SELF5(2728,0,0,0,0)", g), @value.Value::Num(10912.0))
  assert_eq(recursion_eval("=SELF5(2729,0,0,0,0)", g), @value.Value::Err(@value.XlError::Num))
  assert_eq(recursion_eval("=SELF6(2338,0,0,0,0,0)", g), @value.Value::Num(11690.0))
  assert_eq(recursion_eval("=SELF6(2339,0,0,0,0,0)", g), @value.Value::Err(@value.XlError::Num))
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
