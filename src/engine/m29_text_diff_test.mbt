///|
test "LENB width and NUMBERVALUE percent separator follow Excel" {
  assert_num(ev("=LENB(\"ßeta\")"), 4.0)
  assert_num(ev("=LENB(\"é\")"), 2.0)
  assert_num(ev("=LENB(\"€\")"), 1.0)
  assert_num(ev("=LENB(\"😀\")"), 2.0)
  assert_num(ev("=NUMBERVALUE(\"12%\",\"%\")"), 12.0)
  assert_num(ev("=NUMBERVALUE(\"12%3\",\"%\")"), 12.3)
  assert_num(ev("=NUMBERVALUE(\"3.5%\",\".\",\",\")"), 0.035)
  assert_err(ev("=NUMBERVALUE(\"12%%\",\"%\")"), @value.XlError::Value)
}
