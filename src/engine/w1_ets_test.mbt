// Real-Excel 2611 regression cases for the FORECAST.ETS family. These exercise
// the public formula path, including range expansion and error propagation.

///|
fn ets_grid(ys : Array[Double], xs : Array[Double]) -> @engine.Grid {
  let grid = @engine.new_grid()
  for i in 0..<ys.length() {
    grid.cells["A\{(i + 1).to_string()}"] = @engine.Cell::Literal(
      @value.Value::Num(ys[i]),
    )
    grid.cells["B\{(i + 1).to_string()}"] = @engine.Cell::Literal(
      @value.Value::Num(xs[i]),
    )
  }
  grid
}

///|
fn ets_eval(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn ets_close(actual : @value.Value, expected : Double) -> Unit raise {
  match actual {
    @value.Value::Num(got) =>
      assert_true(
        (got - expected).abs() <= 0.000000000002 * expected.abs().max(1.0),
        msg="expected ~\{expected}, got \{got}",
      )
    _ => assert_true(false, msg="expected number, got \{actual}")
  }
}

///|
fn ets_error(actual : @value.Value, expected : @value.XlError) -> Unit raise {
  assert_eq(actual, @value.Value::Err(expected))
}

///|
test "W1 ETS STAT pinned corpus" {
  let ys = [10.0, 12.0, 11.0, 15.0, 14.0, 18.0, 17.0, 20.0]
  let xs = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
  let grid = ets_grid(ys, xs)
  let expected = [
    0.501, 0.001, 0.001, 0.21236477480288143, 0.03558625718072009, 0.4854051995494433,
    0.6279690805834783, 1.0,
  ]
  for i in 0..<expected.length() {
    ets_close(
      ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,\{i + 1})", grid),
      expected[i],
    )
  }
  ets_close(
    ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,\"4\")", grid),
    expected[3],
  )
  ets_close(
    ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,4,1,0,1)", grid),
    expected[3],
  )
  ets_error(
    ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,0)", grid),
    @value.XlError::Num,
  )
  ets_error(
    ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,9)", grid),
    @value.XlError::Num,
  )
  ets_error(
    ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,4,-1)", grid),
    @value.XlError::Num,
  )
  let unequal = grid
  unequal.cells["A9"] = @engine.Cell::Literal(@value.Value::Num(22.0))
  ets_error(
    ets_eval("=FORECAST.ETS.STAT(A1:A9,B1:B8,4)", unequal),
    @value.XlError::NA,
  )
  let duplicate = ets_grid(ys, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 7.0])
  ets_close(
    ets_eval("=FORECAST.ETS.STAT(A1:A8,B1:B8,4)", duplicate),
    0.3390187009918509,
  )
}

///|
test "W1 ETS SEASONALITY pinned corpus" {
  let ys = [10.0, 12.0, 11.0, 15.0, 14.0, 18.0, 17.0, 20.0]
  let xs = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
  let grid = ets_grid(ys, xs)
  ets_close(ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", grid), 2.0)
  ets_close(ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,0)", grid), 2.0)
  ets_close(ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,1,1)", grid), 2.0)
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,4)", grid),
    @value.XlError::Num,
  )
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,-1)", grid),
    @value.XlError::Num,
  )
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,1,0)", grid),
    @value.XlError::Num,
  )
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,\"4\")", grid),
    @value.XlError::Num,
  )
  let shuffled = ets_grid([12.0, 10.0, 15.0, 11.0, 18.0, 14.0, 20.0, 17.0], [
    2.0, 1.0, 4.0, 3.0, 6.0, 5.0, 8.0, 7.0,
  ])
  ets_close(ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", shuffled), 2.0)
  ets_close(
    ets_eval(
      "=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)",
      ets_grid(ys, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 7.0]),
    ),
    2.0,
  )
  ets_close(
    ets_eval(
      "=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)",
      ets_grid(ys, [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 10.0]),
    ),
    2.0,
  )
  ets_close(
    ets_eval(
      "=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)",
      ets_grid([5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0, 5.0], xs),
    ),
    0.0,
  )
  let unequal = grid
  unequal.cells["A9"] = @engine.Cell::Literal(@value.Value::Num(22.0))
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A9,B1:B8)", unequal),
    @value.XlError::NA,
  )
  let bad_values = grid
  bad_values.cells["A4"] = @engine.Cell::Literal(
    @value.Value::Err(@value.XlError::NA),
  )
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", bad_values),
    @value.XlError::NA,
  )
  let bad_timeline = grid
  bad_timeline.cells["B4"] = @engine.Cell::Literal(
    @value.Value::Err(@value.XlError::NA),
  )
  ets_error(
    ets_eval("=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8)", bad_timeline),
    @value.XlError::NA,
  )
  ets_error(
    ets_eval(
      "=FORECAST.ETS.SEASONALITY(A1:A8,B1:B8,1,0)",
      ets_grid([1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0], xs),
    ),
    @value.XlError::Num,
  )
}

///|
test "W1 ETS SEASONALITY long-stage periods" {
  for period in [7, 12] {
    let ys : Array[Double] = []
    let xs : Array[Double] = []
    for i in 0..<(period * 10) {
      let seasonal = if i % period < period / 2 { 6.0 } else { 0.0 }
      ys.push(20.0 + 0.1 * i.to_double() + seasonal)
      xs.push((i + 1).to_double())
    }
    let n = ys.length()
    ets_close(
      ets_eval("=FORECAST.ETS.SEASONALITY(A1:A\{n},B1:B\{n})", ets_grid(ys, xs)),
      period.to_double(),
    )
  }
}

///|
test "W1 ETS preserves unavailable forecast surface" {
  let grid = ets_grid([10.0, 12.0, 11.0, 15.0, 14.0, 18.0, 17.0, 20.0], [
    1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0,
  ])
  ets_error(ets_eval("=FORECAST.ETS(A1:A8,B1:B8,9)", grid), @value.XlError::NA)
  ets_error(
    ets_eval("=FORECAST.ETS.CONFINT(A1:A8,B1:B8,9,0.95)", grid),
    @value.XlError::NA,
  )
}
