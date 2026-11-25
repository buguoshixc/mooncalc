///|
fn nonbmp_eval(formula : String) -> @value.Value {
  match @engine.eval_formula(formula, @engine.new_grid(), { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
test "Excel casefold leaves non-BMP and Kelvin sign unchanged" {
  assert_eq(nonbmp_eval("=UPPER(\"𐐨\")"), @value.Value::Text("𐐨"))
  assert_eq(nonbmp_eval("=LOWER(\"𐐀\")"), @value.Value::Text("𐐀"))
  assert_eq(nonbmp_eval("=LOWER(\"İ\")"), @value.Value::Text("i"))
  assert_eq(nonbmp_eval("=LOWER(\"K\")"), @value.Value::Text("K"))
  assert_eq(
    nonbmp_eval("=LOWER(\"𐐀😀𐐨\")"),
    @value.Value::Text("𐐀😀𐐨"),
  )
  assert_eq(
    nonbmp_eval("=EXACT(LOWER(\"𐐀\"),\"𐐨\")"),
    @value.Value::Bool(false),
  )
}
