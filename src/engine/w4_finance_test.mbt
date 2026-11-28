// Focused financial regressions for the Appendix C R2 W4 corpus.

///|
fn w4_finance_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn w4_finance_close(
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
test "W4 coupon count excludes the previous coupon" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=COUPNUM(DATE(2011,1,25),DATE(2011,11,15),2,1)", grid),
    @value.Value::Num(2.0),
  )
  assert_eq(
    w4_finance_eval("=COUPNUM(DATE(2024,2,29),DATE(2024,7,31),4,1)", grid),
    @value.Value::Num(2.0),
  )
}

///|
test "W4 duration uses frequency and basis positions without redemption" {
  let grid = @engine.new_grid()
  w4_finance_close(
    w4_finance_eval(
      "=DURATION(DATE(2018,7,1),DATE(2048,1,1),0.05,0.06,2,1)", grid,
    ),
    14.683559822609539,
    1.0e-12,
  )
  w4_finance_close(
    w4_finance_eval(
      "=MDURATION(DATE(2018,7,1),DATE(2048,1,1),0.05,0.06,2,1)", grid,
    ),
    14.255883322921882,
    1.0e-12,
  )
  assert_eq(
    w4_finance_eval(
      "=DURATION(DATE(2018,7,1),DATE(2048,1,1),0.05,0.06,3,1)", grid,
    ),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W4 amortization remains finite for very long periods" {
  let grid = @engine.new_grid()
  w4_finance_close(
    w4_finance_eval("=IPMT(0.05/12,360,200000,1)", grid),
    -0.004166666666666667,
    1.0e-18,
  )
  w4_finance_close(
    w4_finance_eval("=IPMT(0.05/12,360,200000,1,0,1)", grid),
    -0.004149377593360996,
    1.0e-18,
  )
  assert_eq(
    w4_finance_eval("=IPMT(0.05/12,360,TRUE,1)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  w4_finance_close(
    w4_finance_eval("=CUMIPMT(0.05/12,360,200000,1,12,1)", grid),
    -9061.897023558216,
    1.0e-9,
  )
  w4_finance_close(
    w4_finance_eval("=CUMPRINC(0.05/12,360,200000,1,12,1)", grid),
    -3768.3625139933215,
    1.0e-9,
  )
}

///|
test "W4 odd coupon pricing includes every coupon cash flow" {
  let grid = @engine.new_grid()
  w4_finance_close(
    w4_finance_eval(
      "=ODDFPRICE(DATE(2020,3,15),DATE(2023,10,15),DATE(2020,1,15),DATE(2020,10,15),0.05,0.06,100,2,1)",
      grid,
    ),
    96.78220643737333,
    1.0e-12,
  )
  w4_finance_close(
    w4_finance_eval(
      "=ODDLPRICE(DATE(2008,2,7),DATE(2008,6,15),DATE(2007,10,15),0.0375,0.0405,100,2,1)",
      grid,
    ),
    99.87916768152911,
    1.0e-12,
  )
}

///|
test "W4 DB truncates period and month independently" {
  let grid = @engine.new_grid()
  w4_finance_close(
    w4_finance_eval("=DB(24000,3000,10.9,5.9,12.9)", grid),
    1943.930255774976,
    1.0e-12,
  )
}

///|
test "W4 TIME rejects negative components and truncates fractional seconds" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=TIME(-1,0,0)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=TIME(0,-1,0)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=TIME(0,0,-1)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=TIME(12,30,30.9)", grid),
    @value.Value::Num(0.5211805555555555),
  )
  assert_eq(
    w4_finance_eval("=TIME(23,59,59.999999)", grid),
    @value.Value::Num(0.999988425925926),
  )
  assert_eq(
    w4_finance_eval("=TIME(1.9,2.9,3.9)", grid),
    @value.Value::Num(0.043090277777777776),
  )
  assert_eq(
    w4_finance_eval("=TIME(100000000,0,0)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W4 amortization validates periods and annuity-due timing" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=IPMT(0.05/12,0,360,200000)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=IPMT(-0.05/12,1,360,200000)", grid),
    @value.Value::Num(833.3333333333334),
  )
  assert_eq(
    w4_finance_eval("=IPMT(0.05/12,1,360,200000,0,1)", grid),
    @value.Value::Num(0.0),
  )
  w4_finance_close(
    w4_finance_eval("=IPMT(0.05/12,2,360,200000,0,1)", grid),
    -828.8783821050171,
    1.0e-9,
  )
  w4_finance_close(
    w4_finance_eval("=CUMIPMT(0.05/12,360,200000,1.9,12.9,0)", grid),
    -9099.654927823045,
    1.0e-8,
  )
}

///|
test "W4 coupon bases use actual days and COUPDAYS uses the maturity-day schedule" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=COUPDAYSNC(DATE(2020,3,15),DATE(2023,10,15),2,2)", grid),
    @value.Value::Num(31.0),
  )
  assert_eq(
    w4_finance_eval("=COUPDAYSNC(DATE(2020,3,15),DATE(2023,10,15),2,3)", grid),
    @value.Value::Num(31.0),
  )
  assert_eq(
    w4_finance_eval("=COUPDAYSNC(DATE(2020,3,15),DATE(2023,10,15),2,0)", grid),
    @value.Value::Num(30.0),
  )
  assert_eq(
    w4_finance_eval("=COUPDAYS(DATE(2024,2,29),DATE(2029,2,28),4,1)", grid),
    @value.Value::Num(90.0),
  )
  assert_eq(
    w4_finance_eval("=COUPDAYS(DATE(2024,2,29),DATE(2029,2,28),4,2)", grid),
    @value.Value::Num(90.0),
  )
  assert_eq(
    w4_finance_eval("=COUPNCD(DATE(2024,2,29),DATE(2029,2,28),4,1)", grid),
    w4_finance_eval("=DATE(2024,5,31)", grid),
  )
}

