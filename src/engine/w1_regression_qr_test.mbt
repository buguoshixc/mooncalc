///|
// Bit-exact LINEST/LOGEST Householder-QR cases from real Excel 2611 probes.
// See corpus/cases/w1.json: linest-008/009 and logest-006/007/009.

///|
type W1QrValue = @value.Value

///|
type W1QrRangeValue = @value.RangeValue

///|
type W1QrError = @value.XlError

///|
fn w1_qr_test_call(name : String, vals : Array[W1QrValue]) -> W1QrValue {
  @engine.w1_test_call(name, vals, @engine.new_grid())
}

///|
fn w1_qr_test_range(
  rows : Int32,
  cols : Int32,
  xs : Array[Double],
) -> W1QrValue {
  W1QrValue::Range(
    W1QrRangeValue::array(rows, cols, xs.map(v => W1QrValue::Num(v))),
  )
}

///|
fn w1_qr_test_stats(
  name : String,
  ys : Array[Double],
  xs : Array[Double],
  rows : Int32,
  cols : Int32,
  const_term : Bool,
  expected : Array[W1QrValue],
) -> Unit raise {
  let actual = w1_qr_test_call(name, [
    w1_qr_test_range(4, 1, ys),
    w1_qr_test_range(rows, cols, xs),
    W1QrValue::Bool(const_term),
    W1QrValue::Bool(true),
  ])
  match actual {
    W1QrValue::Range(r) => {
      assert_eq(r.rows, 5)
      assert_eq(r.cols, 2)
      assert_eq(r.cells, expected)
    }
    _ => panic()
  }
}

///|
test "W1 LINEST QR reproduces Excel ill-conditioned coefficients and statistics" {
  let ys = [3.0, 5.0, 7.0, 9.0]
  let xs = [1.0, 2.0, 2.0, 1.0, 3.0, 4.0, 4.0, 3.0]
  match
    w1_qr_test_call("fn_linest", [
      w1_qr_test_range(4, 1, ys),
      w1_qr_test_range(4, 2, xs),
    ]) {
    W1QrValue::Range(r) => {
      assert_eq(r.rows, 1)
      assert_eq(r.cols, 3)
      assert_eq(r.cells, [
        W1QrValue::Num(3.9720546451956367e-16),
        W1QrValue::Num(1.9999999999999993),
        W1QrValue::Num(1.0000000000000009),
      ])
    }
    _ => panic()
  }
  w1_qr_test_stats("fn_linest", ys, xs, 4, 2, true, [
    W1QrValue::Num(3.9720546451956367e-16),
    W1QrValue::Num(1.9999999999999993),
    W1QrValue::Num(2.482534153247273e-16),
    W1QrValue::Num(2.482534153247273e-16),
    W1QrValue::Num(1.0),
    W1QrValue::Num(4.440892098500626e-16),
    W1QrValue::Num(5.070602400912918e31),
    W1QrValue::Num(1.0),
    W1QrValue::Num(20.0),
    W1QrValue::Num(1.9721522630525295e-31),
  ])
}

///|
test "W1 LOGEST QR keeps statistics on the log scale" {
  let ys = [2.0, 4.0, 8.0, 16.0]
  let xs = [1.0, 2.0, 3.0, 4.0]
  w1_qr_test_stats("fn_logest", ys, xs, 4, 1, true, [
    W1QrValue::Num(2.0),
    W1QrValue::Num(0.9999999999999998),
    W1QrValue::Num(3.510833468576701e-17),
    W1QrValue::Num(9.614813431917819e-17),
    W1QrValue::Num(1.0),
    W1QrValue::Num(7.850462293418876e-17),
    W1QrValue::Num(3.8978979294391665e32),
    W1QrValue::Num(2.0),
    W1QrValue::Num(2.4022650695910066),
    W1QrValue::Num(1.232595164407831e-32),
  ])
  let multi_xs = [1.0, 2.0, 2.0, 1.0, 3.0, 4.0, 4.0, 3.0]
  w1_qr_test_stats("fn_logest", ys, multi_xs, 4, 2, true, [
    W1QrValue::Num(1.0),
    W1QrValue::Num(1.9999999999999998),
    W1QrValue::Num(1.2412670766236366e-16),
    W1QrValue::Num(1.2412670766236366e-16),
    W1QrValue::Num(1.0),
    W1QrValue::Num(2.220446049250313e-16),
    W1QrValue::Num(2.436186205899479e31),
    W1QrValue::Num(1.0),
    W1QrValue::Num(2.4022650695910066),
    W1QrValue::Num(4.930380657631324e-32),
  ])
}

///|
test "W1 LOGEST QR pads a missing constant and rejects zero-residual F" {
  let actual = w1_qr_test_call("fn_logest", [
    w1_qr_test_range(4, 1, [2.0, 4.0, 8.0, 16.0]),
    w1_qr_test_range(4, 1, [1.0, 2.0, 3.0, 4.0]),
    W1QrValue::Bool(false),
    W1QrValue::Bool(true),
  ])
  match actual {
    W1QrValue::Range(r) => {
      assert_eq(r.rows, 5)
      assert_eq(r.cols, 2)
      assert_eq(r.cells, [
        W1QrValue::Num(2.0),
        W1QrValue::Num(1.0),
        W1QrValue::Num(0.0),
        W1QrValue::Err(XlError::NA),
        W1QrValue::Num(1.0),
        W1QrValue::Num(0.0),
        W1QrValue::Err(XlError::Num),
        W1QrValue::Num(3.0),
        W1QrValue::Num(14.413590417546041),
        W1QrValue::Num(0.0),
      ])
    }
    _ => panic()
  }
}
