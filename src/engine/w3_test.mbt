// Focused W3 regressions through the public formula evaluator.  This keeps the
// tests independent of package-private callback and context types.

///|
fn w3_test_ev(formula : String) -> @value.Value {
  match @engine.eval_formula(formula, @engine.new_grid(), { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn w3_test_grid_ev(formula : String, grid : @engine.Grid) -> @value.Value {
  match @engine.eval_formula(formula, grid, { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn w3_test_close(
  actual : @value.Value,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  match actual {
    @value.Value::Num(d) =>
      assert_true(
        (d - expected).abs() <= tolerance,
        msg="expected ~\{expected}, got \{d}",
      )
    _ => panic()
  }
}

///|
test "W3 trig and inverse trig honor Excel domains" {
  w3_test_close(w3_test_ev("=SIN(PI()/2)"), 1.0, 1.0e-15)
  w3_test_close(w3_test_ev("=COS(PI()/2)"), 6.1257422745431e-17, 1.0e-30)
  w3_test_close(w3_test_ev("=TAN(PI()/2)"), 16324552277619072.0, 1.0)
  assert_eq(w3_test_ev("=COT(0)"), @value.Value::Err(@value.XlError::Div0))
  assert_eq(w3_test_ev("=ASIN(1.1)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(w3_test_ev("=ACOSH(0.5)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(w3_test_ev("=ATANH(1)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(w3_test_ev("=SIN(1E10)"), @value.Value::Err(@value.XlError::Num))
  w3_test_close(w3_test_ev("=ACOTH(2)"), 0.5493061443340549, 1.0e-14)
}

///|
test "W3 legacy numerical kernels and scalarization regressions" {
  w3_test_close(w3_test_ev("=ATAN(0.5)"), 0.4636476090008061, 1.0e-15)
  w3_test_close(w3_test_ev("=ACOT(-2)"), 2.677945044588987, 1.0e-15)
  w3_test_close(w3_test_ev("=ATAN2(1,-1)"), -0.7853981633974483, 1.0e-15)
  w3_test_close(w3_test_ev("=ATANH(0.0001)"), 0.00010000000033333334, 1.0e-20)
  w3_test_close(w3_test_ev("=COTH(0.0001)"), 10000.000033333334, 1.0e-11)
  w3_test_close(w3_test_ev("=SINH(0.0001)"), 0.00010000000016666667, 1.0e-20)
  w3_test_close(w3_test_ev("=TANH(0.0001)"), 9.999999966666667e-5, 1.0e-15)
  assert_eq(w3_test_ev("=ODD(1.1)"), @value.Value::Num(3.0))
  assert_eq(w3_test_ev("=EVEN(1.1)"), @value.Value::Num(2.0))
  assert_eq(w3_test_ev("=MROUND(6.05,0.1)"), @value.Value::Num(6.0))
  assert_eq(w3_test_ev("=MROUND(6.15,0.1)"), @value.Value::Num(6.2))
  assert_eq(
    w3_test_ev("=MROUND(TRUE,1)"),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(w3_test_ev("=CEILING.MATH(-4.3,2)"), @value.Value::Num(-4.0))
  assert_eq(w3_test_ev("=FLOOR.MATH(-4.3,2)"), @value.Value::Num(-6.0))
  assert_eq(w3_test_ev("=DEC2BIN(512)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(
    w3_test_ev("=BIN2OCT(1111111111)"),
    @value.Value::Text("7777777777"),
  )
  assert_eq(w3_test_ev("=HEX2OCT(\"FF\")"), @value.Value::Text("377"))
  assert_eq(
    w3_test_ev("=HEX2OCT(\"FFFFFFFF00\")"),
    @value.Value::Text("7777777400"),
  )
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["A2"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  grid.cells["B1"] = @engine.Cell::Literal(@value.Value::Num(3.0))
  grid.cells["B2"] = @engine.Cell::Literal(@value.Value::Num(4.0))
  assert_eq(
    w3_test_grid_ev("=SERIESSUM(A1:B2,1,0,1)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    w3_test_grid_ev("=SQRTPI(A1:B2)", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    w3_test_ev("=IMSUB(\"3-4i\",\"1-2j\")"),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w3_test_ev("=IMSUM(\"3-4i\",\"1-2j\")"),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    w3_test_ev("=IMPRODUCT(\"3-4i\",\"1-2j\")"),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "W3 complex text follows Excel binary64 evaluation order" {
  assert_eq(
    w3_test_ev("=IMCOSH(\"3+4i\")"),
    @value.Value::Text("-6.58066304055116-7.58155274274654i"),
  )
  assert_eq(
    w3_test_ev("=IMLOG10(\"1.5+2.75i\")"),
    @value.Value::Text("0.495889834876655+0.465324651138761i"),
  )
  assert_eq(
    w3_test_ev("=IMPOWER(\"2+3i\",3)"),
    @value.Value::Text("-46+9.00000000000001i"),
  )
  assert_eq(
    w3_test_ev("=IMSEC(\"1.5+2.75i\")"),
    @value.Value::Text("0.00915504481274994+0.128048229051024i"),
  )
  assert_eq(
    w3_test_ev("=IMSECH(\"1\")"),
    @value.Value::Text("0.648054273663885"),
  )
  assert_eq(
    w3_test_ev("=IMSQRT(\"-3-4j\")"),
    @value.Value::Text("1-2j"),
  )
  assert_eq(
    w3_test_ev("=ERFC(10)"),
    @value.Value::Num(2.0884875837625446e-45),
  )
}

///|
test "W3 Bessel regressions use Excel legacy approximations" {
  w3_test_close(w3_test_ev("=BESSELI(1,0)"), 1.2660658480342601, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELI(1.9,2)"), 0.6032724354874498, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELJ(1,0)"), 0.7651976837548592, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELJ(2.5,1.9)"), 0.4970941025044218, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELK(0.5,0)"), 0.9244190350213235, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELY(0.5,0)"), -0.44451873376270784, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELK(100,0)"), 4.656628697971076e-45, 1.0e-58)
  w3_test_close(w3_test_ev("=BESSELY(100,0)"), -0.0772443133567247, 1.0e-14)
  w3_test_close(w3_test_ev("=BESSELI(-2.5,3)"), -0.4743704128646217, 1.0e-14)
  assert_eq(
    w3_test_ev("=BESSELY(-1,2)"),
    @value.Value::Err(@value.XlError::Num),
  )
  w3_test_close(w3_test_ev("=ERF(1)"), 0.8427007929497149, 1.0e-15)
  w3_test_close(w3_test_ev("=ERFC(5)"), 1.5374597944280351e-12, 1.0e-26)
  assert_eq(
    w3_test_ev("=ERF.PRECISE(1,2)"),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "W3 aggregate mapping strict sums and radix regressions" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["A2"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  grid.cells["A3"] = @engine.Cell::Literal(@value.Value::Num(3.0))
  grid.cells["A4"] = @engine.Cell::Literal(@value.Value::Num(4.0))
  grid.cells["A5"] = @engine.Cell::Literal(@value.Value::Num(5.0))
  grid.cells["B1"] = @engine.Cell::Literal(
    @value.Value::Err(@value.XlError::Div0),
  )
  assert_eq(
    w3_test_grid_ev("=AGGREGATE(9,4,A1:B1)", grid),
    @value.Value::Err(@value.XlError::Div0),
  )
  assert_eq(
    w3_test_grid_ev("=AGGREGATE(9,6,{1,2,3})", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  w3_test_close(
    w3_test_grid_ev("=AGGREGATE(14,6,(A1:A5)/(A1:A5>2),1)", grid),
    5.0,
    1.0e-15,
  )
  assert_eq(
    w3_test_grid_ev("=AGGREGATE(16,6,A1:A5,0.5)", grid),
    @value.Value::Num(3.0),
  )
  grid.cells["B2"] = @engine.Cell::Literal(@value.Value::Text("2"))
  grid.cells["B3"] = @engine.Cell::Literal(@value.Value::Text("3"))
  assert_eq(
    w3_test_grid_ev("=SUMIFS(A1:A3,B2:B3,\">1\")", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  grid.cells["C1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["C2"] = @engine.Cell::Literal(@value.Value::Text("2"))
  grid.cells["C3"] = @engine.Cell::Literal(@value.Value::Bool(true))
  grid.cells["D1"] = @engine.Cell::Literal(@value.Value::Num(4.0))
  grid.cells["D2"] = @engine.Cell::Literal(@value.Value::Num(5.0))
  grid.cells["D3"] = @engine.Cell::Literal(@value.Value::Num(6.0))
  assert_eq(
    w3_test_grid_ev("=SUMX2MY2(C1:C3,D1:D3)", grid),
    @value.Value::Num(-15.0),
  )
}

///|
test "W3 log exponential and angle conversions" {
  let pi = 3.141592653589793
  w3_test_close(w3_test_ev("=LN(2)"), 0.6931471805599453, 2.0e-15)
  w3_test_close(w3_test_ev("=LOG(81,3)"), 4.0, 1.0e-14)
  w3_test_close(w3_test_ev("=EXP(1)"), 2.718281828459045, 2.0e-15)
  assert_eq(w3_test_ev("=LN(0)"), @value.Value::Err(@value.XlError::Num))
  assert_eq(w3_test_ev("=LOG(10,1)"), @value.Value::Err(@value.XlError::Div0))
  w3_test_close(w3_test_ev("=DEGREES(PI())"), 180.0, 1.0e-13)
  w3_test_close(w3_test_ev("=RADIANS(180)"), pi, 1.0e-15)
}

///|
test "W3 rounding families preserve sign and mode semantics" {
  assert_eq(w3_test_ev("=CEILING.MATH(-4.3)"), @value.Value::Num(-4.0))
  assert_eq(w3_test_ev("=CEILING.MATH(-4.3,1,1)"), @value.Value::Num(-5.0))
  assert_eq(w3_test_ev("=FLOOR.MATH(-4.3)"), @value.Value::Num(-5.0))
  assert_eq(w3_test_ev("=FLOOR.PRECISE(-4.3,0.5)"), @value.Value::Num(-4.5))
  assert_eq(w3_test_ev("=ISO.CEILING(-4.3)"), @value.Value::Num(-4.0))
  assert_eq(w3_test_ev("=TRUNC(-123.456,-1)"), @value.Value::Num(-120.0))
  assert_eq(w3_test_ev("=QUOTIENT(-5,2)"), @value.Value::Num(-2.0))
  assert_eq(w3_test_ev("=MROUND(-1,1)"), @value.Value::Err(@value.XlError::Num))
}

///|
test "W3 combinatorics and integer helpers" {
  assert_eq(w3_test_ev("=COMBIN(10,3)"), @value.Value::Num(120.0))
  assert_eq(w3_test_ev("=COMBINA(5,2)"), @value.Value::Num(15.0))
  assert_eq(w3_test_ev("=FACT(7)"), @value.Value::Num(5040.0))
  assert_eq(w3_test_ev("=FACTDOUBLE(9)"), @value.Value::Num(945.0))
  assert_eq(w3_test_ev("=GCD(12,18)"), @value.Value::Num(6.0))
  assert_eq(w3_test_ev("=LCM(12,18)"), @value.Value::Num(36.0))
  assert_eq(w3_test_ev("=EVEN(-3.1)"), @value.Value::Num(-4.0))
  assert_eq(w3_test_ev("=ODD(-3.1)"), @value.Value::Num(-5.0))
  w3_test_close(w3_test_ev("=MULTINOMIAL(2,3)"), 10.0, 1.0e-12)
}

///|
test "W3 base conversion uses signed widths and padding" {
  assert_eq(w3_test_ev("=BIN2DEC(1111111111)"), @value.Value::Num(-1.0))
  assert_eq(
    w3_test_ev("=BIN2HEX(1111111111)"),
    @value.Value::Text("FFFFFFFFFF"),
  )
  assert_eq(w3_test_ev("=DEC2BIN(-100)"), @value.Value::Text("1110011100"))
  assert_eq(w3_test_ev("=DEC2HEX(-54)"), @value.Value::Text("FFFFFFFFCA"))
  assert_eq(w3_test_ev("=HEX2DEC(\"FFFFFFFF5B\")"), @value.Value::Num(-165.0))
  assert_eq(w3_test_ev("=HEX2BIN(\"F\",8)"), @value.Value::Text("00001111"))
  assert_eq(w3_test_ev("=HEX2BIN(\"FF\")"), @value.Value::Text("11111111"))
  assert_eq(w3_test_ev("=BASE(255,16,4)"), @value.Value::Text("00FF"))
  assert_eq(w3_test_ev("=DECIMAL(\"1E2\",16)"), @value.Value::Num(482.0))
}

///|
test "W3 bitwise operations validate 48-bit integers" {
  assert_eq(w3_test_ev("=BITAND(13,25)"), @value.Value::Num(9.0))
  assert_eq(w3_test_ev("=BITOR(13,25)"), @value.Value::Num(29.0))
  assert_eq(w3_test_ev("=BITXOR(13,25)"), @value.Value::Num(20.0))
  assert_eq(w3_test_ev("=BITLSHIFT(5,-2)"), @value.Value::Num(1.0))
  assert_eq(
    w3_test_ev("=BITRSHIFT(281474976710655,-1)"),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w3_test_ev("=BITAND(5.5,3)"),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W3 complex text parsing arithmetic and formatting" {
  assert_eq(w3_test_ev("=IMABS(\"3+4i\")"), @value.Value::Num(5.0))
  assert_eq(w3_test_ev("=IMREAL(\"1-2j\")"), @value.Value::Num(1.0))
  assert_eq(w3_test_ev("=IMAGINARY(\"1-2j\")"), @value.Value::Num(-2.0))
  assert_eq(
    w3_test_ev("=IMDIV(\"3+4i\",\"1+2i\")"),
    @value.Value::Text("2.2-0.4i"),
  )
  assert_eq(w3_test_ev("=IMSUB(\"3+4i\",\"1+2i\")"), @value.Value::Text("2+2i"))
  assert_eq(
    w3_test_ev("=IMSUM(\"1+2i\",\"3+4j\")"),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(w3_test_ev("=IMSQRT(\"3+4i\")"), @value.Value::Text("2+i"))
  assert_eq(
    w3_test_ev("=IMSQRT(\"-1\")"),
    @value.Value::Text("6.1257422745431E-17+i"),
  )
  assert_eq(
    w3_test_ev("=IMARGUMENT(\"0\")"),
    @value.Value::Err(@value.XlError::Div0),
  )
  assert_eq(
    w3_test_ev("=IMABS(TRUE)"),
    @value.Value::Err(@value.XlError::Value),
  )
}

///|
test "W3 ERF and Bessel numerical families" {
  w3_test_close(w3_test_ev("=ERF(1)"), 0.8427007929497149, 2.0e-15)
  w3_test_close(w3_test_ev("=ERF(0.5,1.5)"), 0.44560526866226424, 2.0e-15)
  w3_test_close(w3_test_ev("=ERFC(-5)"), 1.9999999999984626, 2.0e-14)
  w3_test_close(w3_test_ev("=BESSELI(1.5,2)"), 0.33783462087443816, 2.0e-13)
  w3_test_close(w3_test_ev("=BESSELJ(1.5,2)"), 0.23208767901744795, 1.0e-8)
  w3_test_close(w3_test_ev("=BESSELK(1.5,2)"), 0.5836559741666656, 2.0e-12)
  w3_test_close(w3_test_ev("=BESSELY(1.5,2)"), -0.9321937606262339, 2.0e-12)
  assert_eq(w3_test_ev("=BESSELK(0,1)"), @value.Value::Err(@value.XlError::Num))
}

///|
test "W3 matrices preserve shape and reject singular inputs" {
  assert_eq(w3_test_ev("=MDETERM({1,2;3,4})"), @value.Value::Num(-2.0))
  assert_eq(
    w3_test_ev("=MINVERSE({1,2;2,4})"),
    @value.Value::Err(@value.XlError::Num),
  )

  let layout = @engine.new_array_layout()
  layout.set_cse("A1", "=MINVERSE({1,2;3,4})", 2, 2)
  layout.set_cse("D1", "=MMULT({1,2;3,4},{5,6;7,8})", 2, 2)
  let out = @engine.recalc_arrays(@engine.new_grid(), layout, { now: None, })
  assert_eq(out.ranges["A1"], (2, 2))
  w3_test_close(out.values["A1"], -2.0, 1.0e-14)
  w3_test_close(out.values["B2"], -0.5, 1.0e-14)
  assert_eq(out.ranges["D1"], (2, 2))
  w3_test_close(out.values["D1"], 19.0, 1.0e-14)
  w3_test_close(out.values["E2"], 50.0, 1.0e-14)
}

///|
test "W3 aggregate and subtotal handle errors and nested totals" {
  let aggregate_grid = @engine.new_grid()
  aggregate_grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  aggregate_grid.cells["A2"] = @engine.Cell::Literal(
    @value.Value::Err(@value.XlError::NA),
  )
  aggregate_grid.cells["A3"] = @engine.Cell::Literal(@value.Value::Num(3.0))
  aggregate_grid.cells["A4"] = @engine.Cell::Literal(@value.Value::Text("x"))
  aggregate_grid.cells["A5"] = @engine.Cell::Literal(@value.Value::Num(5.0))
  w3_test_close(
    w3_test_grid_ev("=AGGREGATE(1,6,A1:A5)", aggregate_grid),
    3.0,
    1.0e-15,
  )
  assert_eq(
    w3_test_grid_ev("=AGGREGATE(1,0,A1:A5)", aggregate_grid),
    @value.Value::Err(@value.XlError::NA),
  )
  w3_test_close(
    w3_test_grid_ev("=AGGREGATE(16,6,A1:A5,0.5)", aggregate_grid),
    3.0,
    1.0e-15,
  )

  let subtotal_grid = @engine.new_grid()
  subtotal_grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  subtotal_grid.cells["A2"] = @engine.Cell::Formula("=SUBTOTAL(9,A3:A4)")
  subtotal_grid.cells["A3"] = @engine.Cell::Literal(@value.Value::Num(3.0))
  subtotal_grid.cells["A4"] = @engine.Cell::Literal(@value.Value::Num(4.0))
  assert_eq(
    w3_test_grid_ev("=SUBTOTAL(9,A1:A4)", subtotal_grid),
    @value.Value::Num(8.0),
  )
  assert_eq(
    w3_test_grid_ev("=SUBTOTAL(109,A1:A4)", subtotal_grid),
    @value.Value::Num(8.0),
  )
}

///|
test "W3 conditional and paired sums use Excel channels" {
  let grid = @engine.new_grid()
  grid.cells["A1"] = @engine.Cell::Literal(@value.Value::Num(10.0))
  grid.cells["A2"] = @engine.Cell::Literal(@value.Value::Num(20.0))
  grid.cells["A3"] = @engine.Cell::Literal(@value.Value::Num(30.0))
  grid.cells["B1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["B2"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  grid.cells["B3"] = @engine.Cell::Literal(@value.Value::Num(3.0))
  grid.cells["D1"] = @engine.Cell::Literal(@value.Value::Num(1.0))
  grid.cells["D2"] = @engine.Cell::Literal(@value.Value::Num(2.0))
  assert_eq(
    w3_test_grid_ev("=SUMIFS(A1:A3,B1:B3,\">1\")", grid),
    @value.Value::Num(50.0),
  )
  assert_eq(
    w3_test_grid_ev("=SUMIFS(A1:A3,D1:D2,\">0\")", grid),
    @value.Value::Err(@value.XlError::Value),
  )
  assert_eq(
    w3_test_ev("=SUMXMY2({1,2},{3;4})"),
    @value.Value::Err(@value.XlError::NA),
  )
  w3_test_close(w3_test_ev("=SERIESSUM(2,1,0,{1,2,3,4})"), 20.0, 1.0e-14)
}

///|
test "W3 Roman Arabic conversion and series" {
  assert_eq(w3_test_ev("=ROMAN(2026)"), @value.Value::Text("MMXXVI"))
  assert_eq(w3_test_ev("=ARABIC(\"MCMXCIX\")"), @value.Value::Num(1999.0))
  assert_eq(w3_test_ev("=ARABIC(\"IIII\")"), @value.Value::Num(4.0))
  assert_eq(w3_test_ev("=ARABIC(\"VX\")"), @value.Value::Num(5.0))
  assert_eq(
    w3_test_ev("=ARABIC(\"ABC\")"),
    @value.Value::Err(@value.XlError::Value),
  )
  w3_test_close(w3_test_ev("=CONVERT(68,\"F\",\"C\")"), 20.0, 1.0e-14)
  w3_test_close(w3_test_ev("=CONVERT(1,\"T\",\"ga\")"), 10000.0, 1.0e-12)
}

///|
test "W3 random functions use ctx and honor integer ranges" {
  let mut i = 0
  while i < 100 {
    match w3_test_ev("=RAND()") {
      @value.Value::Num(d) => assert_true(d >= 0.0 && d < 1.0)
      _ => panic()
    }
    match w3_test_ev("=RANDBETWEEN(-3,7)") {
      @value.Value::Num(d) =>
        assert_true(d >= -3.0 && d <= 7.0 && d.trunc() == d)
      _ => panic()
    }
    i += 1
  }
  assert_eq(
    w3_test_ev("=RANDBETWEEN(10,1)"),
    @value.Value::Err(@value.XlError::Num),
  )
}
