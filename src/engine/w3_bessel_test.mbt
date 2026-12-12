// Bessel regressions against mpmath truth (dps = 40), evaluated through the
// public evaluator so coercion, truncation, domains, and the final
// 15-significant-digit conversion are covered together with the kernels.
// Excel's own BESSEL* answer keys differ from these values by up to 4.7e-7
// relative; that gap is disclosed by the bessel-legacy-approximation bucket
// (ADR 0026) rather than reproduced here.

///|
fn w3_bessel_test_ev(formula : String) -> @value.Value {
  match @engine.eval_formula(formula, @engine.new_grid(), { now: None, }) {
    Ok(out) => out.value
    Err(_) => panic()
  }
}

///|
fn w3_bessel_test_close(formula : String, expected : Double) -> Unit raise {
  let actual = w3_bessel_test_ev(formula)
  match actual {
    @value.Value::Num(d) => {
      let scale = if d.abs() > expected.abs() {
        d.abs()
      } else {
        expected.abs()
      }
      let error = if scale == 0.0 { 0.0 } else { (d - expected).abs() / scale }
      assert_true(
        error <= 1.0e-14,
        msg="\{formula}: expected ~\{expected}, got \{d}",
      )
    }
    _ => panic()
  }
}

///|
test "W3 Bessel I matches the DLMF 10.25.2 power series" {
  let cases = [
    ("=BESSELI(1.9,2)", 0.6032724329434783),
    ("=BESSELI(0.5,0)", 1.0634833707413236),
    ("=BESSELI(-1,2)", 0.13574766976703828),
    ("=BESSELI(5,3)", 10.331150169151138),
    ("=BESSELI(1,0)", 1.2660658777520084),
    ("=BESSELI(2.5,1.9)", 2.5167162452886984),
    ("=BESSELI(1.5,2)", 0.33783461833568074),
    ("=BESSELI(10,0)", 2815.7166284662544),
    ("=BESSELI(-2.5,3)", -0.4743704087780356),
    ("=BESSELI(1,1.9)", 0.565159103992485),
    ("=BESSELI(0.1,0)", 1.0025015629340956),
    ("=BESSELI(100,0)", 1.0737517071310738e42),
    // Either side of the 3.75 legacy seed boundary, where the series has no
    // discontinuity at all.
    ("=BESSELI(3.7499999,0)", 9.11894508284308),
    ("=BESSELI(3.75,0)", 9.118945860844567),
    ("=BESSELI(3.75,1)", 7.780015229824416),
    ("=BESSELI(4,2)", 6.4221893752841055),
    ("=BESSELI(50,3)", 2.6777641388839413e20),
    ("=BESSELI(100,5)", 9.47009387303558e41),
  ]
  for case in cases {
    let (formula, expected) = case
    w3_bessel_test_close(formula, expected)
  }
  assert_eq(w3_bessel_test_ev("=BESSELI(0,0)"), @value.Value::Num(1.0))
  assert_eq(w3_bessel_test_ev("=BESSELI(0,2)"), @value.Value::Num(0.0))
  assert_eq(
    w3_bessel_test_ev("=BESSELI(1.5,-1)"),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W3 Bessel J matches Miller recurrence and DLMF 10.17.3 asymptotics" {
  let cases = [
    ("=BESSELJ(1.9,2)", 0.3299257276923872),
    ("=BESSELJ(0.5,0)", 0.9384698072408129),
    ("=BESSELJ(-1,2)", 0.11490348493190047),
    ("=BESSELJ(5,3)", 0.364831230613667),
    ("=BESSELJ(1,0)", 0.7651976865579666),
    ("=BESSELJ(2.5,1.9)", 0.49709410246427405),
    ("=BESSELJ(1.5,2)", 0.23208767214421472),
    ("=BESSELJ(10,0)", -0.24593576445134835),
    ("=BESSELJ(-2.5,3)", -0.21660039103911352),
    ("=BESSELJ(1,1.9)", 0.4400505857449335),
    ("=BESSELJ(0.1,0)", 0.99750156206604),
    ("=BESSELJ(100,0)", 0.019985850304223122),
    // |x| <= 30 stays on the Miller pass; above it the P/Q asymptotic takes
    // over once (4n^2 - 1) / (8|x|) drops to 0.05.
    ("=BESSELJ(2,2)", 0.35283402861563773),
    ("=BESSELJ(2.5,2)", 0.44605905843961724),
    ("=BESSELJ(8,5)", 0.18577477219056332),
    ("=BESSELJ(100,5)", -0.07419573696451393),
  ]
  for case in cases {
    let (formula, expected) = case
    w3_bessel_test_close(formula, expected)
  }
  assert_eq(w3_bessel_test_ev("=BESSELJ(0,0)"), @value.Value::Num(1.0))
  assert_eq(w3_bessel_test_ev("=BESSELJ(0,2)"), @value.Value::Num(0.0))
  assert_eq(
    w3_bessel_test_ev("=BESSELJ(1.5,-1)"),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W3 Bessel Y and K match Neumann series and DLMF 10.31.1 / 10.40.2" {
  let cases = [
    ("=BESSELY(1.9,2)", -0.669878679001289),
    ("=BESSELY(0.5,0)", -0.44451873350670656),
    ("=BESSELY(5,3)", 0.14626716269319276),
    ("=BESSELY(1,0)", 0.08825696421567696),
    ("=BESSELY(2.5,1.9)", 0.1459181379667858),
    ("=BESSELY(1.5,2)", -0.9321937597629739),
    ("=BESSELY(10,0)", 0.055671167283599395),
    ("=BESSELY(1,1.9)", -0.7812128213002887),
    ("=BESSELY(0.1,0)", -1.5342386513503667),
    ("=BESSELY(100,0)", -0.07724431336508315),
    ("=BESSELK(1.9,2)", 0.2969092982578029),
    ("=BESSELK(0.5,0)", 0.9244190712276659),
    ("=BESSELK(5,3)", 0.008291768415230933),
    ("=BESSELK(1,0)", 0.42102443824070834),
    ("=BESSELK(2.5,1.9)", 0.07389081634774707),
    ("=BESSELK(1.5,2)", 0.5836559632566508),
    ("=BESSELK(10,0)", 1.778006231616765e-05),
    ("=BESSELK(1,1.9)", 0.6019072301972346),
    ("=BESSELK(0.1,0)", 2.4270690247020164),
    ("=BESSELK(100,0)", 4.656628229175902e-45),
    // K switches from the double-double series to the asymptotic at x = 17;
    // Y switches from the Neumann series to the asymptotic at x = 30.
    ("=BESSELK(2,0)", 0.11389387274953344),
    ("=BESSELK(2,5)", 9.431049100596468),
    ("=BESSELY(8,0)", 0.22352148938756622),
    ("=BESSELK(100,5)", 5.2732561132929497e-45),
  ]
  for case in cases {
    let (formula, expected) = case
    w3_bessel_test_close(formula, expected)
  }
  assert_eq(
    w3_bessel_test_ev("=BESSELY(-1,2)"),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w3_bessel_test_ev("=BESSELK(-1,2)"),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w3_bessel_test_ev("=BESSELY(0,0)"),
    @value.Value::Err(@value.XlError::Num),
  )
  assert_eq(
    w3_bessel_test_ev("=BESSELK(0,0)"),
    @value.Value::Err(@value.XlError::Num),
  )
}
