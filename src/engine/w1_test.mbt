///|
// Direct callback tests for M10 W1. Numeric expectations are real-Excel 2611
// values from corpus/cases/w1.json, independent of registry integration.

///|
type Value = @value.Value

///|
type RangeValue = @value.RangeValue

///|
type XlError = @value.XlError

///|
type Cell = @engine.Cell

///|
type Grid = @engine.Grid

///|
fn w1_test_call(name : String, vals : Array[Value]) -> Value {
  @engine.w1_test_call(name, vals, @engine.new_grid())
}

///|
fn w1_test_grid_call(name : String, grid : Grid, vals : Array[Value]) -> Value {
  @engine.w1_test_call(name, vals, grid)
}

///|
fn w1_test_n(d : Double) -> Value {
  Value::Num(d)
}

///|
fn w1_test_range(xs : Array[Double]) -> Value {
  Value::Range(RangeValue::array(xs.length(), 1, xs.map(v => w1_test_n(v))))
}

///|
fn w1_test_close(actual : Value, expected : Double) -> Unit raise {
  match actual {
    Value::Num(d) => {
      let tolerance = if expected.abs() > 1.0 {
        2.0e-12 * expected.abs()
      } else {
        2.0e-12
      }
      let close = (d - expected).abs() <= tolerance
      assert_true(close, msg="expected ~\{expected}, got \{d}")
    }
    _ => assert_true(false, msg="expected number, got \{actual}")
  }
}

///|
test "W1 distribution densities and cumulative probabilities" {
  w1_test_close(
    w1_test_call("fn_beta_dist", [
      w1_test_n(0.5),
      w1_test_n(2),
      w1_test_n(3),
      Value::Bool(true),
    ]),
    0.6875,
  )
  w1_test_close(
    w1_test_call("fn_beta_dist", [
      w1_test_n(0.8),
      w1_test_n(4),
      w1_test_n(2),
      Value::Bool(false),
    ]),
    2.0479999999999996,
  )
  w1_test_close(
    w1_test_call("fn_beta_inv", [w1_test_n(0.5), w1_test_n(2), w1_test_n(3)]),
    0.3857275681323895,
  )
  w1_test_close(
    w1_test_call("fn_binom_dist", [
      w1_test_n(2),
      w1_test_n(10),
      w1_test_n(0.3),
      Value::Bool(true),
    ]),
    0.3827827863999998,
  )
  w1_test_close(
    w1_test_call("fn_binom_dist", [
      w1_test_n(5),
      w1_test_n(20),
      w1_test_n(0.6),
      Value::Bool(false),
    ]),
    0.0012944935222876587,
  )
  w1_test_close(
    w1_test_call("fn_binom_dist_range", [
      w1_test_n(10),
      w1_test_n(0.3),
      w1_test_n(2),
      w1_test_n(5),
    ]),
    0.8033426667000001,
  )
  w1_test_close(
    w1_test_call("fn_binom_dist_range", [
      w1_test_n(10),
      w1_test_n(0.3),
      w1_test_n(2),
    ]),
    0.23347444050000005,
  )
  w1_test_close(
    w1_test_call("fn_chisq_dist", [
      w1_test_n(2),
      w1_test_n(3),
      Value::Bool(true),
    ]),
    0.4275932955291202,
  )
  w1_test_close(
    w1_test_call("fn_chisq_dist_rt", [w1_test_n(2), w1_test_n(3)]),
    0.5724067044708798,
  )
  w1_test_close(
    w1_test_call("fn_chisq_inv", [w1_test_n(0.5), w1_test_n(3)]),
    2.3659738843753377,
  )
  w1_test_close(
    w1_test_call("fn_expon_dist", [
      w1_test_n(2),
      w1_test_n(0.5),
      Value::Bool(true),
    ]),
    0.6321205588285577,
  )
  w1_test_close(
    w1_test_call("fn_f_dist", [
      w1_test_n(2),
      w1_test_n(3),
      w1_test_n(5),
      Value::Bool(true),
    ]),
    0.7673760819999216,
  )
  w1_test_close(
    w1_test_call("fn_f_dist_rt", [w1_test_n(2), w1_test_n(3), w1_test_n(5)]),
    0.23262391800007848,
  )
}

