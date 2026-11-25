// Focused W4 regressions for the 1900 serial calendar and ISO-week boundaries.

///|
fn w4_test_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn w4_test_close(
  value : @value.Value,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  match value {
    @value.Value::Num(actual) =>
      assert_true((actual - expected).abs() <= tolerance)
    _ => assert_true(false)
  }
}

///|
test "W4 serial date conversion preserves Excel keys and guards bounds" {
  assert_eq(@engine.serial_to_ymd(0.0), Ok((1900, 1, 0)))
  assert_eq(@engine.serial_to_ymd(1.0), Ok((1900, 1, 1)))
  assert_eq(@engine.serial_to_ymd(59.0), Ok((1900, 2, 28)))
  assert_eq(@engine.serial_to_ymd(60.0), Ok((1900, 2, 29)))
  assert_eq(@engine.serial_to_ymd(61.0), Ok((1900, 3, 1)))
  assert_eq(@engine.serial_to_ymd(45292.0), Ok((2024, 1, 1)))
  assert_eq(@engine.serial_to_ymd(40909.0), Ok((2012, 1, 1)))
  assert_eq(@engine.serial_to_ymd(41120.0), Ok((2012, 7, 30)))
  assert_eq(@engine.serial_to_ymd(2958465.9), Ok((9999, 12, 31)))
  assert_eq(@engine.serial_to_ymd(-0.1), Err(@value.XlError::Num))
  assert_eq(@engine.serial_to_ymd(-1.0), Err(@value.XlError::Num))
  assert_eq(@engine.serial_to_ymd(2958466.0), Err(@value.XlError::Num))
  assert_eq(@engine.serial_to_ymd(1.0e308), Err(@value.XlError::Num))
  assert_eq(@engine.serial_to_ymd(-1.0e308), Err(@value.XlError::Num))
  assert_eq(@engine.serial_to_ymd(0.0 / 0.0), Err(@value.XlError::Num))

  assert_eq(@engine.date_serial(1900, 1, 0), Ok(0))
  assert_eq(@engine.date_serial(1900, 2, 29), Ok(60))
  assert_eq(@engine.date_serial(1900, 3, 1), Ok(61))
  assert_eq(@engine.date_serial(2024, 2, 29), Ok(45351))
  assert_eq(@engine.date_serial(9999, 12, 31), Ok(2958465))
  assert_eq(@engine.date_serial(1900, 1, -1), Err(@value.XlError::Num))
  assert_eq(@engine.date_serial(10000, 1, 1), Err(@value.XlError::Num))
}

///|
test "W4 1904 date system has no phantom day and uses its own epoch" {
  assert_eq(@engine.serial_to_ymd_system(0.0, true), Ok((1904, 1, 1)))
  assert_eq(@engine.serial_to_ymd_system(59.0, true), Ok((1904, 2, 29)))
  assert_eq(@engine.serial_to_ymd_system(60.0, true), Ok((1904, 3, 1)))
  assert_eq(@engine.date_serial_system(1904, 1, 1, true), Ok(0))
  assert_eq(@engine.date_serial_system(2024, 2, 29, true), Ok(43889))
  assert_eq(
    @engine.date_serial_system(1900, 2, 29, true),
    Err(@value.XlError::Num),
  )
  assert_eq(
    @engine.serial_to_ymd_system(2957004.0, true),
    Err(@value.XlError::Num),
  )
  let grid = @engine.new_grid()
  grid.date1904 = true
  assert_eq(w4_test_eval("=DATE(1904,1,1)", grid), @value.Value::Num(0.0))
  assert_eq(w4_test_eval("=YEAR(0)", grid), @value.Value::Num(1904.0))
  assert_eq(w4_test_eval("=TEXT(0,\"yyyy-mm-dd\")", grid), @value.Value::Text("1904-01-01"))
  assert_eq(
    w4_test_eval("=DATEVALUE(\"2024-02-29\")", grid),
    @value.Value::Num(43889.0),
  )
  assert_eq(w4_test_eval("=WORKDAY(DATE(1904,1,1),1)", grid), @value.Value::Num(3.0))
}

///|
test "W4 date basis and business-day regressions" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_test_eval("=WEEKDAY(DATE(2024,1,7),3)", grid),
    @value.Value::Num(6.0),
  )
  assert_eq(
    w4_test_eval("=WEEKDAY(DATE(2024,1,7),11)", grid),
    @value.Value::Num(7.0),
  )
  assert_eq(
    w4_test_eval("=YEARFRAC(DATE(2012,1,1),DATE(2012,7,30))", grid),
    @value.Value::Num(0.5805555555555556),
  )
  assert_eq(
    w4_test_eval("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,31))", grid),
    @value.Value::Num(23.0),
  )
  assert_eq(
    w4_test_eval("=WORKDAY(DATE(2024,1,6),1)", grid),
    @value.Value::Num(45299.0),
  )
}

///|
test "W4 finance and depreciation regressions" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_test_eval(
      "=ACCRINT(DATE(2011,1,1),DATE(2012,1,1),DATE(2011,6,15),0.08,2500,1,0)", grid,
    ),
    @value.Value::Num(91.11111111111111),
  )
  w4_test_close(
    w4_test_eval("=DISC(DATE(2011,1,25),DATE(2011,11,15),97.5,100,1)", grid),
    0.031037414965986422,
    1.0e-14,
  )
  assert_eq(w4_test_eval("=DOLLARDE(1.02,16)", grid), @value.Value::Num(1.125))
  assert_eq(w4_test_eval("=DOLLARFR(1.125,16)", grid), @value.Value::Num(1.02))
  w4_test_close(
    w4_test_eval("=DDB(24000,3000,10,10)", grid),
    221.2254720000028,
    1.0e-11,
  )
  w4_test_close(
    w4_test_eval("=DB(24000,3000,10,10,12)", grid),
    692.4259796758412,
    1.0e-12,
  )
  assert_eq(
    w4_test_eval("=VDB(24000,3000,10,1,5,0)", grid),
    @value.Value::Num(8400.0),
  )
}

///|
test "W4 ISOWEEKNUM handles blank zero and date boundaries without panic" {
  let grid = @engine.new_grid()
  assert_eq(w4_test_eval("=ISOWEEKNUM(A1)", grid), @value.Value::Num(52.0))
  assert_eq(w4_test_eval("=ISOWEEKNUM(0)", grid), @value.Value::Num(52.0))
  assert_eq(w4_test_eval("=ISOWEEKNUM(0.9)", grid), @value.Value::Num(52.0))
  assert_eq(w4_test_eval("=ISOWEEKNUM(59)", grid), @value.Value::Num(9.0))
  assert_eq(w4_test_eval("=ISOWEEKNUM(60)", grid), @value.Value::Num(9.0))
  assert_eq(w4_test_eval("=ISOWEEKNUM(61)", grid), @value.Value::Num(9.0))
  assert_eq(w4_test_eval("=ISOWEEKNUM(45292)", grid), @value.Value::Num(1.0))
  assert_eq(
    w4_test_eval("=ISOWEEKNUM(DATE(2021,1,1))", grid),
    @value.Value::Num(53.0),
  )
  assert_eq(
    w4_test_eval("=ISOWEEKNUM(DATE(9999,12,31))", grid),
    @value.Value::Num(52.0),
  )
  assert_eq(w4_test_eval("=WEEKNUM(0,21)", grid), @value.Value::Num(52.0))
  assert_eq(
    w4_test_eval("=ISOWEEKNUM(-1)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_test_eval("=ISOWEEKNUM(2958466)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_test_eval("=ISOWEEKNUM(1E308)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
}
