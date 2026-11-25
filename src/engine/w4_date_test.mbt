///|
fn w4_date_eval(formula : String) -> @value.Value {
  match @engine.eval_formula(formula, @engine.new_grid(), { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
test "W4 date fixes preserve authoritative Excel keys" {
  assert_eq(
    w4_date_eval("=DATE(2012,1,1)"),
    @value.Value::Num(40909.0),
  )
  assert_eq(
    w4_date_eval("=DATE(2012,7,30)"),
    @value.Value::Num(41120.0),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(40909,41120)"),
    @value.Value::Num(0.5805555555555556),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(DATE(2012,1,1),DATE(2012,7,30))"),
    @value.Value::Num(0.5805555555555556),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(DATE(2012,1,1),DATE(2012,7,30),1)"),
    @value.Value::Num(0.5765027322404371),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(DATE(2024,3,1),DATE(2024,2,29),1)"),
    @value.Value::Num(0.00273224043715847),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(DATE(2020,1,1),DATE(2024,1,1),1)"),
    @value.Value::Num(3.9983579638752054),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(DATE(2009,12,15),DATE(2010,6,30),1)"),
    @value.Value::Num(0.5397260273972603),
  )
  assert_eq(
    w4_date_eval("=WEEKDAY(DATE(2024,1,7),2)"),
    @value.Value::Num(7.0),
  )
  assert_eq(
    w4_date_eval("=WEEKDAY(DATE(2024,1,7)+0.9,2.9)"),
    @value.Value::Num(7.0),
  )
  assert_eq(
    w4_date_eval("=WEEKDAY(DATE(1900,1,1),2)"),
    @value.Value::Num(7.0),
  )
  assert_eq(
    w4_date_eval("=YEARFRAC(DATE(2024,2,29),DATE(2024,3,31),4)"),
    @value.Value::Num(0.08611111111111111),
  )
  assert_eq(
    w4_date_eval("=DATEVALUE(\"February 29, 2024\")"),
    @value.Value::Num(45351.0),
  )
  assert_eq(
    w4_date_eval("=SECOND(DATE(2024,2,29)+TIME(23,59,59))"),
    @value.Value::Num(59.0),
  )
  assert_eq(
    w4_date_eval("=SECOND(TIME(13,45,59)+0.999/86400)"),
    @value.Value::Num(0.0),
  )
  assert_eq(
    w4_date_eval("=SECOND(TIME(13,45,59)+0.5/86400)"),
    @value.Value::Num(59.0),
  )
  assert_eq(
    w4_date_eval("=SECOND(DATE(2024,2,29)+0.99999)"),
    @value.Value::Num(59.0),
  )
  assert_eq(
    w4_date_eval("=DAYS360(DATE(2008,1,1),DATE(2008,2,29))"),
    @value.Value::Num(58.0),
  )
  assert_eq(
    w4_date_eval("=DAYS360(DATE(2008,2,29),DATE(2008,2,29))"),
    @value.Value::Num(-1.0),
  )
  assert_eq(
    w4_date_eval("=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,31))"),
    @value.Value::Num(23.0),
  )
  assert_eq(
    w4_date_eval("=NETWORKDAYS(DATE(2024,1,31),DATE(2024,1,1))"),
    @value.Value::Num(-23.0),
  )
  assert_eq(
    w4_date_eval("=NETWORKDAYS(DATE(1900,1,1),DATE(1900,1,10))"),
    @value.Value::Num(7.0),
  )
  assert_eq(
    w4_date_eval("=NETWORKDAYS.INTL(DATE(2024,1,1),DATE(2024,1,31),2)"),
    @value.Value::Num(22.0),
  )
  assert_eq(
    w4_date_eval("=DOLLARDE(1.02,2)"),
    @value.Value::Num(1.1),
  )
  assert_eq(
    w4_date_eval("=DOLLARDE(1000000.125,32)"),
    @value.Value::Num(1000000.390625),
  )
  assert_eq(
    w4_date_eval("=DOLLARFR(1.125,16)"),
    @value.Value::Num(1.02),
  )
  assert_eq(
    w4_date_eval("=ACCRINT(DATE(2011,4,15),DATE(2011,7,1),DATE(2011,4,15),0.1,1000,2,0)"),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w4_date_eval("=ACCRINT(DATE(2011,1,1),DATE(2011,7,1),DATE(2011,10,15),0.1,1000,2,1,FALSE)"),
    @value.Value::Num(79.2817679558011),
  )
}

///|
test "W4 schedule ranges reject logical rates and accept holidays" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(0.01))
  grid.cells["A2"] = @engine.Cell::Literal(@value.Value::Bool(true))
  grid.cells["A3"] = @engine.Cell::Literal(@value.Value::Num(0.03))
  grid.cells["B1"] = @engine.Cell::Literal(@value.Value::Num(45292.0))
  grid.cells["B2"] = @engine.Cell::Literal(@value.Value::Num(45293.0))
  match @engine.eval_formula("=FVSCHEDULE(1000,A1:A3)", grid, { now: None, }) {
    Ok(out) => assert_eq(out.value, @value.Value::Err(@value.XlError::Value))
    Err(_) => panic()
  }
  match @engine.eval_formula(
    "=NETWORKDAYS(DATE(2024,1,1),DATE(2024,1,10),B1:B2)",
    grid,
    { now: None, },
  ) {
    Ok(out) => assert_eq(out.value, @value.Value::Num(6.0))
    Err(_) => panic()
  }
}