///|
test "W1 distribution inverse and tail kernels" {
  w1_test_close(
    w1_test_call("fn_f_inv", [w1_test_n(0.5), w1_test_n(3), w1_test_n(5)]),
    0.9071462198190187,
  )
  w1_test_close(
    w1_test_call("fn_f_inv_rt", [w1_test_n(0.5), w1_test_n(3), w1_test_n(5)]),
    0.907146219819019,
  )
  w1_test_close(w1_test_call("fn_gamma", [w1_test_n(5)]), 24.0)
  w1_test_close(w1_test_call("fn_gamma", [w1_test_n(0.5)]), 1.772453850905516)
  w1_test_close(w1_test_call("fn_gammaln", [w1_test_n(5)]), 3.1780538303479458)
  w1_test_close(
    w1_test_call("fn_gamma_dist", [
      w1_test_n(2),
      w1_test_n(3),
      w1_test_n(2),
      Value::Bool(true),
    ]),
    0.08030139707139419,
  )
  w1_test_close(
    w1_test_call("fn_gamma_inv", [w1_test_n(0.5), w1_test_n(3), w1_test_n(2)]),
    5.348120627447122,
  )
  w1_test_close(
    w1_test_call("fn_hypgeom_dist", [
      w1_test_n(2),
      w1_test_n(5),
      w1_test_n(10),
      w1_test_n(20),
      Value::Bool(true),
    ]),
    0.5000000000000003,
  )
  w1_test_close(
    w1_test_call("fn_negbinom_dist", [
      w1_test_n(2),
      w1_test_n(5),
      w1_test_n(0.3),
      Value::Bool(true),
    ]),
    0.0287955,
  )
  w1_test_close(
    w1_test_call("fn_poisson_dist", [
      w1_test_n(2),
      w1_test_n(3),
      Value::Bool(true),
    ]),
    0.4231900811268434,
  )
  w1_test_close(
    w1_test_call("fn_weibull_dist", [
      w1_test_n(2),
      w1_test_n(3),
      w1_test_n(2),
      Value::Bool(true),
    ]),
    0.6321205588285577,
  )
}

///|
test "W1 gamma inverse mid-shape kernel keeps 20142 precision" {
  // Real Excel 2611 Build 20625 16.0.20625.20142; see corpus/cases/s5_gamma_midshape.json.
  let cases : Array[(Double, Double, Double)] = [
    (0.5, 10000.0, 9999.666668642047),
    (0.5, 100000.0, 99999.6666668642),
    (0.5, 1000000.0, 999999.6666666864),
    (0.001, 10000000.0, 9990230.677189464),
  ]
  for entry in cases {
    let (p, shape, expected) = entry
    match w1_test_call("fn_gamma_inv", [w1_test_n(p), w1_test_n(shape), w1_test_n(1)]) {
      Value::Num(actual) =>
        assert_true(
          (actual - expected).abs() <= 1.0e-14 * expected,
          msg="GAMMA.INV(\{p},\{shape},1) drifted: \{actual}",
        )
      _ => assert_true(false, msg="expected number for GAMMA.INV")
    }
  }
}

