///|
fn r26_eval(formula : String) -> @value.Value {
  match @engine.eval_formula(formula, @engine.new_grid(), { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn r26_close(value : @value.Value, expected : Double) -> Unit raise {
  match value {
    @value.Value::Num(actual) =>
      assert_true(((actual - expected).abs() / expected.abs()) < 1.0E-12)
    _ => assert_true(false)
  }
}

///|
test "R26 F right-tail inverse resolves probabilities below one minus alpha" {
  r26_close(r26_eval("=F.INV.RT(1E-20,1,1)"), 4.052847345693527E39)
  r26_close(r26_eval("=F.INV.RT(1E-20,2,1)"), 5.0000000000000074E39)
  r26_close(r26_eval("=F.INV.RT(1E-16,1,2)"), 10000000000000012.0)
}

///|
test "R26 COMBINA validates integer boundaries before shortcuts" {
  assert_eq(r26_eval("=COMBINA(1,2147483647)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(r26_eval("=COMBINA(2,2147483646)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(r26_eval("=COMBINA(1,1E20)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(r26_eval("=COMBINA(2,1E20)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(r26_eval("=COMBINA(1,-0.5)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(r26_eval("=COMBINA(2,-0.5)"), @value.Value::Err(@value.XlError::Num))
  r26_close(r26_eval("=COMBINA(0,-0.5)"), 1.0)
  r26_close(r26_eval("=COMBINA(0.5,-0.5)"), 1.0)
  r26_close(r26_eval("=COMBINA(100001,1)"), 100001.0)
  r26_close(r26_eval("=COMBINA(1000000,1)"), 1000000.0)
  r26_close(r26_eval("=COMBINA(2147483646,1)"), 2147483646.0)
  r26_close(r26_eval("=COMBINA(2147483647,0)"), 1.0)
  r26_close(r26_eval("=COMBINA(1,2147483646)"), 1.0)
  r26_close(r26_eval("=COMBINA(2,2147483645)"), 2147483646.0)
}

///|
test "R26 OR and AND propagate errors even after decisive booleans" {
  assert_eq(r26_eval("=OR(TRUE,1/0)"), @value.Value::Err(@value.XlError::Div0))
  assert_eq(r26_eval("=OR(FALSE,1/0)"), @value.Value::Err(@value.XlError::Div0))
  assert_eq(r26_eval("=AND(FALSE,1/0)"), @value.Value::Err(@value.XlError::Div0))
  assert_eq(r26_eval("=AND(TRUE,1/0)"), @value.Value::Err(@value.XlError::Div0))
  assert_eq(r26_eval("=OR(TRUE,NA())"), @value.Value::Err(@value.XlError::NA))
  assert_eq(r26_eval("=AND(FALSE,NA())"), @value.Value::Err(@value.XlError::NA))
}
