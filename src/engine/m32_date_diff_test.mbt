fn assert_close(v : @value.Value, expected : Double) -> Unit raise {
  match v {
    Num(d) => assert_true((d - expected).abs() < 1.0e-14)
    _ => panic()
  }
}

///|
test "TIME limits TIMEVALUE overflow and clock second rounding follow Excel" {
  assert_num(ev("=TIME(0,0,32767)"), 32767.0 / 86400.0)
  assert_err(ev("=TIME(0,0,32768)"), @value.XlError::Num)
  assert_err(ev("=TIME(0,0,86400)"), @value.XlError::Num)
  assert_close(ev("=TIMEVALUE(\"25:00:00\")"), 1.0 / 24.0)
  assert_close(ev("=TIMEVALUE(\"12:60:00\")"), 13.0 / 24.0)
  assert_close(ev("=TIMEVALUE(\"12:00:60\")"), (12.0 * 3600.0 + 60.0) / 86400.0)
  assert_num(ev("=HOUR(1.999999)"), 0.0)
  assert_num(ev("=MINUTE(1.999999)"), 0.0)
  assert_num(ev("=SECOND(1.999999)"), 0.0)
  assert_num(ev("=HOUR(1.99999)"), 23.0)
  assert_num(ev("=MINUTE(1.99999)"), 59.0)
  assert_num(ev("=SECOND(1.9999)"), 51.0)
}
