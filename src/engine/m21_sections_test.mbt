///|
test "TEXT empty sections conditional signs and fill edge cases" {
  assert_text(ev("=TEXT(0,\";;;\")"), "")
  assert_text(ev("=TEXT(1,\";;;\")"), "")
  assert_text(ev("=TEXT(-1,\";;;\")"), "")
  assert_text(ev("=TEXT(-1,\"[<=-1]-0\")"), "-1")
  assert_text(ev("=TEXT(-1,\"[>1]0;[<=-1]-0\")"), "-1")
  assert_err(ev("=TEXT(0.125,\"0%%\")"), @value.XlError::Value)
  assert_err(ev("=TEXT(0.125,\"0%%%\")"), @value.XlError::Value)
  assert_text(ev("=TEXT(1234.5,\"0.00** x\")"), "1234.50 x")
  assert_err(ev("=TEXT(5,\"0;0;0;0\")"), @value.XlError::Value)
}