///|
test "W1 normal and Student distributions" {
  w1_test_close(
    w1_test_call("fn_norm_dist", [
      w1_test_n(2),
      w1_test_n(0),
      w1_test_n(1),
      Value::Bool(true),
    ]),
    0.9772498680518208,
  )
  w1_test_close(
    w1_test_call("fn_norm_s_dist", [w1_test_n(-2), Value::Bool(false)]),
    0.05399096651318806,
  )
  w1_test_close(
    w1_test_call("fn_norm_s_inv", [w1_test_n(0.9)]),
    1.2815515655446006,
  )
  w1_test_close(
    w1_test_call("fn_norminv", [w1_test_n(0.9), w1_test_n(5), w1_test_n(2)]),
    7.563103131089202,
  )
  w1_test_close(w1_test_call("fn_gauss", [w1_test_n(1)]), 0.34134474606854304)
  w1_test_close(w1_test_call("fn_phi", [w1_test_n(1)]), 0.24197072451914337)
  w1_test_close(
    w1_test_call("fn_t_dist", [w1_test_n(1), w1_test_n(5), Value::Bool(true)]),
    0.8183912661754387,
  )
  w1_test_close(
    w1_test_call("fn_t_dist_rt", [w1_test_n(1), w1_test_n(5)]),
    0.18160873382456139,
  )
  w1_test_close(
    w1_test_call("fn_t_inv_2t", [w1_test_n(0.05), w1_test_n(5)]),
    2.570581835636315,
  )
  w1_test_close(
    w1_test_call("fn_confidence_norm", [
      w1_test_n(0.05),
      w1_test_n(2),
      w1_test_n(30),
    ]),
    0.7156776574868626,
  )
  w1_test_close(
    w1_test_call("fn_confidence_t", [
      w1_test_n(0.05),
      w1_test_n(2),
      w1_test_n(30),
    ]),
    0.7468122735162004,
  )
}

