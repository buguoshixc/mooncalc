// Bessel regressions against desktop Excel 2024 / 2611 / Build 20625.
// The public evaluator is used so coercion, truncation, domains, and the final
// 15-significant-digit conversion are covered together with the kernels.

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
test "W3 Bessel I preserves legacy seed and normalized backward recurrence" {
  let cases = [
    ("=BESSELI(1.9,2)", 0.6032724354874498),
    ("=BESSELI(0.5,0)", 1.0634833439946074),
    ("=BESSELI(-1,2)", 0.13574766658069928),
    ("=BESSELI(5,3)", 10.331150195999527),
    ("=BESSELI(1,0)", 1.2660658480342601),
    ("=BESSELI(2.5,1.9)", 2.516716242025361),
    ("=BESSELI(1.5,2)", 0.33783462087443816),
    ("=BESSELI(10,0)", 2815.7166648041534),
    ("=BESSELI(-2.5,3)", -0.4743704128646217),
    ("=BESSELI(1,1.9)", 0.5651590975819435),
    ("=BESSELI(0.1,0)", 1.0025015614596955),
    ("=BESSELI(100,0)", 1.0737511994317893e42),
    // Fresh switch probes: 3.75 selects the large-argument I0 seed.
    ("=BESSELI(3.7499999,0)", 9.1189450219989734),
    ("=BESSELI(3.75,0)", 9.1189459937909909),
    ("=BESSELI(3.75,1)", 7.78001515135595),
    ("=BESSELI(4,2)", 6.4221894991960946),
    ("=BESSELI(50,3)", 2.6777595557897624e20),
    ("=BESSELI(100,5)", 9.4700829495407471e41),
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
test "W3 Bessel J preserves forward and Miller recurrence switches" {
  let cases = [
    ("=BESSELJ(1.9,2)", 0.3299258286697852),
    ("=BESSELJ(0.5,0)", 0.9384698074235406),
    ("=BESSELJ(-1,2)", 0.11490348499246938),
    ("=BESSELJ(5,3)", 0.36483123351500163),
    ("=BESSELJ(1,0)", 0.7651976837548592),
    ("=BESSELJ(2.5,1.9)", 0.49709410250442176),
    ("=BESSELJ(1.5,2)", 0.23208767901744795),
    ("=BESSELJ(10,0)", -0.2459357644412996),
    ("=BESSELJ(-2.5,3)", -0.21660040280734166),
    ("=BESSELJ(1,1.9)", 0.4400505856771301),
    ("=BESSELJ(0.1,0)", 0.9975015647700167),
    ("=BESSELJ(100,0)", 0.019985850252688894),
    // |x| = n stays on Miller; |x| > n uses the J0/J1 forward recurrence.
    ("=BESSELJ(2,2)", 0.3528342075141756),
    ("=BESSELJ(2.5,2)", 0.44605905783029426),
    ("=BESSELJ(8,5)", 0.18577502115405917),
    ("=BESSELJ(100,5)", -0.074195736962035047),
  ]
  for case in cases {
    let (formula, expected) = case
    w3_bessel_test_close(formula, expected)
  }
  assert_eq(
    w3_bessel_test_ev("=BESSELJ(0,0)"),
    @value.Value::Num(1.00000000283141),
  )
  assert_eq(w3_bessel_test_ev("=BESSELJ(0,2)"), @value.Value::Num(0.0))
  assert_eq(
    w3_bessel_test_ev("=BESSELJ(1.5,-1)"),
    @value.Value::Err(@value.XlError::Num),
  )
}

///|
test "W3 Bessel Y and K preserve rational seeds and forward recurrence" {
  let cases = [
    ("=BESSELY(1.9,2)", -0.6698786736958312),
    ("=BESSELY(0.5,0)", -0.44451873376270784),
    ("=BESSELY(5,3)", 0.1462671633022527),
    ("=BESSELY(1,0)", 0.08825697139770806),
    ("=BESSELY(2.5,1.9)", 0.14591813750831284),
    ("=BESSELY(1.5,2)", -0.9321937606262339),
    ("=BESSELY(10,0)", 0.05567116743095123),
    ("=BESSELY(1,1.9)", -0.7812128209531197),
    ("=BESSELY(0.1,0)", -1.5342386613496624),
    ("=BESSELY(100,0)", -0.0772443133567247),
    ("=BESSELK(1.9,2)", 0.2969093013742746),
    ("=BESSELK(0.5,0)", 0.9244190350213235),
    ("=BESSELK(5,3)", 0.008291768371403167),
    ("=BESSELK(1,0)", 0.421024421083418),
    ("=BESSELK(2.5,1.9)", 0.07389081565026694),
    ("=BESSELK(1.5,2)", 0.5836559741666656),
    ("=BESSELK(10,0)", 1.7780061933126626e-5),
    ("=BESSELK(1,1.9)", 0.6019072316669057),
    ("=BESSELK(0.1,0)", 2.427069024858024),
    ("=BESSELK(100,0)", 4.656628697971076e-45),
    // Seed switches at x=2 (K) and x=8 (J/Y), including x=2's short decimals.
    ("=BESSELK(2,0)", 0.11389388),
    ("=BESSELK(2,5)", 9.4310492399999983),
    ("=BESSELY(8,0)", 0.22352148924968093),
    ("=BESSELK(100,5)", 5.273255628692569e-45),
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