///|
test "W4 RATE default guess preserves the Excel near-zero residue" {
  w4_finance_close(
    w4_finance_eval("=RATE(10,-100,1000)", @engine.new_grid()),
    -1.963351707292562e-10,
    1.0e-8,
  )
}

///|
test "W4 RATE matches Excel convergence and singular-root residuals" {
  let grid = @engine.new_grid()
  w4_finance_close(
    w4_finance_eval("=RATE(2,-1,2,0,0,0.1)", grid),
    -3.0620897159571124e-08,
    1.0e-8,
  )
  assert_eq(
    w4_finance_eval("=RATE(10,-100,1000,0,0,0.05)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=RATE(10,-100,1000,0,0,0.2)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=RATE(10,-100,1000,0,0,0)", grid),
    @value.Value::Num(0.0),
  )
  w4_finance_close(
    w4_finance_eval("=RATE(360,-200000,2000000,0,0,0.1)", grid),
    0.09999999999999988,
    1.0e-12,
  )
}

///|
test "W4 RATE invalid and non-finite inputs return errors without panicking" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=RATE()", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    w4_finance_eval("=RATE(10,-100,1000,0,0,1/0)", grid),
    @value.Value::Err(@value.XlError::Div0),
  )
  assert_eq(
    w4_finance_eval("=RATE(1E308,-1,2)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=RATE(10,-100,1E308)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W4 solver rejects invalid guesses and boolean present values" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=RATE(10,-100,TRUE)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=RATE(10,-100,1000,0,0,-0.5)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=RATE(360,-200000,2000000,0,1,0.1)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_finance_eval("=XIRR({-100,50,60},{43831,44197,44562},-0.5)", grid),
    @value.Value::Err(@value.XlError::Num),
  )
  w4_finance_close(
    w4_finance_eval("=XIRR({-100,50,60},{0,44197,44562})", grid),
    0.0007838934659957887,
    1.0e-8,
  )
}

///|
test "W4 long odd first coupon uses actual coupon schedule" {
  let grid = @engine.new_grid()
  w4_finance_close(
    w4_finance_eval(
      "=ODDFPRICE(DATE(2020,3,15),DATE(2024,1,15),DATE(2020,1,15),DATE(2021,1,15),0.05,0.06,100,4,1)",
      grid,
    ),
    96.48654201125667,
    1.0e-10,
  )
  w4_finance_close(
    w4_finance_eval(
      "=DURATION(DATE(2024,2,29),DATE(2029,2,28),0.04,0.05,4,1)", grid,
    ),
    4.543789013753539,
    1.0e-10,
  )
}

///|
test "VDB large periods terminate and preserve Excel zero" {
  let grid = @engine.new_grid()
  assert_eq(
    w4_finance_eval("=VDB(1,0,1E20,1E20,1E20)", grid),
    @value.Value::Num(0.0),
  )
  assert_eq(
    w4_finance_eval("=VDB(1000,100,10,0,10)", grid),
    @value.Value::Num(900.0),
  )
  match w4_finance_eval("=VDB(1000,0,1E20,0,1E20,2,TRUE)", grid) {
    @value.Value::Num(value) => assert_true(value > 0.0 && value < 1000.0)
    _ => panic()
  }
}
