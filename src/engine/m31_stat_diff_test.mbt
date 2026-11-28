///|
test "KURT TREND scalar X and BINOM.INV follow Excel" {
  let g = grid([
    ("A1", lit(1.0)),
    ("A2", lit(2.0)),
    ("A3", lit(2.0)),
    ("A4", lit(3.0)),
    ("A5", lit(4.0)),
    ("B1", lit(2.0)),
    ("B2", lit(4.0)),
    ("B3", lit(6.0)),
    ("B4", lit(8.0)),
    ("B5", lit(10.0)),
  ])
  assert_num(evg("=KURT(A1:A5)", g), -0.17751479289941052)
  match evg("=TREND(B1:B5,A1:A5,6)", g) {
    Num(v) => assert_true((v - 15.69230769230769).abs() < 1.0e-14)
    _ => panic()
  }
  assert_num(ev("=BINOM.INV(10,0.5,0.5)"), 5.0)
  assert_num(ev("=BINOM.INV(10,0.5,0)"), 0.0)
  assert_err(ev("=BINOM.INV(10,0,0.5)"), @value.XlError::Num)
  assert_err(ev("=BINOM.INV(10,1,0.5)"), @value.XlError::Num)
}