///|
test "W1 descriptive statistics use Excel reference channels" {
  w1_test_close(
    w1_test_call("fn_avedev", [
      w1_test_n(1),
      w1_test_n(2),
      w1_test_n(3),
      w1_test_n(4),
      w1_test_n(5),
    ]),
    1.2,
  )
  w1_test_close(
    w1_test_call("fn_averagea", [w1_test_range([1, 2, 3, 4, 5])]),
    3.0,
  )
  w1_test_close(
    w1_test_call("fn_devsq", [w1_test_range([1, 2, 3, 4, 5])]),
    10.0,
  )
  w1_test_close(w1_test_call("fn_var_p", [w1_test_range([1, 2, 3, 4, 5])]), 2.0)
  w1_test_close(
    w1_test_call("fn_stdev_s", [w1_test_range([1, 2, 3, 4, 5])]),
    1.5811388300841898,
  )
  w1_test_close(
    w1_test_call("fn_skew", [w1_test_range([-5, -1, 0, 2, 8])]),
    0.6684970752345489,
  )
  w1_test_close(w1_test_call("fn_kurt", [w1_test_range([0, 0, 0, 4])]), 4.0)
  w1_test_close(
    w1_test_call("fn_geomean", [w1_test_range([1, 2, 3, 4, 5])]),
    2.605171084697352,
  )
  w1_test_close(
    w1_test_call("fn_harmean", [w1_test_range([1, 2, 3, 4, 5])]),
    2.18978102189781,
  )
  w1_test_close(
    w1_test_call("fn_trimmean", [
      w1_test_range([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
      w1_test_n(0.2),
    ]),
    5.5,
  )
  let blanks = Value::Range(
    RangeValue::array(2, 3, [
      w1_test_n(1),
      Value::Blank,
      w1_test_n(3),
      Value::Blank,
      w1_test_n(5),
      Value::Text(""),
    ]),
  )
  assert_eq(w1_test_call("fn_countblank", [blanks]), Value::Num(3.0))
}

///|
test "W1 conditional aggregates and order statistics" {
  let vals = w1_test_range([10, 20, 30, 40, 50, 60])
  let cats = Value::Range(
    RangeValue::array(6, 1, [
      Value::Text("alpha"),
      Value::Text("beta"),
      Value::Text("alpha"),
      Value::Text("gamma"),
      Value::Text("alpha"),
      Value::Text("beta"),
    ]),
  )
  let thirds = Value::Range(
    RangeValue::array(6, 1, [
      Value::Text("x"),
      Value::Text("x"),
      Value::Text("y"),
      Value::Text("y"),
      Value::Text("x"),
      Value::Text("z"),
    ]),
  )
  w1_test_close(
    w1_test_call("fn_countifs", [
      cats,
      Value::Text("alpha"),
      vals,
      Value::Text(">=20"),
    ]),
    2.0,
  )
  w1_test_close(
    w1_test_call("fn_averageifs", [
      vals,
      cats,
      Value::Text("alpha"),
      thirds,
      Value::Text("x"),
    ]),
    30.0,
  )
  w1_test_close(
    w1_test_call("fn_maxifs", [
      vals,
      cats,
      Value::Text("alpha"),
      thirds,
      Value::Text("x"),
    ]),
    50.0,
  )
  w1_test_close(
    w1_test_call("fn_minifs", [vals, cats, Value::Text("beta")]),
    20.0,
  )
  w1_test_close(
    w1_test_call("fn_large", [w1_test_range([3, 1, 4, 1, 5]), w1_test_n(2)]),
    4.0,
  )
  w1_test_close(
    w1_test_call("fn_small", [w1_test_range([3, 1, 4, 1, 5]), w1_test_n(2)]),
    1.0,
  )
  w1_test_close(
    w1_test_call("fn_rank_eq", [w1_test_n(20), w1_test_range([10, 20, 20, 30])]),
    2.0,
  )
  w1_test_close(
    w1_test_call("fn_rank_avg", [w1_test_n(20), w1_test_range([10, 20, 20, 30])]),
    2.5,
  )
  w1_test_close(
    w1_test_call("fn_percentile_inc", [
      w1_test_range([1, 2, 3, 4, 5]),
      w1_test_n(0.25),
    ]),
    2.0,
  )
  w1_test_close(
    w1_test_call("fn_percentile_exc", [
      w1_test_range([1, 2, 3, 4, 5]),
      w1_test_n(0.25),
    ]),
    1.5,
  )
  w1_test_close(
    w1_test_call("fn_quartile_inc", [
      w1_test_range([1, 2, 3, 4, 5]),
      w1_test_n(1),
    ]),
    2.0,
  )
  w1_test_close(w1_test_call("fn_permut", [w1_test_n(5), w1_test_n(3)]), 60.0)
  w1_test_close(
    w1_test_call("fn_permutationa", [w1_test_n(5), w1_test_n(3)]),
    125.0,
  )
}

///|
test "W1 lookup modes and approximate lookup" {
  let values = w1_test_range([10, 20, 20, 30, 40])
  w1_test_close(
    w1_test_call("fn_xmatch", [w1_test_n(25), values, w1_test_n(1)]),
    4.0,
  )
  w1_test_close(
    w1_test_call("fn_xmatch", [w1_test_n(25), values, w1_test_n(-1)]),
    2.0,
  )
  w1_test_close(
    w1_test_call("fn_xmatch", [
      w1_test_n(35),
      values,
      w1_test_n(1),
      w1_test_n(2),
    ]),
    5.0,
  )
  assert_eq(
    w1_test_call("fn_xmatch", [Value::Text("20"), values]),
    Value::Err(XlError::NA),
  )
  let result = w1_test_range([10, 20, 30, 40])
  let output = Value::Range(
    RangeValue::array(4, 1, [
      Value::Text("ten"),
      Value::Text("twenty"),
      Value::Text("thirty"),
      Value::Text("forty"),
    ]),
  )
  assert_eq(
    w1_test_call("fn_lookup", [w1_test_n(25), result, output]),
    Value::Text("twenty"),
  )
}

///|
test "W1 address formula text and reference callbacks" {
  assert_eq(
    w1_test_call("fn_address", [w1_test_n(2), w1_test_n(3)]),
    Value::Text("$C$2"),
  )
  assert_eq(
    w1_test_call("fn_address", [
      w1_test_n(2),
      w1_test_n(3),
      w1_test_n(1),
      Value::Bool(false),
      Value::Text("Data"),
    ]),
    Value::Text("Data!R2C3"),
  )
  let union = Value::Range(
    RangeValue::union([
      { sheet: "", row: 1, col: 1, rows: 1, cols: 1, cells: [Value::Num(1)], },
      { sheet: "", row: 1, col: 2, rows: 1, cols: 1, cells: [Value::Num(2)], },
    ]),
  )
  assert_eq(w1_test_call("fn_areas", [union]), Value::Num(2.0))
  let grid = @engine.new_grid()
  grid.cells["A1"] = Cell::Formula("=SUM(B1:B2)")
  let ref = Value::Range(RangeValue::reference("", 1, 1, 1, 1, [Value::Num(0)]))
  assert_eq(
    w1_test_grid_call("fn_formulatext", grid, [ref]),
    Value::Text("=SUM(B1:B2)"),
  )
}

///|
test "W1 paired regression and forecasting" {
  let ys = w1_test_range([1, 2, 3, 4])
  let xs = w1_test_range([3, 5, 7, 9])
  w1_test_close(w1_test_call("fn_correl", [ys, xs]), 0.9999999999999998)
  w1_test_close(w1_test_call("fn_covariance_p", [ys, xs]), 2.5)
  w1_test_close(w1_test_call("fn_covariance_s", [ys, xs]), 3.3333333333333335)
  w1_test_close(w1_test_call("fn_slope", [ys, xs]), 0.5)
  w1_test_close(w1_test_call("fn_intercept", [ys, xs]), -0.5)
  w1_test_close(w1_test_call("fn_rsq", [ys, xs]), 1.0000000000000004)
  w1_test_close(w1_test_call("fn_steyx", [ys, xs]), 0.0)
  w1_test_close(w1_test_call("fn_forecast", [w1_test_n(6), ys, xs]), 2.5)
  let trend = w1_test_call("fn_trend", [xs, ys, w1_test_range([5, 6])])
  match trend {
    Value::Range(r) => {
      assert_eq(r.rows, 2)
      w1_test_close(r.cells[0], 11.0)
      w1_test_close(r.cells[1], 13.0)
    }
    _ => panic()
  }
  assert_eq(
    w1_test_call("fn_growth", [w1_test_range([1, 2]), w1_test_range([1, 2, 3])]),
    Value::Err(XlError::Ref),
  )
}

///|
test "W1 LINEST FREQUENCY and MODE.MULT array outputs" {
  let ys = w1_test_range([3, 5, 7, 9])
  let xs = w1_test_range([1, 2, 3, 4])
  match w1_test_call("fn_linest", [ys, xs]) {
    Value::Range(r) => {
      assert_eq(r.rows, 1)
      assert_eq(r.cols, 2)
      w1_test_close(r.cells[0], 2.0)
      w1_test_close(r.cells[1], 1.0)
    }
    _ => panic()
  }
  match
    w1_test_call("fn_frequency", [
      w1_test_range([1, 2, 2, 3, 4, 5]),
      w1_test_range([2, 4]),
    ]) {
    Value::Range(r) =>
      assert_eq(r.cells, [Value::Num(3), Value::Num(2), Value::Num(1)])
    _ => panic()
  }
  match w1_test_call("fn_mode_mult", [w1_test_range([2, 1, 2, 3, 1])]) {
    Value::Range(r) => assert_eq(r.cells, [Value::Num(2), Value::Num(1)])
    _ => panic()
  }
}

///|
test "W1 distribution arrays preserve shape and errors" {
  match
    w1_test_call("fn_beta_inv", [
      w1_test_range([0.1, 0.5, 0.9]),
      w1_test_n(2),
      w1_test_n(3),
    ]) {
    Value::Range(r) => {
      assert_eq(r.rows, 3)
      assert_eq(r.cols, 1)
      w1_test_close(r.cells[1], 0.3857275681323895)
    }
    _ => panic()
  }
  assert_eq(
    w1_test_call("fn_beta_dist", [
      w1_test_n(20),
      w1_test_n(2),
      w1_test_n(3),
      Value::Bool(true),
    ]),
    Value::Err(XlError::Num),
  )
  assert_eq(
    w1_test_call("fn_norm_s_inv", [w1_test_n(0)]),
    Value::Err(XlError::Num),
  )
  assert_eq(
    w1_test_call("fn_t_dist_2t", [w1_test_n(-1), w1_test_n(5)]),
    Value::Err(XlError::Num),
  )
  assert_eq(
    w1_test_call("fn_binom_inv", [w1_test_n(0.5), w1_test_n(10), w1_test_n(0.3)]),
    Value::Err(XlError::Num),
  )
}

///|
test "W1 probability test and standard error" {
  w1_test_close(
    w1_test_call("fn_prob", [
      w1_test_range([0, 1, 2, 3]),
      w1_test_range([0.1, 0.2, 0.3, 0.4]),
      w1_test_n(1),
      w1_test_n(2),
    ]),
    0.5,
  )
  w1_test_close(
    w1_test_call("fn_standardize", [w1_test_n(10), w1_test_n(5), w1_test_n(2)]),
    2.5,
  )
  w1_test_close(
    w1_test_call("fn_z_test", [w1_test_range([1, 2, 3, 4, 5]), w1_test_n(3)]),
    0.5,
  )
  let a = Value::Range(
    RangeValue::array(2, 2, [
      w1_test_n(10),
      w1_test_n(20),
      w1_test_n(20),
      w1_test_n(10),
    ]),
  )
  let b = Value::Range(
    RangeValue::array(2, 2, [
      w1_test_n(12),
      w1_test_n(18),
      w1_test_n(18),
      w1_test_n(12),
    ]),
  )
  w1_test_close(w1_test_call("fn_chisq_test", [a, b]), 0.29184054514378854)
}

///|
test "W1 R1 coercion and boundary regressions" {
  w1_test_close(w1_test_call("fn_vara", [w1_test_range([1, 2, 3, 4, 5])]), 2.5)
  w1_test_close(
    w1_test_call("fn_stdevpa", [w1_test_range([1, 2, 3, 4, 5])]),
    1.4142135623730951,
  )
  assert_eq(
    w1_test_call("fn_mina", [
      Value::Range(RangeValue::array(2, 1, [Value::Text(""), w1_test_n(3)])),
    ]),
    Value::Num(0.0),
  )
  assert_eq(
    w1_test_call("fn_address", [w1_test_n(2), w1_test_n(3), w1_test_n(2)]),
    Value::Text("C$2"),
  )
  assert_eq(
    w1_test_call("fn_address", [w1_test_n(2), w1_test_n(3), w1_test_n(3)]),
    Value::Text("$C2"),
  )
  assert_eq(
    w1_test_call("fn_binom_dist_range", [
      w1_test_n(0),
      w1_test_n(0.3),
      w1_test_n(2),
      w1_test_n(5),
    ]),
    Value::Err(XlError::Num),
  )
  w1_test_close(
    w1_test_call("fn_binom_dist_range", [
      w1_test_n(10),
      w1_test_n(0.3),
      w1_test_n(2),
    ]),
    0.23347444050000005,
  )
  assert_eq(
    w1_test_call("fn_t_inv_2t", [w1_test_n(0), w1_test_n(5)]),
    Value::Err(XlError::Num),
  )
  w1_test_close(w1_test_call("fn_t_inv_2t", [w1_test_n(1), w1_test_n(5)]), 0.0)
  w1_test_close(w1_test_call("fn_t_inv", [w1_test_n(0.5), w1_test_n(5)]), 0.0)
  w1_test_close(
    w1_test_call("fn_t_dist_rt", [w1_test_n(-1), w1_test_n(5)]),
    0.8183912661754387,
  )
  w1_test_close(
    w1_test_call("fn_gammaln", [w1_test_n(1.0E-100)]),
    230.25850929940458,
  )
  w1_test_close(w1_test_call("fn_gamma", [w1_test_n(1.0E-100)]), 1.0E100)
  w1_test_close(
    w1_test_call("fn_gauss", [w1_test_n(1.0E-100)]),
    3.9894228040143276E-101,
  )
  w1_test_close(w1_test_call("fn_fisherinv", [w1_test_n(1.0E100)]), 1.0)
  w1_test_close(
    w1_test_call("fn_chisq_dist", [
      w1_test_n(5),
      w1_test_n(8),
      Value::Bool(false),
    ]),
    0.10688150862486821,
  )
  w1_test_close(
    w1_test_call("fn_f_dist", [
      w1_test_n(1),
      w1_test_n(8),
      w1_test_n(10),
      Value::Bool(false),
    ]),
    0.5781831533437561,
  )
  w1_test_close(
    w1_test_call("fn_large", [w1_test_range([1, 2, 3, 4, 5]), w1_test_n(2.9)]),
    3.0,
  )
  assert_eq(
    w1_test_call("fn_mode_sngl", [
      Value::Range(
        RangeValue::array(1, 5, [
          w1_test_n(2),
          w1_test_n(1),
          w1_test_n(2),
          w1_test_n(3),
          w1_test_n(1),
        ]),
      ),
    ]),
    Value::Num(2.0),
  )
  assert_eq(
    w1_test_call("fn_z_test", [w1_test_range([1, 2, 3, 4, 5]), w1_test_n(3)]),
    Value::Num(0.5),
  )
}

///|
test "W1 R1 regression lookup and frequency regressions" {
  w1_test_close(
    w1_test_call("fn_linest", [
      w1_test_range([3, 5, 7, 9]),
      w1_test_range([1, 2, 3, 4]),
      w1_test_n(0),
      Value::Bool(false),
    ]),
    2.3333333333333335,
  )
  w1_test_close(
    w1_test_call("fn_slope", [
      w1_test_range([2, 2, 2, 2]),
      w1_test_range([3, 5, 7, 9]),
    ]),
    0.0,
  )
  w1_test_close(
    w1_test_call("fn_intercept", [
      w1_test_range([2, 2, 2, 2]),
      w1_test_range([3, 5, 7, 9]),
    ]),
    2.0,
  )
  w1_test_close(
    w1_test_call("fn_steyx", [
      w1_test_range([2, 2, 2, 2]),
      w1_test_range([3, 5, 7, 9]),
    ]),
    0.0,
  )
  assert_eq(
    w1_test_call("fn_lookup", [
      Value::Text("twenty"),
      w1_test_range([10, 20, 30, 40]),
      Value::Range(
        RangeValue::array(4, 1, [
          Value::Text("ten"),
          Value::Text("twenty"),
          Value::Text("thirty"),
          Value::Text("forty"),
        ]),
      ),
    ]),
    Value::Err(XlError::NA),
  )
  assert_eq(
    w1_test_call("fn_lookup", [
      w1_test_n(20),
      w1_test_range([10, 20, 15, 40]),
      Value::Range(
        RangeValue::array(4, 1, [
          Value::Text("ten"),
          Value::Text("twenty"),
          Value::Text("thirty"),
          Value::Text("forty"),
        ]),
      ),
    ]),
    Value::Text("twenty"),
  )
  w1_test_close(
    w1_test_call("fn_xmatch", [
      w1_test_n(20),
      w1_test_range([10, 20, 20, 30, 40]),
      w1_test_n(0),
      w1_test_n(-1),
    ]),
    3.0,
  )
  match
    w1_test_call("fn_frequency", [
      w1_test_range([1, 2, 3, 4]),
      w1_test_range([4, 2]),
    ]) {
    Value::Range(r) =>
      assert_eq(r.cells, [Value::Num(2), Value::Num(2), Value::Num(0)])
    _ => panic()
  }
  match
    w1_test_call("fn_growth", [
      w1_test_range([2, 4, 8, 16]),
      w1_test_range([1, 2, 3, 4]),
    ]) {
    Value::Range(r) => {
      w1_test_close(r.cells[0], 1.9999999999999996)
      w1_test_close(r.cells[3], 15.999999999999995)
    }
    _ => panic()
  }
  w1_test_close(
    w1_test_call("fn_hypgeom_dist", [
      w1_test_n(20),
      w1_test_n(5),
      w1_test_n(10),
      w1_test_n(20),
      Value::Bool(true),
    ]),
    1.0,
  )
}
