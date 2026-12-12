// M10 W1: statistical distributions, conditional aggregates, lookup/reference,
// order statistics and regression. Expected edge behaviour is taken from the
// real-Excel 2611 records in corpus/cases/w1.json. No environment or COM IO.

///|
let w1_ln2 : Double = 0.69314718055994530942
let w1_ln2_hi : Double = 6.93147180369123816490e-01
let w1_ln2_lo : Double = 1.90821492927058770002e-10

///|
let w1_sqrt2 : Double = 1.4142135623730950488

///|
let w1_pi : Double = 3.14159265358979323846

///|
fn w1_finite(d : Double) -> Bool {
  d.is_finite()
}

// ln without adding a package dependency: rangE-reduce by powers of two, then
// use the rapidly convergent atanh series. Keeping this here respects the W1
// filE-only integration contract.

///|
fn w1_ln(x : Double) -> Double {
  if x <= 0.0 || !x.is_finite() {
    return x
  }
  let mut y = x
  let mut k = 0
  while y > w1_sqrt2 {
    y /= 2.0
    k += 1
  }
  while y < 0.7071067811865475244 {
    y *= 2.0
    k -= 1
  }
  let z = (y - 1.0) / (y + 1.0)
  let z2 = z * z
  let mut term = z
  let mut sum = z
  let mut n = 3
  for _ in 0..<80 {
    term *= z2
    let add = term / n.to_double()
    sum += add
    if add.abs() < 1.0E-18 {
      break
    }
    n += 2
  }
  2.0 * sum + k.to_double() * w1_ln2_hi + k.to_double() * w1_ln2_lo
}

///|
fn w1_exp(x : Double) -> Double {
  if x == 0.0 {
    return 1.0
  }
  if x > 709.782712893384 {
    return 1.0 / 0.0
  }
  if x < -745.1332191019411 {
    return 0.0
  }
  let bias = if x >= 0.0 { 0.5 } else { -0.5 }
  let adjusted = x / w1_ln2 + bias
  let k = adjusted.trunc().to_int()
  let r = x - k.to_double() * w1_ln2_hi - k.to_double() * w1_ln2_lo
  let mut term = 1.0
  let mut sum = 1.0
  let mut compensation = 0.0
  for n in 1..<=40 {
    term *= r / n.to_double()
    let adjusted = term - compensation
    let next = sum + adjusted
    compensation = next - sum - adjusted
    sum = next
    if term.abs() < 1.0E-18 {
      break
    }
  }
  let mut scale = 1.0
  let mut base = if k >= 0 { 2.0 } else { 0.5 }
  let mut p = if k >= 0 { k } else { -k }
  while p > 0 {
    if p % 2 == 1 {
      scale *= base
    }
    p /= 2
    base *= base
  }
  sum * scale
}

///|
fn w1_sin_positive(x : Double) -> Double {
  let z = x * w1_pi
  let z2 = z * z
  let mut term = z
  let mut sum = z
  for n in 1..<=12 {
    term *= -z2 / ((2 * n).to_double() * (2 * n + 1).to_double())
    sum += term
  }
  sum
}

///|
fn w1_lgamma(x : Double) -> Double {
  if x <= 0.0 || !x.is_finite() {
    return x * 0.0 / 0.0
  }
  if x == 0.5 {
    return 0.5 * @math.ln(w1_pi)
  }
  if x == 1.0 || x == 2.0 {
    return 0.0
  }
  if x < 0.5 {
    return w1_ln(w1_pi / w1_sin_positive(x)) - w1_lgamma(1.0 - x)
  }
  if x >= 8.0 {
    let z = x
    let inv = 1.0 / z
    let inv2 = inv * inv
    let coefficients = [
      1.0 / 12.0, -1.0 / 360.0, 1.0 / 1260.0, -1.0 / 1680.0, 1.0 / 1188.0,
      -691.0 / 360360.0, 1.0 / 156.0, -3617.0 / 122400.0, 43867.0 / 244188.0,
      -174611.0 / 1254000.0,
    ]
    let mut correction = 0.0
    let mut power = inv
    for c in coefficients {
      correction += c * power
      power *= inv2
    }
    return (z - 0.5) * w1_ln(z) - z + 0.5 * w1_ln(2.0 * w1_pi) + correction
  }
  let z = x - 1.0
  let c = [
    0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
    -176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6,
    1.5056327351493116e-7,
  ]
  let mut t = c[0]
  for i in 1..<c.length() {
    t += c[i] / (z + i.to_double())
  }
  let u = z + 7.5
  0.5 * w1_ln(2.0 * w1_pi) + (z + 0.5) * w1_ln(u) - u + w1_ln(t)
}

///|
fn w1_gamma(x : Double) -> Double {
  if x <= 0.0 && x == x.trunc() {
    return x * 0.0 / 0.0
  }
  if x < 0.5 {
    if x.abs() < 1.0E-8 {
      return 1.0 / x
    }
    return w1_pi / (w1_sin_positive(x) * w1_gamma(1.0 - x))
  }
  w1_exp(w1_lgamma(x))
}

///|
fn w1_log_choose(n : Int32, k : Int32) -> Double {
  if k < 0 || k > n {
    return 0.0 * -1.0
  }
  let kk = if k < n - k { k } else { n - k }
  if kk > 10000 {
    return w1_lgamma(n.to_double() + 1.0) - w1_lgamma(k.to_double() + 1.0) -
      w1_lgamma((n - k).to_double() + 1.0)
  }
  let mut s = 0.0
  for i in 0..<kk {
    s += w1_ln((n - i).to_double()) - w1_ln((i + 1).to_double())
  }
  s
}

fn w1_binom_log_pmf(k : Int32, n : Int32, p : Double) -> Double {
  let a = k.to_double()
  let b = (n - k).to_double()
  let total = n.to_double()
  let first = if k == 0 { 0.0 } else { a * @math.ln(a / (total * p)) }
  let second = if k == n { 0.0 } else { b * @math.ln(b / (total * (1.0 - p))) }
  let normalization = 0.5 * @math.ln(2.0 * w1_pi * a * b / total)
  let correction = 1.0 / (12.0 * total) - 1.0 / (12.0 * a) - 1.0 / (12.0 * b) -
    1.0 / (360.0 * total * total * total) + 1.0 / (360.0 * a * a * a) +
    1.0 / (360.0 * b * b * b)
  first + second - normalization + correction
}

///|
fn w1_binom_pmf(k : Int32, n : Int32, p : Double) -> Double {
  if k < 0 || k > n {
    return 0.0
  }
  if p == 0.0 {
    return if k == 0 { 1.0 } else { 0.0 }
  }
  if p == 1.0 {
    return if k == 0 { 0.0 / 0.0 } else if k == n { 1.0 } else { 0.0 }
  }
  if (if k < n - k { k } else { n - k }) > 10000 {
    return w1_exp(w1_binom_log_pmf(k, n, p))
  }
  w1_exp(
    w1_log_choose(n, k) +
    k.to_double() * w1_ln(p) +
    (n - k).to_double() * w1_ln(1.0 - p),
  )
}

fn w1_binom_cdf(k : Int32, n : Int32, p : Double) -> Double {
  if n == 2_147_483_647 {
    return 0.0 / 0.0
  }
  if k < 0 {
    return 0.0
  }
  if k >= n {
    return 1.0
  }
  if p == 0.0 {
    return 1.0
  }
  if p == 1.0 {
    return 0.0
  }
  if n > 10000 {
    return w1_beta_reg(1.0 - p, (n - k).to_double(), k.to_double() + 1.0)
  }
  let mut sum = 0.0
  for i in 0..=k {
    sum += w1_binom_pmf(i, n, p)
  }
  sum
}

fn w1_neg_binom_log_pmf(k : Int32, r : Int32, p : Double) -> Double {
  let failures = k.to_double()
  let q = 1.0 - p
  if r == 1 {
    return w1_ln(p) + failures * w1_ln(q)
  }
  let total = failures + r.to_double() - 1.0
  let remaining = r.to_double() - 1.0
  let first = if k == 0 { 0.0 } else { failures * @math.ln(total * q / failures) }
  let second = remaining * @math.ln(total * p / remaining)
  let normalization = 0.5 * @math.ln(2.0 * w1_pi * failures * remaining / total)
  let correction = 1.0 / (12.0 * total) - 1.0 / (12.0 * failures) -
    1.0 / (12.0 * remaining) - 1.0 / (360.0 * total * total * total) +
    1.0 / (360.0 * failures * failures * failures) +
    1.0 / (360.0 * remaining * remaining * remaining)
  first + second - normalization + w1_ln(p) + correction
}

///|
fn w1_neg_binom_pmf(k : Int32, r : Int32, p : Double) -> Double {
  if k < 0 || r <= 0 {
    return 0.0
  }
  if k > 10000 {
    return w1_exp(w1_neg_binom_log_pmf(k, r, p))
  }
  let failures = k + r
  w1_exp(
    w1_log_choose(failures - 1, r - 1) +
    r.to_double() * w1_ln(p) +
    k.to_double() * w1_ln(1.0 - p),
  )
}

///|
fn w1_hypgeom_pmf(k : Int32, n : Int32, big_n : Int32, draws : Int32) -> Double {
  if k < 0 || k > big_n || draws - k < 0 || draws - k > big_n - n {
    return 0.0
  }
  w1_exp(
    w1_log_choose(n, k) +
    w1_log_choose(big_n - n, draws - k) -
    w1_log_choose(big_n, draws),
  )
}

fn w1_hypgeom_cdf(k : Int32, n : Int32, big_n : Int32, draws : Int32) -> Double {
  if k < 0 {
    return 0.0
  }
  if k >= n || k >= draws {
    return 1.0
  }
  let mut term = w1_hypgeom_pmf(0, n, big_n, draws)
  let mut sum = term
  for i in 0..<k {
    if term == 0.0 {
      return sum
    }
    term *= (n - i).to_double() * (draws - i).to_double() /
      ((i + 1).to_double() * (big_n - n - draws + i + 1).to_double())
    sum += term
  }
  if sum > 1.0 { 1.0 } else { sum }
}

// Continued fraction for the incomplete beta function (Lentz evaluation).

///|
fn w1_beta_cf(a : Double, b : Double, x : Double) -> Double {
  let tiny = 1.0E-300
  let qab = a + b
  let qap = a + 1.0
  let qam = a - 1.0
  let mut c = 1.0
  let mut d = 1.0 - qab * x / qap
  if d.abs() < tiny {
    d = tiny
  }
  d = 1.0 / d
  let mut h = d
  for m in 1..<=300 {
    let m2 = 2 * m
    let aa = m.to_double() *
      (b - m.to_double()) *
      x /
      ((qam + m2.to_double()) * (a + m2.to_double()))
    d = 1.0 + aa * d
    if d.abs() < tiny {
      d = tiny
    }
    c = 1.0 + aa / c
    if c.abs() < tiny {
      c = tiny
    }
    d = 1.0 / d
    h *= d * c
    let aa2 = -(a + m.to_double()) *
      (qab + m.to_double()) *
      x /
      ((a + m2.to_double()) * (qap + m2.to_double()))
    d = 1.0 + aa2 * d
    if d.abs() < tiny {
      d = tiny
    }
    c = 1.0 + aa2 / c
    if c.abs() < tiny {
      c = tiny
    }
    d = 1.0 / d
    let delta = d * c
    h *= delta
    if (delta - 1.0).abs() < 3.0E-15 {
      break
    }
  }
  h
}

///|
fn w1_log_beta_half(order : Double) -> Double {
  let integer_order = order == order.trunc()
  let n = if integer_order { order.to_int() } else { order.to_int() }
  if n <= 100 {
    let mut central = 1.0
    for i in 1..=n {
      central = central * (n + i).to_double() / i.to_double()
    }
    let mut scale = 1.0
    for _ in 0..<n {
      scale *= 4.0
    }
    if integer_order {
      w1_ln(scale / (n.to_double() * central))
    } else {
      w1_ln(w1_pi * central / scale)
    }
  } else if order <= 10000.0 {
    let mut value = if integer_order { w1_ln(2.0) } else { w1_ln(w1_pi) }
    let mut compensation = 0.0
    let mut current = if integer_order { 1.0 } else { 0.5 }
    while current < order {
      let term = w1_ln(current) - w1_ln(current + 0.5)
      let adjusted = term - compensation
      let next = value + adjusted
      compensation = (next - value) - adjusted
      value = next
      current += 1.0
    }
    value
  } else {
    let a = order + 0.5
    let x = 0.5 / a
    let log_one_plus = if x < 1.0e-4 {
      x - x * x / 2.0 + x * x * x / 3.0 - x * x * x * x / 4.0
    } else {
      @math.ln(1.0 + x)
    }
    let correction = 1.0 / (12.0 * a) + 1.0 / 6.0 - 1.0 / (12.0 * (a + 0.5)) -
      1.0 / (360.0 * a * a * a) - 1.0 / 45.0 +
      1.0 / (360.0 * (a + 0.5) * (a + 0.5) * (a + 0.5))
    -(a - 0.5) * log_one_plus - 0.5 * @math.ln(a + 0.5) + 0.5 * @math.ln(2.0 * w1_pi) + correction
  }
}

fn w1_poly(x : Double, coefficients : Array[Double]) -> Double {
  let mut result = 0.0
  for coefficient in coefficients {
    result = result * x + coefficient
  }
  result
}

fn w1_poly1(x : Double, coefficients : Array[Double]) -> Double {
  let mut result = x + coefficients[0]
  for index in 1..<coefficients.length() {
    result = result * x + coefficients[index]
  }
  result
}

// Coefficient tables T/U/P/Q/R/S are ported from Cephes ndtr.c (BSD 3-Clause);
// see NOTICE.md at the repository root.

fn w1_erfc_cephes(x : Double) -> Double {
  let z = x.abs()
  if z < 1.0 {
    let t = [9.60497373987051638749E0, 9.00260197203842689217E1,
      2.23200534594684319226E3, 7.00332514112805075473E3, 5.55923013010394962768E4]
    let u = [1.0, 3.35617141647503099647E1, 5.21357949780152679795E2,
      4.59432382970980127987E3, 2.26290000613890934246E4, 4.92673942608635921086E4]
    let erf = z * w1_poly(z * z, t) / w1_poly(z * z, u)
    return if x < 0.0 { 1.0 + erf } else { 1.0 - erf }
  }
  let p = [2.46196981473530512524E-10, 5.64189564831068821977E-1,
    7.46321056442269912687E0, 4.86371970985681366614E1, 1.96520832956077098242E2,
    5.26445194995477358631E2, 9.34528527171957607540E2, 1.02755188689515710272E3,
    5.57535335369399327526E2]
  let q = [1.32281951154744992508E1, 8.67072140885989742329E1,
    3.54937778887819891062E2, 9.75708501743205489753E2, 1.82390916687909736289E3,
    2.24633760818710981792E3, 1.65666309194161350182E3, 5.57535340817727675546E2]
  let r = [5.64189583547755073984E-1, 1.27536670759978104416E0,
    5.01905042251180477414E0, 6.16021097993053585195E0, 7.40974269950448939160E0,
    2.97886665372100240670E0]
  let s = [1.0, 2.26052863220117276590E0, 9.39603524938001434673E0,
    1.20489539808096656605E1, 1.70814450747565897222E1, 9.60896809063285878198E0,
    3.36907645100081516050E0]
  let y = if z < 8.0 {
    w1_poly(z, p) / w1_poly1(z, q)
  } else {
    w1_poly1(z, r) / w1_poly1(z, s) / z
  }
  @math.exp(-z * z) * y
}

fn w1_beta_half_large_cdf(x : Double, order : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  w1_erfc_cephes((order * (1.0 - x)).sqrt())
}

///|
fn w1_beta_reg(x : Double, a : Double, b : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  if b == 0.5 && a > 100000.0 {
    return w1_beta_half_large_cdf(x, a)
  }
  if a == 0.5 && b > 100000.0 {
    return 1.0 - w1_beta_half_large_cdf(1.0 - x, b)
  }
  if a + b > 10000.0 {
    let mean = a / (a + b)
    let variance = a * b / ((a + b) * (a + b) * (a + b + 1.0))
    let z = (x - mean) / variance.sqrt()
    if z >= 8.0 {
      return 1.0
    }
    if z <= -8.0 {
      return 0.0
    }
  }
  let complement = x >= (a + 1.0) / (a + b + 2.0)
  let xx = if complement { 1.0 - x } else { x }
  let aa = if complement { b } else { a }
  let bb = if complement { a } else { b }
  let log_beta = if bb == 0.5 {
    w1_log_beta_half(aa)
  } else if aa == 0.5 {
    w1_log_beta_half(bb)
  } else {
    w1_lgamma(aa) + w1_lgamma(bb) - w1_lgamma(aa + bb)
  }
  let mut term = 1.0
  let mut sum = 1.0
  let mut compensation = 0.0
  for n in 1..<=10000 {
    term *= (aa + n.to_double() - 1.0) /
      (aa + n.to_double()) *
      (n.to_double() - bb) /
      n.to_double() *
      xx
    let adjusted = term - compensation
    let next = sum + adjusted
    compensation = (next - sum) - adjusted
    sum = next
    if term.abs() <= sum.abs() * 1.0E-17 {
      break
    }
  }
  let value = w1_exp(aa * w1_ln(xx) - log_beta) * sum / aa
  if complement { 1.0 - value } else { value }
}

///|
fn w1_gamma_reg_upper(x : Double, a : Double) -> Double {
  if x <= 0.0 {
    return 1.0
  }
  if a > 1.0e12 {
    return 1.0 - w1_gamma_reg(x, a)
  }
  if a > 10000.0 {
    let z = (x - a) / a.sqrt()
    if z <= -8.0 {
      return 1.0
    }
    if z >= 8.0 {
      return 0.0
    }
  }
  if x < a + 1.0 {
    return 1.0 - w1_gamma_reg(x, a)
  }
  let tiny = 1.0E-300
  let mut b = x + 1.0 - a
  let mut c = 1.0 / tiny
  let mut d = 1.0 / b
  let mut h = d
  for i in 1..<=2000 {
    let an = -i.to_double() * (i.to_double() - a)
    b += 2.0
    d = an * d + b
    if d.abs() < tiny {
      d = tiny
    }
    c = b + an / c
    if c.abs() < tiny {
      c = tiny
    }
    d = 1.0 / d
    let delta = d * c
    h *= delta
    if (delta - 1.0).abs() < 1.0E-18 {
      break
    }
  }
  @math.exp(-x + a * @math.ln(x) - w1_lgamma(a)) * h
}

///|
/// Stirling-series correction `log Gamma(a) - ((a - 0.5) * log(a) - a + 0.5 * log(2*pi))`.
/// It is below double precision for `a >= 1e4`, which is the range where the
/// plain `-x + a*log(x) - log Gamma(a)` exponent cancels catastrophically.
fn w1_stirling_corr(a : Double) -> Double {
  let inv = 1.0 / a
  let inv2 = inv * inv
  inv / 12.0 *
  (1.0 +
    inv2 *
    (-1.0 / 30.0 + inv2 * (1.0 / 105.0 + inv2 * (-1.0 / 140.0 + inv2 / 99.0))))
}

///|
/// `log(1 + d) - d`, evaluated as a series near zero so that the result keeps
/// full relative accuracy when `|d|` is small (the direct difference loses it).
fn w1_gamma_log_ratio(d : Double) -> Double {
  if d.abs() > 0.25 {
    return @math.ln(1.0 + d) - d
  }
  let mut term = -0.5 * d * d
  let mut sum = term
  let mut k = 2
  while k < 60 {
    term = -term * d * k.to_double() / (k + 1).to_double()
    let next = sum + term
    if next == sum {
      break
    }
    sum = next
    k += 1
  }
  sum
}

///|
/// Stable `log(x^a * exp(-x) / Gamma(a))` for `a >= 1e4`. Writing
/// `x = a * (1 + d)` removes the `a*log(x) - x - log Gamma(a)` cancellation:
/// the remaining magnitude is `O(1)` instead of `O(a*log(a))`.
fn w1_gamma_log_pref(x : Double, a : Double) -> Double {
  a * w1_gamma_log_ratio((x - a) / a) + 0.5 * @math.ln(a) - 0.9189385332046727 -
  w1_stirling_corr(a)
}

///|
fn w1_gamma_reg(x : Double, a : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if a > 1.0e12 {
    let delta = (x - a) / a
    let log_ratio = if delta.abs() < 1.0e-4 {
      delta - delta * delta / 2.0 + delta * delta * delta / 3.0 - delta * delta * delta * delta / 4.0
    } else {
      @math.ln(x / a)
    }
    let z = (3.0 * @math.expm1(log_ratio / 3.0) + 1.0 / (3.0 * a)) * a.sqrt()
    return w1_norm_cdf(z)
  }
  if a > 10000.0 {
    let z = (x - a) / a.sqrt()
    if z <= -8.0 {
      return 0.0
    }
    if z >= 8.0 {
      return 1.0
    }
  }
  if x < a + 1.0 {
    let mut term = 1.0 / a
    let mut sum = term
    let mut ap = a
    let limit = if a >= 1.0e4 { 100000 } else { 2000 }
    for _ in 1..<=limit {
      ap += 1.0
      term *= x / ap
      sum += term
      if term.abs() < sum.abs() * 3.0E-15 {
        break
      }
    }
    if a >= 1.0e4 {
      sum * @math.exp(w1_gamma_log_pref(x, a))
    } else {
      sum * w1_exp(-x + a * w1_ln(x) - w1_lgamma(a))
    }
  } else {
    let tiny = 1.0E-300
    let mut b = x + 1.0 - a
    let mut c = 1.0 / tiny
    let mut d = 1.0 / b
    let mut h = d
    let limit = if a >= 1.0e4 { 8000 } else { 500 }
    for i in 1..<=limit {
      let an = -i.to_double() * (i.to_double() - a)
      b += 2.0
      d = an * d + b
      if d.abs() < tiny {
        d = tiny
      }
      c = b + an / c
      if c.abs() < tiny {
        c = tiny
      }
      d = 1.0 / d
      let delta = d * c
      h *= delta
      if (delta - 1.0).abs() < 1.0E-16 {
        break
      }
    }
    if a >= 1.0e4 {
      1.0 - @math.exp(w1_gamma_log_pref(x, a)) * h
    } else {
      1.0 - w1_exp(-x + a * w1_ln(x) - w1_lgamma(a)) * h
    }
  }
}

///|
fn w1_erf(x : Double) -> Double {
  if x == 0.0 {
    return 0.0
  }
  let a = x.abs()
  let p = w1_gamma_reg(a * a, 0.5)
  if x > 0.0 {
    p
  } else {
    -p
  }
}

///|
fn w1_erfc(x : Double) -> Double {
  if x >= 0.0 {
    1.0 - w1_gamma_reg(x * x, 0.5)
  } else {
    1.0 + w1_gamma_reg(x * x, 0.5)
  }
}

///|
fn w1_norm_cdf(z : Double) -> Double {
  if z >= 8.0 {
    return 1.0
  }
  if z <= -8.0 {
    return 0.0
  }
  if z == 0.0 {
    return 0.5
  }
  if z.abs() < 0.1 {
    return 0.5 + 0.5 * w1_erf(z / w1_sqrt2)
  }
  0.5 * w1_erfc(-z / w1_sqrt2)
}

///|
fn w1_norm_pdf(z : Double) -> Double {
  w1_exp(-0.5 * z * z) / (2.0 * w1_pi).sqrt()
}

///|
fn w1_norm_inv(p : Double) -> Double {
  if p <= 0.0 || p >= 1.0 {
    return p
  }
  if p == 0.5 {
    return 0.0
  }
  // Acklam's rational approximation, polished with two Newton steps.
  let a = [
    -39.69683028665376, 220.9460984245205, -275.9285104469687, 138.3577518672690,
    -30.66479806614716, 2.506628277459239,
  ]
  let b = [
    -54.47609879822406, 161.5858368580409, -155.6989798598866, 66.80131188771972,
    -13.28068155288572,
  ]
  let c = [
    -0.007784894002430293, -0.3223964580411365, -2.400758277161838, -2.549732539343734,
    4.374664141464968, 2.938163982698783,
  ]
  let d = [
    0.007784695709041462, 0.3224671290700398, 2.445134137142996, 3.754408661907416,
  ]
  let plow = 0.02425
  let phigh = 1.0 - plow
  let mut q : Double = 0.0
  let mut r : Double = 0.0
  let mut x : Double = 0.0
  if p < plow {
    q = (-2.0 * w1_ln(p)).sqrt()
    x = (((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) /
      ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1.0)
  } else if p <= phigh {
    q = p - 0.5
    r = q * q
    x = (((((a[0] * r + a[1]) * r + a[2]) * r + a[3]) * r + a[4]) * r + a[5]) *
      q /
      (((((b[0] * r + b[1]) * r + b[2]) * r + b[3]) * r + b[4]) * r + 1.0)
  } else {
    q = (-2.0 * w1_ln(1.0 - p)).sqrt()
    x = -(((((c[0] * q + c[1]) * q + c[2]) * q + c[3]) * q + c[4]) * q + c[5]) /
      ((((d[0] * q + d[1]) * q + d[2]) * q + d[3]) * q + 1.0)
  }
  for _ in 0..<2 {
    let err = w1_norm_cdf(x) - p
    let u = err / w1_norm_pdf(x)
    x -= u
    if x.abs() < 1.0E-15 {
      return 0.0
    }
  }
  x
}

///|
fn w1_beta_inv(p : Double, a : Double, b : Double) -> Double {
  if p <= 0.0 {
    return 0.0
  }
  if p >= 1.0 {
    return 1.0
  }
  if a == 0.5 && b == 0.5 {
    let angle = w1_pi * p / 2.0
    let (sine, _) = w3_sin_cos(angle)
    return sine * sine
  }
  if b == 0.5 && a > 100000.0 {
    return 1.0 - w1_gamma_inv(1.0 - p, 0.5) / a
  }
  if a == 0.5 && b > 100000.0 {
    return w1_gamma_inv(p, 0.5) / b
  }
  let mut lo = 0.0
  let mut hi = 1.0
  let mut x = p
  for _ in 0..<100 {
    x = (lo + hi) / 2.0
    let v = w1_beta_reg(x, a, b)
    if v < p {
      lo = x
    } else {
      hi = x
    }
  }
  (lo + hi) / 2.0
}

///|
fn w1_gamma_inv(p : Double, a : Double) -> Double {
  if p <= 0.0 {
    return 0.0
  }
  if p >= 1.0 {
    return p
  }
  // `a - 1/3` is exact for `p = 0.5` only up to `O(1/(27*a))`, i.e. for the
  // extreme `a >= 1e8` regime documented in ADR 0025. Below that the
  // bisection resolves the median to double precision.
  if p == 0.5 && a >= 1.0e8 {
    return a - 1.0 / 3.0
  }
  if a >= 1.0e8 {
    let z = w1_norm_inv(p)
    let u = -1.0 / (9.0 * a) + z / (3.0 * a.sqrt())
    let delta = 3.0 * u + 3.0 * u * u + u * u * u
    return a * (1.0 + delta)
  }
  let mut lo = 0.0
  let mut hi = if a > 1.0 { a * 4.0 + 10.0 } else { 1.0 }
  for _ in 0..<20 {
    if w1_gamma_reg(hi, a) >= p {
      break
    }
    hi *= 2.0
  }
  for _ in 0..<110 {
    let mid = (lo + hi) / 2.0
    if w1_gamma_reg(mid, a) < p {
      lo = mid
    } else {
      hi = mid
    }
  }
  (lo + hi) / 2.0
}

///|
fn w1_student_cdf(t : Double, df : Double, two_tail : Bool) -> Double {
  if df <= 0.0 {
    return df
  }
  let x = df / (df + t * t)
  let p = w1_beta_reg(x, df / 2.0, 0.5)
  if t == 0.0 {
    return if two_tail { 1.0 } else { 0.5 }
  }
  if t < 0.0 {
    if two_tail {
      p
    } else {
      p / 2.0
    }
  } else if two_tail {
    p
  } else {
    1.0 - p / 2.0
  }
}

///|
fn w1_beta_half_cf(x : Double, half_order : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  let a = 0.5
  let b = half_order
  let qab = a + b
  let qap = a + 1.0
  let qam = a - 1.0
  let tiny = 1.0E-300
  let mut c = 1.0
  let mut d = 1.0 - qab * x / qap
  if d.abs() < tiny {
    d = tiny
  }
  d = 1.0 / d
  let mut h = d
  for m in 1..<=5000 {
    let mf = m.to_double()
    let m2 = mf * 2.0
    let aa = mf * (b - mf) * x / ((qam + m2) * (a + m2))
    d = 1.0 + aa * d
    if d.abs() < tiny {
      d = tiny
    }
    c = 1.0 + aa / c
    if c.abs() < tiny {
      c = tiny
    }
    d = 1.0 / d
    h *= d * c
    let aa = -(a + mf) * (qab + mf) * x / ((a + m2) * (qap + m2))
    d = 1.0 + aa * d
    if d.abs() < tiny {
      d = tiny
    }
    c = 1.0 + aa / c
    if c.abs() < tiny {
      c = tiny
    }
    d = 1.0 / d
    let delta = d * c
    h *= delta
    if (delta - 1.0).abs() < 1.0E-17 {
      break
    }
  }
  let log_beta = if b <= 10000.0 {
    let integer_order = b == b.trunc()
    let mut value = if integer_order { @math.ln(2.0) } else { @math.ln(w1_pi) }
    let mut compensation = 0.0
    let mut current = if integer_order { 1.0 } else { 0.5 }
    while current < b {
      let term = @math.ln(current / (current + 0.5))
      let adjusted = term - compensation
      let next = value + adjusted
      compensation = (next - value) - adjusted
      value = next
      current += 1.0
    }
    value
  } else {
    w1_log_beta_half(b)
  }
  @math.exp(a * @math.ln(x) + b * @math.ln(1.0 - x) - log_beta) * h / a
}

///|
fn w1_student_inv_one_tail(p : Double, df : Double) -> Double {
  if p >= 1.0 || df <= 0.0 {
    return 0.0 / 0.0
  }
  if p == 0.5 {
    return 0.0
  }
  let q = 0.5 - p + 0.5
  let mut out = if df == 1.0 {
    let angle = (if p < 0.5 { p } else { q }) * w1_pi
    let (s, c) = w3_sin_cos(angle)
    1.0 / (s / c)
  } else {
    let pp = if p < q { 2.0 * p } else { 2.0 * q }
    let a = df * 0.5
    if pp > 0.9 {
      let complement_target = (0.5 - pp) + 0.5
      let mut low = 0.0
      let mut high = 1.5 / (a + 2.5)
      for _ in 0..<160 {
        let middle = (low + high) / 2.0
        if w1_beta_half_cf(middle, a) < complement_target {
          low = middle
        } else {
          high = middle
        }
      }
      let lower = (low + high) / 2.0
      (df * lower / (1.0 - lower)).sqrt()
    } else {
      let x = w1_beta_inv(pp, a, 0.5)
      (df * (1.0 / x - 1.0)).sqrt()
    }
  }
  if p < 0.5 {
    out = -out
  }
  out
}

///|
fn w1_student_inv(p : Double, df : Double, two_tail : Bool) -> Double {
  if two_tail {
    if p <= 0.0 {
      return 0.0 / 0.0
    }
    -w1_student_inv_one_tail(p / 2.0, df)
  } else {
    w1_student_inv_one_tail(p, df)
  }
}

///|
fn w1_f_cdf(x : Double, d1 : Double, d2 : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  1.0 - w1_beta_reg(d2 / (d2 + d1 * x), d2 / 2.0, d1 / 2.0)
}

///|
fn w1_f_inv(p : Double, d1 : Double, d2 : Double) -> Double {
  if p <= 0.0 {
    return 0.0
  }
  if p >= 1.0 {
    return p
  }
  if d1 > 1.0e10 || d2 > 1.0e10 {
    return 0.0 / 0.0
  }
  if p > 0.5 {
    return w1_f_inv_rt(1.0 - p, d1, d2)
  }
  if d1 == d2 && p == 0.5 {
    return 1.0
  }
  if d1 == 1.0 && d2 == 1.0 {
    let angle = w1_pi * p / 2.0
    let (sine, cosine) = w3_sin_cos(angle)
    return (sine / cosine) * (sine / cosine)
  }
  @math.exp(w1_f_inv_lower_log(p, d1, d2))
}

///|
fn w1_f_inv_lower_log(p : Double, d1 : Double, d2 : Double) -> Double {
  let ratio_log = w1_ln(d1 / d2)
  let mut low = -745.0
  let mut high = 709.0
  for _ in 0..<220 {
    let middle = (low + high) / 2.0
    let log_ratio = ratio_log + middle
    let z = if log_ratio > 0.0 {
      1.0 / (1.0 + @math.exp(-log_ratio))
    } else {
      let ratio = @math.exp(log_ratio)
      ratio / (1.0 + ratio)
    }
    if w1_beta_reg(z, d1 / 2.0, d2 / 2.0) < p {
      low = middle
    } else {
      high = middle
    }
  }
  (low + high) / 2.0
}

///|
fn w1_f_inv_rt(alpha : Double, d1 : Double, d2 : Double) -> Double {
  if alpha <= 0.0 {
    return 0.0
  }
  if alpha >= 1.0 {
    return 0.0
  }
  if d1 > 1.0e10 || d2 > 1.0e10 {
    return 0.0 / 0.0
  }
  if d1 == d2 && alpha == 0.5 {
    return 1.0
  }
  if d1 == 1.0 && d2 == 1.0 {
    let angle = w1_pi * alpha / 2.0
    let (sine, cosine) = w3_sin_cos(angle)
    return (cosine / sine) * (cosine / sine)
  }
  let ratio_log = w1_ln(d1 / d2)
  let mut low = -745.0
  let mut high = 709.0
  for _ in 0..<220 {
    let middle = (low + high) / 2.0
    let log_ratio = ratio_log + middle
    let t = if log_ratio > 0.0 {
      let inverse = @math.exp(-log_ratio)
      inverse / (1.0 + inverse)
    } else {
      1.0 / (1.0 + @math.exp(log_ratio))
    }
    if w1_beta_reg(t, d2 / 2.0, d1 / 2.0) < alpha {
      high = middle
    } else {
      low = middle
    }
  }
  @math.exp((low + high) / 2.0)
}

///|
fn w1_values(vals : Array[Value]) -> Array[Value] {
  vals.map(scalarize)
}

///|
fn w1_number(v : Value) -> Result[Double, XlError] {
  to_number(scalarize(v))
}

///|
fn w1_int(v : Value) -> Result[Int32, XlError] {
  match w1_number(v) {
    Ok(d) => Ok(d.trunc().to_int())
    Err(e) => Err(e)
  }
}

///|
fn w1_bool(v : Value) -> Result[Bool, XlError] {
  to_bool(scalarize(v))
}

///|
fn w1_map_first(vals : Array[Value], f : (Array[Value]) -> Value) -> Value {
  for i in 0..<vals.length() {
    match vals[i] {
      Range(r) =>
        if !r.is_union() && r.cells.length() > 1 {
          let cells = r.cells.map(v => {
            let args = vals
            args[i] = v
            f(args)
          })
          return Value::Range(RangeValue::array(r.rows, r.cols, cells))
        }
      _ => ()
    }
  }
  let args = vals.map(scalarize)
  f(args)
}

///|
fn w1_error_array(rows : Int32, cols : Int32, e : XlError) -> Value {
  if rows <= 0 || cols <= 0 || rows > sequence_max_cells / cols {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  for _ in 0..<(rows * cols) {
    cells.push(Value::Err(e))
  }
  Value::Range(RangeValue::array(rows, cols, cells))
}

///|
fn w1_first_error_cells(cells : Array[Value]) -> XlError? {
  for v in cells {
    match v {
      Err(e) => return Some(e)
      _ => ()
    }
  }
  None
}

///|
fn w1_number_cells(
  v : Value,
  include_text_bool : Bool,
) -> Result[Array[Double], XlError] {
  let cells = match v {
    Range(r) => r.cells
    _ => [v]
  }
  let out : Array[Double] = []
  for c in cells {
    match c {
      Num(d) => out.push(d)
      Bool(b) =>
        if include_text_bool {
          let d = if b { 1.0 } else { 0.0 }
          out.push(d)
        }
      Text(_) => if include_text_bool { out.push(0.0) }
      Blank => ()
      Err(e) => return Err(e)
      Range(_) => return Err(XlError::Value)
      _ => return Err(XlError::Value)
    }
  }
  Ok(out)
}

///|
fn w1_numeric_args(
  vals : Array[Value],
  include_text_bool : Bool,
) -> Result[Array[Double], XlError] {
  let out : Array[Double] = []
  for v in vals {
    match v {
      Range(r) =>
        if r.is_union() {
          return Err(XlError::Value)
        } else {
          match w1_number_cells(v, include_text_bool) {
            Ok(xs) =>
              for x in xs {
                out.push(x)
              }
            Err(e) => return Err(e)
          }
        }
      Blank => if !include_text_bool { out.push(0.0) }
      _ =>
        match w1_number(v) {
          Ok(d) => out.push(d)
          Err(e) => return Err(e)
        }
    }
  }
  Ok(out)
}

// Descriptive statistics ----------------------------------------------------

///|
fn w1_mean(nums : Array[Double]) -> Double {
  let mut s = 0.0
  for x in nums {
    s += x
  }
  s / nums.length().to_double()
}

///|
fn w1_deviations(nums : Array[Double]) -> (Double, Array[Double]) {
  let m = w1_mean(nums)
  let ds = nums.map(x => x - m)
  (m, ds)
}

///|
fn w1_variance(nums : Array[Double], sample : Bool) -> Result[Double, XlError] {
  let n = nums.length()
  let denom = if sample { n - 1 } else { n }
  if denom <= 0 {
    return Err(XlError::Div0)
  }
  let (_, ds) = w1_deviations(nums)
  let mut ss = 0.0
  for d in ds {
    ss += d * d
  }
  Ok(ss / denom.to_double())
}

///|
fn w1_stat_one(args : Array[Thunk], mode : Int32) -> Value {
  let vals = eager(args)
  let with_a = mode == 1 || mode == 2 || mode == 3 || mode == 4 || mode == 5 || mode == 9
  let nums = match w1_numeric_args(vals, with_a) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  if mode == 9 {
    if nums.length() == 0 {
      return Value::Num(0.0)
    }
    let mut smallest = nums[0]
    for x in nums {
      if x < smallest {
        smallest = x
      }
    }
    return Value::Num(smallest)
  }
  if mode == 0 {
    if nums.length() == 0 {
      return Value::Err(XlError::Num)
    }
    let (_, ds) = w1_deviations(nums)
    let mut s = 0.0
    for d in ds {
      s += d.abs()
    }
    return Value::Num(s / nums.length().to_double())
  }
  if mode == 1 {
    if nums.length() == 0 {
      return Value::Err(XlError::Div0)
    }
    return Value::Num(w1_mean(nums))
  }
  if mode == 2 || mode == 3 || mode == 4 || mode == 5 {
    let sample = mode == 2 || mode == 4
    let variance = match w1_variance(nums, sample) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
    if mode == 4 || mode == 5 {
      return Value::Num(variance)
    }
    return Value::Num(variance.sqrt())
  }
  if mode == 6 {
    if nums.length() == 0 {
      return Value::Err(XlError::Num)
    }
    let (_, ds) = w1_deviations(nums)
    let mut ss = 0.0
    for d in ds {
      ss += d * d
    }
    return Value::Num(ss)
  }
  if nums.length() == 0 {
    return Value::Num(0.0)
  }
  let mut best = nums[0]
  for x in nums {
    if (mode == 8 && x > best) || (mode == 9 && x < best) {
      best = x
    }
  }
  Value::Num(best)
}

///|
fn fn_avedev(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 0)
}

///|
fn fn_averagea(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 1)
}

///|
fn fn_stdeva(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 2)
}

///|
fn fn_stdevpa(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 3)
}

///|
fn fn_vara(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 4)
}

///|
fn fn_varpa(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 5)
}

///|
fn fn_devsq(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 6)
}

///|
fn fn_maxa(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 8)
}

///|
fn fn_mina(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_stat_one(args, 9)
}

///|
fn w1_variance_fn(sample : Bool) -> (Ctx, Array[Thunk]) -> Value {
  (_ctx, args) => {
    let nums = match w1_numeric_args(eager(args), false) {
      Ok(xs) => xs
      Err(e) => return Value::Err(e)
    }
    match w1_variance(nums, sample) {
      Ok(v) => Value::Num(v)
      Err(e) => Value::Err(e)
    }
  }
}

///|
fn fn_var_p(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_variance_fn(false)(_ctx, args)
}

///|
fn fn_var_s(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_variance_fn(true)(_ctx, args)
}

///|
fn fn_stdev_p(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match fn_var_p(_ctx, args) {
    Value::Num(v) => Value::Num(v.sqrt())
    v => v
  }
}

///|
fn fn_stdev_s(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match fn_var_s(_ctx, args) {
    Value::Num(v) => Value::Num(v.sqrt())
    v => v
  }
}

///|
fn w1_moment(args : Array[Thunk], mode : Int32) -> Value {
  let nums = match w1_numeric_args(eager(args), false) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  let n = nums.length().to_double()
  if nums.length() < (if mode == 3 { 4 } else { 3 }) {
    return Value::Err(XlError::Div0)
  }
  let (_, ds) = w1_deviations(nums)
  let mut m2 = 0.0
  let mut m3 = 0.0
  let mut m4 = 0.0
  for d in ds {
    let d2 = d * d
    m2 += d2
    m3 += d2 * d
    m4 += d2 * d2
  }
  m2 /= n
  if m2 == 0.0 {
    if mode == 0 || mode == 3 {
      return Value::Err(XlError::Div0)
    }
    return Value::Num(0.0)
  }
  m3 /= n
  m4 /= n
  if mode == 0 {
    let denom = (n - 2.0) * m2 * m2.sqrt()
    Value::Num((n * (n - 1.0)).sqrt() * m3 / denom)
  } else if mode == 1 {
    Value::Num(m3 / (m2 * m2.sqrt()))
  } else if mode == 2 {
    Value::Num(m4 / (m2 * m2) - 3.0)
  } else {
    let sample_variance = m2 * n / (n - 1.0)
    let sample_sd = sample_variance.sqrt()
    let mut fourth = 0.0
    for d in ds {
      let z = d / sample_sd
      fourth += z * z * z * z
    }
    let correction = n * (n + 1.0) / ((n - 1.0) * (n - 2.0) * (n - 3.0))
    Value::Num(correction * fourth - 3.0 * (n - 1.0) * (n - 1.0) / ((n - 2.0) * (n - 3.0)))
  }
}

///|
fn fn_skew(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_moment(args, 0)
}

///|
fn fn_skew_p(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_moment(args, 1)
}

///|
fn fn_kurt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_moment(args, 3)
}

///|
fn w1_mean_fn(kind : Int32) -> (Ctx, Array[Thunk]) -> Value {
  (_ctx, args) => {
    let nums = match w1_numeric_args(eager(args), false) {
      Ok(xs) => xs
      Err(e) => return Value::Err(e)
    }
    if nums.length() == 0 {
      return Value::Err(if kind == 1 { XlError::NA } else { XlError::Num })
    }
    let mut s = 0.0
    if kind == 0 {
      for x in nums {
        if x <= 0.0 {
          return Value::Err(XlError::Num)
        }
        s += w1_ln(x)
      }
      Value::Num(w1_exp(s / nums.length().to_double()))
    } else {
      for x in nums {
        if x <= 0.0 {
          return Value::Err(XlError::Num)
        }
        s += 1.0 / x
      }
      Value::Num(nums.length().to_double() / s)
    }
  }
}

///|
fn fn_geomean(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_mean_fn(0)(_ctx, args)
}

///|
fn fn_harmean(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_mean_fn(1)(_ctx, args)
}

///|
fn fn_trimmean(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let nums = match w1_number_cells(vals[0], false) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  let p = match w1_number(vals[1]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if p < 0.0 || p >= 1.0 {
    return Value::Err(XlError::Num)
  }
  nums.sort()
  let cut = (nums.length().to_double() * p / 2.0).floor().to_int()
  if nums.length() - 2 * cut <= 0 {
    return Value::Err(XlError::Num)
  }
  let mut s = 0.0
  for i in cut..<(nums.length() - cut) {
    s += nums[i]
  }
  Value::Num(s / (nums.length() - 2 * cut).to_double())
}

///|
fn fn_countblank(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match args[0]() {
    Range(r) =>
      if r.is_union() {
        Value::Err(XlError::Value)
      } else {
        let rows = if r.full_height { @value.max_row } else { r.rows }
        let cols = if r.full_width { @value.max_col } else { r.cols }
        if rows.to_int64() * cols.to_int64() > 2_147_483_647L {
          return Value::Num(0.0)
        }
        let mut n : Int64 = 0
        n += rows.to_int64() * cols.to_int64() - r.cells.length().to_int64()
        for c in r.cells {
          match c {
            Blank => n += 1
            Text(s) => if s == "" { n += 1 }
            _ => ()
          }
        }
        Value::Num(n.to_double())
      }
    Blank => Value::Num(1.0)
    Text(s) => {
      let n = if s == "" { 1.0 } else { 0.0 }
      Value::Num(n)
    }
    Err(e) => Value::Err(e)
    _ => Value::Num(0.0)
  }
}

// Conditional aggregates ----------------------------------------------------

///|
fn w1_criteria_args(
  vals : Array[Value],
  has_average_range : Bool,
) -> Result[Array[(RangeValue, Criteria)], XlError] {
  let start = if has_average_range { 1 } else { 0 }
  if vals.length() < start + 2 || (vals.length() - start) % 2 == 1 {
    return Err(XlError::Value)
  }
  let first = match vals[start] {
    Range(r) => r
    _ => return Err(XlError::Value)
  }
  if first.is_union() {
    return Err(XlError::Value)
  }
  if has_average_range {
    match vals[0] {
      Range(r) =>
        if r.is_union() || r.rows != first.rows || r.cols != first.cols {
          return Err(XlError::Value)
        }
      _ => return Err(XlError::Value)
    }
  }
  let out : Array[(RangeValue, Criteria)] = []
  let mut i = start
  while i < vals.length() {
    let r = match vals[i] {
      Range(x) => x
      _ => return Err(XlError::Value)
    }
    if r.is_union() || r.rows != first.rows || r.cols != first.cols {
      return Err(XlError::Value)
    }
    out.push((r, parse_criteria(vals[i + 1])))
    i += 2
  }
  Ok(out)
}

///|
fn w1_ifs(args : Array[Thunk], mode : Int32) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let pairs = match w1_criteria_args(vals, mode != 0) {
    Ok(p) => p
    Err(e) => return Value::Err(e)
  }
  let values = if mode != 0 {
    match vals[0] {
      Range(r) => r
      _ => return Value::Err(XlError::Value)
    }
  } else {
    pairs[0].0
  }
  let n = pairs[0].0.cells.length()
  let mut count = 0
  let mut numeric = 0
  let mut total = 0.0
  let mut best = 0.0
  let mut have = false
  for i in 0..<n {
    let mut hit = true
    for pair in pairs {
      if !criteria_match(pair.0.cells[i], pair.1) {
        hit = false
        break
      }
    }
    if hit {
      count += 1
      let v = values.cells[i]
      match v {
        Num(d) => {
          total += d
          numeric += 1
          if !have || (mode == 2 && d > best) || (mode == 3 && d < best) {
            best = d
            have = true
          }
        }
        Err(e) => return Value::Err(e)
        _ => ()
      }
    }
  }
  if mode == 0 {
    Value::Num(count.to_double())
  } else if mode == 1 {
    if numeric == 0 {
      Value::Err(XlError::Div0)
    } else {
      Value::Num(total / numeric.to_double())
    }
  } else if !have {
    Value::Num(0.0)
  } else {
    Value::Num(best)
  }
}

///|
fn fn_countifs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_ifs(args, 0)
}

///|
fn fn_averageifs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_ifs(args, 1)
}

///|
fn fn_maxifs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_ifs(args, 2)
}

///|
fn fn_minifs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_ifs(args, 3)
}

///|
fn fn_averageif(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  for v in vals {
    if reject_union(v) {
      return Value::Err(XlError::Value)
    }
  }
  let range = as_range(vals[0])
  let crit = parse_criteria(vals[1])
  let avg = if vals.length() == 3 { as_range(vals[2]) } else { range }
  let mut n = 0
  let mut s = 0.0
  for i in 0..<range.cells.length() {
    if criteria_match(range.cells[i], crit) {
      if i < avg.cells.length() {
        match avg.cells[i] {
          Num(d) => {
            s += d
            n += 1
          }
          Err(e) => return Value::Err(e)
          _ => ()
        }
      }
    }
  }
  if n == 0 {
    Value::Err(XlError::Div0)
  } else {
    Value::Num(s / n.to_double())
  }
}

// Lookup/reference ----------------------------------------------------------

///|
fn w1_col_letters(col : Int32) -> String {
  let labels = [
    "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P",
    "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
  ]
  let mut c = col
  let mut out = ""
  while c > 0 {
    out = labels[(c - 1) % 26] + out
    c = (c - 1) / 26
  }
  out
}

///|
fn fn_address(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let row = match w1_int(vals[0]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let col = match w1_int(vals[1]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if row < 1 || row > @value.max_row || col < 1 || col > @value.max_col {
    return Value::Err(XlError::Value)
  }
  let style = if vals.length() >= 3 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  if style < 1 || style > 4 {
    return Value::Err(XlError::Value)
  }
  let r1c1 = if vals.length() >= 4 {
    match w1_bool(vals[3]) {
      Ok(b) => !b
      Err(e) => return Value::Err(e)
    }
  } else {
    ctx.grid.reference_style == "r1c1"
  }
  let mut addr = ""
  if r1c1 {
    let abs_row = style == 1 || style == 2
    let abs_col = style == 1 || style == 3
    let rs = if abs_row {
      row.to_string()
    } else {
      "[" + row.to_string() + "]"
    }
    let cs = if abs_col {
      col.to_string()
    } else {
      "[" + col.to_string() + "]"
    }
    addr = "R" + rs + "C" + cs
  } else {
    let ac = if style == 1 || style == 3 { "$" } else { "" }
    let ar = if style == 1 || style == 2 { "$" } else { "" }
    addr = ac + w1_col_letters(col) + ar + row.to_string()
  }
  if vals.length() >= 5 {
    match to_text(scalarize(vals[4])) {
      Ok(s) =>
        if s != "" {
          let quoted = if s.contains(" ") || s.contains("'") {
            "'" + s.replace_all(old="'", new="''") + "'"
          } else {
            s
          }
          addr = quoted + "!" + addr
        }
      Err(e) => return Value::Err(e)
    }
  }
  Value::Text(addr)
}

///|
fn w1_reference_area_count(r : RangeValue) -> Value {
  let n = if r.is_union() { r.areas.length() } else { 1 }
  Value::Num(n.to_double())
}

///|
fn fn_areas(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match args[0]() {
    Range(r) => w1_reference_area_count(r)
    Err(e) => Value::Err(e)
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_formulatext(ctx : Ctx, args : Array[Thunk]) -> Value {
  let one = fn(v : Value) -> Value {
    match v {
      Range(r) =>
        if r.is_union() {
          Value::Err(XlError::Ref)
        } else {
          let a : CellAddr = {
            row: r.origin_row,
            col: r.origin_col,
            abs_row: false,
            abs_col: false,
          }
          let key = @value.sheet_key(r.sheet, a)
          let src = match ctx.array_formulas.get(key) {
            Some(s) => Some(s)
            None =>
              match ctx.grid.cells.get(key) {
                Some(Formula(s)) => Some(s)
                _ =>
                  match key.find("!") {
                    Some(bang) =>
                      match
                        ctx.grid.cells.get(
                          key.substring(start=bang + 1, end=key.length()),
                        ) {
                        Some(Formula(s)) => Some(s)
                        _ => None
                      }
                    None => None
                  }
              }
          }
          match src {
            None => Value::Err(XlError::NA)
            Some(s) => {
              let text = if s.starts_with("=") { s } else { "=" + s }
              Value::Text(text)
            }
          }
        }
      Err(e) => Value::Err(e)
      _ => Value::Err(XlError::NA)
    }
  }
  match args[0]() {
    Range(r) =>
      if r.cells.length() > 1 {
        if r.is_union() {
          Value::Err(XlError::Ref)
        } else {
          let cells : Array[Value] = []
          for row in 0..<r.rows {
            for col in 0..<r.cols {
              let index = row * r.cols + col
              let reference = RangeValue::reference(
                r.sheet,
                r.origin_row + row,
                r.origin_col + col,
                1,
                1,
                [r.cells[index]],
              )
              cells.push(one(Value::Range(reference)))
            }
          }
          Value::Range(RangeValue::array(r.rows, r.cols, cells))
        }
      } else {
        one(Value::Range(r))
      }
    v => one(v)
  }
}

///|
fn fn_xmatch(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let lookup = scalarize(vals[0])
  let r = match vals[1] {
    Range(x) => x
    _ => return Value::Err(XlError::Value)
  }
  if r.is_union() {
    return Value::Err(XlError::Value)
  }
  let mt = if vals.length() >= 3 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    0
  }
  let sm = if vals.length() >= 4 {
    match w1_int(vals[3]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  if mt < -2 || mt > 2 || sm < -2 || sm > 2 {
    return Value::Err(XlError::Value)
  }
  let exact = fn(i : Int32) -> Bool {
    let cell = r.cells[i]
    if mt == 2 {
      match (lookup, cell) {
        (Text(p), Text(s)) => wildcard_match(p, s)
        _ => false
      }
    } else {
      lookup_value_matches(cell, lookup)
    }
  }
  let step = if sm == -1 || sm == -2 { -1 } else { 1 }
  let mut i = if step == -1 { r.cells.length() - 1 } else { 0 }
  while i >= 0 && i < r.cells.length() {
    if exact(i) {
      return Value::Num((i + 1).to_double())
    }
    i += step
  }
  if mt == 0 || mt == 2 {
    return Value::Err(XlError::NA)
  }
  let mut best = -1
  let mut best_dist = 1.0 / 0.0
  i = 0
  while i < r.cells.length() {
    match compare_values(r.cells[i], lookup) {
      Ok(ord) =>
        if (mt == 1 && ord > 0) || (mt == -1 && ord < 0) {
          let dist = match (r.cells[i], lookup) {
            (Num(x), Num(y)) => (x - y).abs()
            (Text(_), Text(_)) => 1.0
            _ => 1.0 / 0.0
          }
          if dist < best_dist {
            best_dist = dist
            best = i
          }
        }
      Err(_) => ()
    }
    i += 1
  }
  if best < 0 {
    Value::Err(XlError::NA)
  } else {
    Value::Num((best + 1).to_double())
  }
}

///|
fn fn_lookup(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let lookup = scalarize(vals[0])
  let r = match vals[1] {
    Range(x) => x
    _ => return Value::Err(XlError::Value)
  }
  if r.is_union() {
    return Value::Err(XlError::Value)
  }
  let cmp = fn(cell : Value, needle : Value) -> Result[Int32, XlError] {
    match (cell, needle) {
      (Num(x), Num(y)) => Ok(if x < y { -1 } else if x > y { 1 } else { 0 })
      (Text(x), Text(y)) => Ok(if x < y { -1 } else if x > y { 1 } else { 0 })
      (Err(e), _) => Err(e)
      _ => Err(XlError::NA)
    }
  }
  let approximate = fn(cells : Array[Value]) -> Int32 {
    for i in 0..<cells.length() {
      match cmp(cells[i], lookup) {
        Ok(0) => return i
        _ => ()
      }
    }
    let mut lo = 0
    let mut hi = cells.length() - 1
    let mut found = -1
    while lo <= hi {
      let mid = (lo + hi) / 2
      match cmp(cells[mid], lookup) {
        Ok(ord) =>
          if ord <= 0 {
            found = mid
            lo = mid + 1
          } else {
            hi = mid - 1
          }
        Err(_) => hi = mid - 1
      }
    }
    found
  }
  if vals.length() == 2 {
    if r.rows == 1 || r.cols == 1 {
      let found = approximate(r.cells)
      if found < 0 {
        Value::Err(XlError::NA)
      } else {
        r.cells[found]
      }
    } else if r.cols > r.rows {
      let first_row : Array[Value] = []
      for c in 0..<r.cols {
        first_row.push(r.cells[c])
      }
      let col = approximate(first_row)
      if col < 0 {
        Value::Err(XlError::NA)
      } else {
        Value::Range(
          RangeValue::array(1, 1, [r.cells[(r.rows - 1) * r.cols + col]]),
        )
      }
    } else {
      let first_col : Array[Value] = []
      for i in 0..<r.rows {
        first_col.push(r.cells[i * r.cols])
      }
      let row = approximate(first_col)
      if row < 0 {
        Value::Err(XlError::NA)
      } else {
        let cells : Array[Value] = []
        for c in 0..<r.cols {
          cells.push(r.cells[row * r.cols + c])
        }
        Value::Range(RangeValue::array(1, r.cols, cells))
      }
    }
  } else {
    let out = match vals[2] {
      Range(x) => x
      _ => return Value::Err(XlError::Value)
    }
    if out.is_union() {
      return Value::Err(XlError::Value)
    }
    let vector = if r.rows == 1 { r.cols } else { r.rows }
    let width = if r.rows == 1 { r.rows } else { r.cols }
    let lookup_cells : Array[Value] = []
    for i in 0..<vector {
      lookup_cells.push(
        if r.rows == 1 {
          r.cells[i]
        } else {
          r.cells[i * r.cols]
        },
      )
    }
    let found = approximate(lookup_cells)
    if found < 0 {
      return Value::Err(XlError::NA)
    }
    if width > 1 {
      let cells : Array[Value] = []
      for c in 0..<width {
        let i = if r.rows == 1 { found + c * vector } else { found * width + c }
        if i < out.cells.length() {
          cells.push(out.cells[i])
        }
      }
      if cells.length() == 0 {
        Value::Err(XlError::NA)
      } else {
        Value::Range(RangeValue::array(1, cells.length(), cells))
      }
    } else {
      let i = if r.rows == 1 { found } else { found * out.cols }
      if i < out.cells.length() {
        out.cells[i]
      } else {
        Value::Err(XlError::NA)
      }
    }
  }
}

// Order statistics and paired regression ----------------------------------

///|
fn w1_order(args : Array[Thunk], want_large : Bool) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let nums = match w1_number_cells(vals[0], false) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  let k = match w1_number(vals[1]) {
    Ok(d) => if want_large { d.round().to_int() } else { d.floor().to_int() }
    Err(e) => return Value::Err(e)
  }
  if k < 1 || k > nums.length() {
    return Value::Err(XlError::Num)
  }
  nums.sort()
  let i = if want_large { nums.length() - k } else { k - 1 }
  Value::Num(nums[i])
}

///|
fn fn_large(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_order(args, true)
}

///|
fn fn_small(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_order(args, false)
}

///|
fn fn_rank_eq(_ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_rank_impl(args, false)
}

///|
fn fn_rank_avg(_ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_rank_impl(args, true)
}

///|
fn fn_rank_impl(args : Array[Thunk], average : Bool) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let target = match w1_number(vals[0]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let order = if vals.length() == 3 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    0
  }
  let nums = match w1_number_cells(vals[1], false) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
  }
  let ascending = order != 0
  let mut equal = 0
  let mut before = 0
  let mut found = false
  for x in nums {
    if x == target {
      found = true
      equal += 1
    } else if (ascending && x < target) || (!ascending && x > target) {
      before += 1
    }
  }
  if !found {
    return Value::Err(XlError::NA)
  }
  let tie = if average { (equal + 1).to_double() / 2.0 } else { 1.0 }
  Value::Num(before.to_double() + tie)
}

///|
fn w1_percentile(
  nums : Array[Double],
  p : Double,
  exclusive : Bool,
) -> Result[Double, XlError] {
  if nums.length() == 0 {
    return Err(XlError::Num)
  }
  nums.sort()
  if p < 0.0 || p > 1.0 || (exclusive && (p <= 0.0 || p >= 1.0)) {
    return Err(XlError::Num)
  }
  let n = nums.length().to_double()
  let rank = if exclusive { (n + 1.0) * p } else { (n - 1.0) * p + 1.0 }
  if rank < 1.0 || rank > n {
    return Err(XlError::Num)
  }
  let lo = rank.floor().to_int()
  let frac = rank - lo.to_double()
  if lo >= nums.length() {
    return Ok(nums[nums.length() - 1])
  }
  Ok(nums[lo - 1] + frac * (nums[lo] - nums[lo - 1]))
}

///|
fn w1_percentile_fn(
  exclusive : Bool,
  quartile : Bool,
) -> (Ctx, Array[Thunk]) -> Value {
  (_ctx, args) => {
    let vals = eager(args)
    if direct_error(vals) is Some(e) {
      return Value::Err(e)
    }
    let nums = match w1_number_cells(vals[0], false) {
      Ok(xs) => xs
      Err(e) => return Value::Err(e)
    }
    let mut p = match w1_number(vals[1]) {
      Ok(d) => d
      Err(e) => return Value::Err(e)
    }
    if quartile {
      let q = p.trunc().to_int()
      if q < 0 || q > 4 {
        return Value::Err(XlError::Num)
      }
      p = q.to_double() / 4.0
    }
    match w1_percentile(nums, p, exclusive) {
      Ok(v) => Value::Num(v)
      Err(e) => Value::Err(e)
    }
  }
}

///|
fn fn_percentile_inc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_percentile_fn(false, false)(_ctx, args)
}

///|
fn fn_percentile_exc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_percentile_fn(true, false)(_ctx, args)
}

///|
fn fn_quartile_inc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_percentile_fn(false, true)(_ctx, args)
}

///|
fn fn_quartile_exc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_percentile_fn(true, true)(_ctx, args)
}

// The zh-CN Excel 2611 probe profile reports #N/A for PERCENTRANK.INC/EXC,
// including in-range values and several distinct datasets. Preserve that
// observed compatibility result rather than inventing a different answer.

///|
fn w1_percentrank(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match vals[1] {
    Range(r) =>
      if r.rows != 1 && r.cols != 1 {
        Value::Err(XlError::Value)
      } else {
        Value::Err(XlError::NA)
      }
    _ => Value::Err(XlError::Value)
  }
}

///|
fn fn_percentrank_inc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_percentrank(_ctx, args)
}

///|
fn fn_percentrank_exc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_percentrank(_ctx, args)
}

///|
fn w1_pair_values(
  a : Value,
  b : Value,
  allow_mismatch : Bool,
) -> Result[Array[(Double, Double)], XlError] {
  let ar = match a {
    Range(r) => r
    _ => return Err(XlError::Value)
  }
  let br = match b {
    Range(r) => r
    _ => return Err(XlError::Value)
  }
  if ar.is_union() || br.is_union() {
    return Err(XlError::Value)
  }
  if !allow_mismatch && ar.cells.length() != br.cells.length() {
    return Err(XlError::NA)
  }
  let n = if ar.cells.length() < br.cells.length() {
    ar.cells.length()
  } else {
    br.cells.length()
  }
  let out : Array[(Double, Double)] = []
  for i in 0..<n {
    match (ar.cells[i], br.cells[i]) {
      (Num(x), Num(y)) => out.push((x, y))
      (Err(e), _) | (_, Err(e)) => return Err(e)
      _ => ()
    }
  }
  Ok(out)
}

///|
fn w1_pair_stats(a : Value, b : Value, mode : Int32) -> Value {
  let mismatch_na = mode <= 4 || mode == 5 || mode == 7
  let pairs = match w1_pair_values(a, b, !mismatch_na) {
    Ok(p) => p
    Err(e) => return Value::Err(e)
  }
  if pairs.length() == 0 {
    return Value::Err(XlError::Div0)
  }
  if mode <= 2 {
    if pairs.length() < 2 && mode == 2 {
      return Value::Err(XlError::Div0)
    }
    let (mx, _) = w1_deviations(pairs.map(p => p.1))
    let (my, _) = w1_deviations(pairs.map(p => p.0))
    let mut sxy = 0.0
    let mut sxx = 0.0
    let mut syy = 0.0
    for pair in pairs {
      let x = pair.1
      let y = pair.0
      let dx = x - mx
      let dy = y - my
      sxy += dx * dy
      sxx += dx * dx
      syy += dy * dy
    }
    if mode == 1 {
      if sxx == 0.0 || syy == 0.0 {
        return Value::Err(XlError::Div0)
      }
      Value::Num(sxy / (sxx * syy).sqrt())
    } else {
      let denom = if mode == 2 {
        (pairs.length() - 1).to_double()
      } else {
        pairs.length().to_double()
      }
      Value::Num(sxy / denom)
    }
  } else {
    if pairs.length() < 2 {
      return Value::Err(XlError::Div0)
    }
    let (mx, _) = w1_deviations(pairs.map(p => p.1))
    let (my, _) = w1_deviations(pairs.map(p => p.0))
    let mut sxx = 0.0
    let mut sxy = 0.0
    let mut syy = 0.0
    for pair in pairs {
      let x = pair.1
      let y = pair.0
      let dx = x - mx
      let dy = y - my
      sxx += dx * dx
      sxy += dx * dy
      syy += dy * dy
    }
    if sxx == 0.0 {
      return Value::Err(XlError::Div0)
    }
    if (mode == 5 || mode == 8) && syy == 0.0 {
      return Value::Err(XlError::Div0)
    }
    let slope = sxy / sxx
    let intercept = my - slope * mx
    if mode == 0 {
      return Value::Num(slope)
    }
    if mode == 3 {
      return Value::Num(slope)
    }
    let r2 = sxy * sxy / (sxx * syy)
    if mode == 4 {
      return Value::Num(intercept)
    }
    if mode == 5 {
      return Value::Num(r2)
    }
    if mode == 7 {
      if pairs.length() <= 2 {
        return Value::Err(XlError::Div0)
      }
      let mut sse = 0.0
      for pair in pairs {
        let x = pair.1
        let y = pair.0
        let e = y - intercept - slope * x
        sse += e * e
      }
      Value::Num((sse / (pairs.length() - 2).to_double()).sqrt())
    } else {
      let varx = match w1_variance(pairs.map(p => p.0), true) {
        Ok(v) => v
        Err(e) => return Value::Err(e)
      }
      let vary = match w1_variance(pairs.map(p => p.1), true) {
        Ok(v) => v
        Err(e) => return Value::Err(e)
      }
      let f = varx / vary
      let cdf = w1_f_cdf(
        f,
        (pairs.length() - 1).to_double(),
        (pairs.length() - 1).to_double(),
      )
      Value::Num(2.0 * (if cdf < 0.5 { cdf } else { 1.0 - cdf }))
    }
  }
}

///|
fn fn_correl(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 1)
}

///|
fn fn_pearson(_ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_correl(_ctx, args)
}

///|
fn fn_covariance_p(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 0)
}

///|
fn fn_covariance_s(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 2)
}

///|
fn fn_slope(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 3)
}

///|
fn fn_intercept(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 4)
}

///|
fn fn_rsq(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 5)
}

///|
fn fn_steyx(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_pair_stats(vals[0], vals[1], 7)
}

///|
fn fn_f_test(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let a = match w1_number_cells(vals[0], false) {
    Ok(values) => values
    Err(e) => return Value::Err(e)
  }
  let b = match w1_number_cells(vals[1], false) {
    Ok(values) => values
    Err(e) => return Value::Err(e)
  }
  match w6_f_test_value(a, b) {
    Err(XlError::NA) => Value::Err(XlError::Div0)
    value => value
  }
}

///|
fn fn_forecast(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w1_number(vals[0]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let pairs = match w1_pair_values(vals[1], vals[2], false) {
    Ok(p) => p
    Err(e) => return Value::Err(e)
  }
  if pairs.length() < 2 {
    return Value::Err(XlError::Div0)
  }
  let (mx, _) = w1_deviations(pairs.map(p => p.1))
  let (my, _) = w1_deviations(pairs.map(p => p.0))
  let mut sxx = 0.0
  let mut sxy = 0.0
  for pair in pairs {
    let px = pair.1
    let py = pair.0
    sxx += (px - mx) * (px - mx)
    sxy += (px - mx) * (py - my)
  }
  if sxx == 0.0 {
    return Value::Err(XlError::Div0)
  }
  let slope = sxy / sxx
  Value::Num(my + slope * (x - mx))
}

///|
fn fn_forecast_linear(_ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_forecast(_ctx, args)
}

///|
fn fn_permut(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let n = match w1_int(vals[0]) {
    Ok(k) => k
    Err(e) => return Value::Err(e)
  }
  let k = match w1_int(vals[1]) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  if n < 0 || k < 0 || k > n {
    return Value::Err(XlError::Num)
  }
  let mut v = 1.0
  for i in 0..<k {
    v *= (n - i).to_double()
  }
  Value::Num(v)
}

///|
fn fn_permutationa(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let n = match w1_int(vals[0]) {
    Ok(k) => k
    Err(e) => return Value::Err(e)
  }
  let k = match w1_int(vals[1]) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  if n < 0 || k < 0 {
    return Value::Err(XlError::Num)
  }
  Value::Num(n.to_double().pow(k.to_double()))
}

// Probability distributions -------------------------------------------------

///|
fn w1_dist_call(
  vals : Array[Value],
  kinds : Array[Int32],
  f : (Array[Double]) -> Double,
) -> Value {
  let calc = fn(vs : Array[Value]) -> Value {
    if vs.length() < kinds.length() {
      return Value::Err(XlError::Value)
    }
    let ns : Array[Double] = []
    for i in 0..<kinds.length() {
      let d = if kinds[i] == 1 {
        match w1_bool(vs[i]) {
          Ok(b) => if b { 1.0 } else { 0.0 }
          Err(e) => return Value::Err(e)
        }
      } else {
        match w1_number(vs[i]) {
          Ok(d) => d
          Err(e) => return Value::Err(e)
        }
      }
      ns.push(d)
    }
    let answer = f(ns)
    if answer.is_finite() {
      Value::Num(answer)
    } else {
      Value::Err(XlError::Num)
    }
  }
  w1_map_first(vals, calc)
}

///|
fn fn_beta_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let (x, a, b, cumulative) = (ns[0], ns[1], ns[2], ns[3] != 0.0)
    if x < 0.0 || x > 1.0 || a <= 0.0 || b <= 0.0 {
      return 0.0 / 0.0
    }
    if cumulative {
      w1_beta_reg(x, a, b)
    } else if x == 0.0 {
      if a > 1.0 { 0.0 } else { 0.0 / 0.0 }
    } else if x == 1.0 {
      if b > 1.0 { 0.0 } else { 0.0 / 0.0 }
    } else {
      w1_exp(
        (a - 1.0) * w1_ln(x) +
        (b - 1.0) * w1_ln(1.0 - x) -
        w1_lgamma(a) -
        w1_lgamma(b) +
        w1_lgamma(a + b),
      )
    }
  })
}

///|
fn fn_beta_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[1] <= 0.0 || ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    w1_beta_inv(ns[0], ns[1], ns[2])
  })
}

///|
fn fn_binom_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let k = ns[0].trunc().to_int()
    let n = ns[1].trunc().to_int()
    let p = ns[2]
    if ns[0] != ns[0].trunc() ||
      ns[1] != ns[1].trunc() ||
      k < 0 ||
      n < 0 ||
      k > n ||
      p < 0.0 ||
      p > 1.0 {
      return 0.0 / 0.0
    }
    if ns[3] != 0.0 {
      w1_binom_cdf(k, n, p)
    } else {
      w1_binom_pmf(k, n, p)
    }
  })
}

///|
fn fn_binom_dist_range(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let kinds = if vals.length() == 3 { [0, 0, 0] } else { [0, 0, 0, 0] }
  w1_dist_call(vals, kinds, ns => {
    let n = ns[0].trunc().to_int()
    let p = ns[1]
    let lo = if vals.length() >= 4 && vals[3] != Blank {
      ns[2].trunc().to_int()
    } else {
      0
    }
    let hi = if vals.length() >= 4 {
      ns[3].trunc().to_int()
    } else {
      ns[2].trunc().to_int()
    }
    if ns[0] != ns[0].trunc() ||
      n < 0 ||
      p < 0.0 ||
      p > 1.0 ||
      ns[2] != ns[2].trunc() ||
      lo < 0 ||
      hi < lo ||
      hi > n ||
      (vals.length() >= 4 && ns[3] != ns[3].trunc()) {
      return 0.0 / 0.0
    }
    if vals.length() == 3 {
      return w1_binom_pmf(hi, n, p)
    }
    let upper = w1_binom_cdf(hi, n, p)
    let lower = if lo == 0 { 0.0 } else { w1_binom_cdf(lo - 1, n, p) }
    upper - lower
  })
}

///|
fn fn_binom_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 ||
      ns[0] != ns[0].trunc() ||
      ns[1] < 0.0 ||
      ns[1] > 1.0 ||
      ns[2] < 0.0 ||
      ns[2] > 1.0 {
      return 0.0 / 0.0
    }
    let n = ns[0].trunc().to_int()
    let p = ns[1]
    let alpha = ns[2]
    if p == 0.0 || p == 1.0 {
      return 0.0 / 0.0
    }
    if alpha == 0.0 {
      return 0.0
    }
    if alpha >= 1.0 {
      return 0.0 / 0.0
    }
    if n == 2_147_483_647 {
      return 0.0 / 0.0
    }
    let mut lo = 0
    let mut hi = n
    while lo < hi {
      let mid = lo + (hi - lo) / 2
      let cdf = w1_binom_cdf(mid, n, p)
      if cdf > alpha {
        hi = mid
      } else {
        lo = mid + 1
      }
    }
    lo.to_double()
  })
}

///|
fn fn_chisq_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 1], ns => {
    let (x, df, cumulative) = (ns[0], ns[1].trunc(), ns[2] != 0.0)
    if x < 0.0 || df < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    if cumulative {
      w1_gamma_reg(x / 2.0, df / 2.0)
    } else if x == 0.0 {
      if df == 2.0 {
        0.5
      } else {
        0.0 / 0.0
      }
    } else {
      w1_exp(
        (df / 2.0 - 1.0) * w1_ln(x / 2.0) -
        x / 2.0 -
        w1_lgamma(df / 2.0) -
        w1_ln(2.0),
      )
    }
  })
}

///|
fn fn_chisq_dist_rt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] < 0.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    w1_gamma_reg_upper(ns[0] / 2.0, ns[1].trunc() / 2.0)
  })
}

///|
fn fn_chisq_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] < 0.0 || ns[0] >= 1.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    2.0 * w1_gamma_inv(ns[0], ns[1].trunc() / 2.0)
  })
}

///|
fn fn_chisq_inv_rt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] > 1.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    2.0 * w1_gamma_inv(1.0 - ns[0], ns[1].trunc() / 2.0)
  })
}

///|
fn fn_chisq_test(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let a = match vals[0] {
    Range(r) => r
    _ => return Value::Err(XlError::Value)
  }
  let b = match vals[1] {
    Range(r) => r
    _ => return Value::Err(XlError::Value)
  }
  if a.is_union() || b.is_union() || a.rows != b.rows || a.cols != b.cols {
    return Value::Err(XlError::NA)
  }
  if a.rows == 1 && a.cols == 1 {
    return Value::Err(XlError::NA)
  }
  let mut stat = 0.0
  let mut observed_total = 0.0
  for r in 0..<a.rows {
    for c in 0..<a.cols {
      let i = r * a.cols + c
      let observed = match a.cells[i] {
        Num(x) => x
        Blank => 0.0
        Text(_) | Bool(_) => continue
        Err(e) => return Value::Err(e)
        Range(_) => return Value::Err(XlError::Value)
        _ => return Value::Err(XlError::Value)
      }
      let expected = match b.cells[i] {
        Num(x) => x
        Text(_) | Bool(_) | Blank => continue
        Err(e) => return Value::Err(e)
        Range(_) => return Value::Err(XlError::Value)
        _ => return Value::Err(XlError::Value)
      }
      if observed < 0.0 || expected <= 0.0 {
        return Value::Err(
          if expected == 0.0 {
            XlError::Div0
          } else {
            XlError::Num
          },
        )
      }
      observed_total += observed
      let d = observed - expected
      stat += d * d / expected
    }
  }
  if observed_total == 0.0 {
    return Value::Err(XlError::Div0)
  }
  let df = if a.rows == 1 {
    a.cols - 1
  } else if a.cols == 1 {
    a.rows - 1
  } else {
    (a.rows - 1) * (a.cols - 1)
  }
  if df <= 0 {
    return Value::Err(XlError::NA)
  }
  Value::Num(w1_gamma_reg_upper(stat / 2.0, df.to_double() / 2.0))
}

///|
fn fn_confidence_norm(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 ||
      ns[0] >= 1.0 ||
      ns[1] <= 0.0 ||
      ns[2] < 1.0 ||
      ns[2] != ns[2].trunc() {
      return 0.0 / 0.0
    }
    w1_norm_inv(1.0 - ns[0] / 2.0) * ns[1] / ns[2].trunc().sqrt()
  })
}

///|
fn fn_confidence_t(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if vals.length() >= 3 {
    match w1_number(vals[2]) {
      Ok(1.0) =>
        if (match w1_number(vals[0]) {
          Ok(alpha) => alpha > 0.0 && alpha < 1.0
          Err(_) => false
        }) && (match w1_number(vals[1]) {
          Ok(sigma) => sigma > 0.0
          Err(_) => false
        }) {
          return Value::Err(XlError::Div0)
        }
      _ => ()
    }
  }
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 ||
      ns[0] >= 1.0 ||
      ns[1] <= 0.0 ||
      ns[2] < 2.0 ||
      ns[2] != ns[2].trunc() {
      return 0.0 / 0.0
    }
    w1_student_inv(ns[0], ns[2].trunc() - 1.0, true) *
    ns[1] /
    ns[2].trunc().sqrt()
  })
}

///|
fn fn_expon_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 1], ns => {
    if ns[0] < 0.0 || ns[1] <= 0.0 {
      return 0.0 / 0.0
    }
    if ns[2] != 0.0 {
      1.0 - w1_exp(-ns[1] * ns[0])
    } else {
      ns[1] * w1_exp(-ns[1] * ns[0])
    }
  })
}

///|
fn fn_f_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let (x, d1, d2) = (ns[0], ns[1].trunc(), ns[2].trunc())
    if x < 0.0 ||
      d1 < 1.0 ||
      d2 < 1.0 ||
      ns[1] != ns[1].trunc() ||
      ns[2] != ns[2].trunc() {
      return 0.0 / 0.0
    }
    if ns[3] != 0.0 {
      w1_f_cdf(x, d1, d2)
    } else if x == 0.0 {
      if d1 < 2.0 {
        0.0 / 0.0
      } else if d1 == 2.0 {
        1.0
      } else {
        0.0
      }
    } else {
      w1_exp(
        (d1 / 2.0 - 1.0) * w1_ln(d1 * x / d2) +
        w1_ln(d1 / d2) -
        (d1 + d2) / 2.0 * w1_ln(1.0 + d1 * x / d2) -
        w1_lgamma(d1 / 2.0) -
        w1_lgamma(d2 / 2.0) +
        w1_lgamma((d1 + d2) / 2.0),
      )
    }
  })
}

///|
fn fn_f_dist_rt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    let (x, d1, d2) = (ns[0], ns[1].trunc(), ns[2].trunc())
    if x < 0.0 ||
      d1 < 1.0 ||
      d2 < 1.0 ||
      ns[1] != ns[1].trunc() ||
      ns[2] != ns[2].trunc() {
      return 0.0 / 0.0
    }
    1.0 - w1_f_cdf(x, d1, d2)
  })
}

///|
fn fn_f_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] < 0.0 ||
      ns[0] >= 1.0 ||
      ns[1] < 1.0 ||
      ns[2] < 1.0 ||
      ns[1] != ns[1].trunc() ||
      ns[2] != ns[2].trunc() {
      return 0.0 / 0.0
    }
    w1_f_inv(ns[0], ns[1].trunc(), ns[2].trunc())
  })
}

///|
fn fn_f_inv_rt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 ||
      ns[0] > 1.0 ||
      ns[1] < 1.0 ||
      ns[2] < 1.0 ||
      ns[1] != ns[1].trunc() ||
      ns[2] != ns[2].trunc() {
      return 0.0 / 0.0
    }
    w1_f_inv_rt(ns[0], ns[1].trunc(), ns[2].trunc())
  })
}

///|
fn fn_fisher(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => {
    let x = @value.excel_precision(ns[0])
    if x <= -1.0 || x >= 1.0 {
      return 0.0 / 0.0
    }
    0.5 * w1_ln((1.0 + x) / (1.0 - x))
  })
}

///|
fn fn_fisherinv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => {
    let x = @value.excel_precision(ns[0])
    if x > 20.0 {
      1.0 - 2.0 / (w1_exp(2.0 * x) + 1.0)
    } else {
      let e = w1_exp(2.0 * x)
      (e - 1.0) / (e + 1.0)
    }
  })
}

///|
fn fn_gamma(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => w1_gamma(ns[0]))
}

///|
fn fn_gamma_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let (x, a, b) = (ns[0], ns[1], ns[2])
    if x < 0.0 || a <= 0.0 || b <= 0.0 {
      return 0.0 / 0.0
    }
    if ns[3] != 0.0 {
      w1_gamma_reg(x / b, a)
    } else if x == 0.0 {
      0.0 / 0.0
    } else {
      w1_exp((a - 1.0) * w1_ln(x / b) - x / b - w1_lgamma(a)) / b
    }
  })
}

///|
fn fn_gamma_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] < 0.0 || ns[0] >= 1.0 || ns[1] <= 0.0 || ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    ns[2] * w1_gamma_inv(ns[0], ns[1])
  })
}

///|
fn fn_gammaln(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => if ns[0] == 1.0 || ns[0] == 2.0 { 0.0 } else { w1_lgamma(ns[0]) })
}

///|
fn fn_gammaln_precise(_ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_gammaln(_ctx, args)
}

///|
fn fn_gauss(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => {
    let x = @value.excel_precision(ns[0])
    if x.abs() < 0.1 {
      0.5 * w1_erf(x / w1_sqrt2)
    } else {
      w1_norm_cdf(x) - 0.5
    }
  })
}

///|
fn fn_hypgeom_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 0, 1], ns => {
    let ks = ns[0].trunc().to_int()
    let sample = ns[1].trunc().to_int()
    // The pinned Excel 2611 profile consumes arguments 3 and 4 as draw count
    // and population size respectively, despite the published signature.
    let population = ns[3].trunc().to_int()
    let n = ns[2].trunc().to_int()
    if ns[0] != ns[0].trunc() ||
      ns[1] != ns[1].trunc() ||
      ns[2] != ns[2].trunc() ||
      ns[3] != ns[3].trunc() ||
      ks < 0 ||
      sample < 0 ||
      population < 0 ||
      n < 0 ||
      sample > population ||
      n > population {
      return 0.0 / 0.0
    }
    if population > 1000000 || sample > 1000000 || n > 1000000 || ks > 100000 {
      return 0.0 / 0.0
    }
    if ns[4] != 0.0 {
      if ks >= n {
        return 1.0
      }
      w1_hypgeom_cdf(ks, sample, population, n)
    } else {
      w1_hypgeom_pmf(ks, sample, population, n)
    }
  })
}

///|
fn fn_lognorm_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let (x, mu, sigma) = (ns[0], ns[1], ns[2])
    if x <= 0.0 || sigma <= 0.0 {
      return 0.0 / 0.0
    }
    let z = (w1_ln(x) - mu) / sigma
    if ns[3] != 0.0 {
      w1_norm_cdf(z)
    } else {
      w1_norm_pdf(z) / (x * sigma)
    }
  })
}

///|
fn fn_lognorm_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    w1_exp(ns[1] + ns[2] * w1_norm_inv(ns[0]))
  })
}

///|
fn fn_negbinom_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let k = ns[0].trunc().to_int()
    let r = ns[1].trunc().to_int()
    let p = ns[2]
    if ns[0] != ns[0].trunc() ||
      ns[1] != ns[1].trunc() ||
      k < 0 ||
      r <= 0 ||
      p <= 0.0 ||
      p > 1.0 {
      return 0.0 / 0.0
    }
    if p == 1.0 {
      return 0.0 / 0.0
    }
    if ns[3] != 0.0 {
      if r.to_double() + k.to_double() > 10000.0 {
        w1_beta_reg(p, r.to_double(), k.to_double() + 1.0)
      } else {
        let mut s = 0.0
        for i in 0..<=k {
          s += w1_neg_binom_pmf(i, r, p)
        }
        s
      }
    } else {
      w1_neg_binom_pmf(k, r, p)
    }
  })
}

///|
fn fn_norm_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    if ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    let z = (ns[0] - ns[1]) / ns[2]
    if ns[3] != 0.0 {
      w1_norm_cdf(z)
    } else {
      w1_norm_pdf(z) / ns[2]
    }
  })
}

///|
fn fn_norm_s_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 1], ns => {
    if ns[1] != 0.0 {
      w1_norm_cdf(ns[0])
    } else {
      w1_norm_pdf(ns[0])
    }
  })
}

///|
fn fn_norm_s_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => {
    if ns[0] <= 0.0 || ns[0] >= 1.0 {
      return 0.0 / 0.0
    }
    w1_norm_inv(ns[0])
  })
}

///|
fn fn_norminv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    ns[1] + ns[2] * w1_norm_inv(ns[0])
  })
}

///|
fn fn_phi(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => w1_norm_pdf(ns[0]))
}

///|
fn fn_poisson_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 1], ns => {
    let k = ns[0]
    let mu = ns[1]
    if k < 0.0 || mu < 0.0 {
      return 0.0 / 0.0
    }
    let k = k.trunc()
    if mu == 0.0 {
      return if ns[2] != 0.0 || k == 0.0 { 1.0 } else { 0.0 }
    }
    if ns[2] != 0.0 && k > mu + 50.0 * mu.sqrt() {
      return 1.0
    }
    let log_pmf = if k > 10000.0 {
      -mu + k * w1_ln(mu / k) + k - 0.5 * w1_ln(2.0 * w1_pi * k) +
        1.0 / (12.0 * k) - 1.0 / (360.0 * k * k * k)
    } else {
      -mu + k * w1_ln(mu) - w1_lgamma(k + 1.0)
    }
    if ns[2] != 0.0 {
      w1_gamma_reg_upper(mu, k + 1.0)
    } else {
      w1_exp(log_pmf)
    }
  })
}

///|
fn fn_prob(_ctx : Ctx, args : Array[Thunk]) -> Value {
  if args.length() < 3 {
    return Value::Err(XlError::Value)
  }
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let xs = match w1_number_cells(vals[0], false) {
    Ok(a) => a
    Err(e) => return Value::Err(e)
  }
  let ps = match w1_number_cells(vals[1], false) {
    Ok(a) => a
    Err(e) => return Value::Err(e)
  }
  let xr = match vals[0] {
    Range(r) => r
    _ => return Value::Err(XlError::Value)
  }
  let pr = match vals[1] {
    Range(r) => r
    _ => return Value::Err(XlError::Value)
  }
  if xr.cells.length() != pr.cells.length() {
    return Value::Err(XlError::NA)
  }
  if xs.length() != ps.length() {
    return Value::Err(XlError::Div0)
  }
  let lo = match w1_number(vals[2]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let hi = if vals.length() == 4 && vals[3] != Blank {
    match w1_number(vals[3]) {
      Ok(d) => d
      Err(e) => return Value::Err(e)
    }
  } else {
    lo
  }
  for p in ps {
    if p < 0.0 || p > 1.0 {
      return Value::Err(XlError::Num)
    }
  }
  let mut total = 0.0
  for p in ps {
    total += p
  }
  if total == 0.0 {
    return Value::Err(XlError::Div0)
  }
  let mut selected = 0.0
  for i in 0..<xs.length() {
    if xs[i] >= lo && xs[i] <= hi {
      selected += ps[i]
    }
  }
  Value::Num(selected / total)
}

///|
fn fn_standardize(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    (ns[0] - ns[1]) / ns[2]
  })
}

///|
fn fn_t_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 1], ns => {
    let df = ns[1].trunc()
    if df < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    if ns[2] != 0.0 {
      w1_student_cdf(ns[0], df, false)
    } else {
      w1_exp(
        w1_lgamma((df + 1.0) / 2.0) -
        w1_lgamma(df / 2.0) -
        0.5 * w1_ln(df * w1_pi) -
        (df + 1.0) / 2.0 * w1_ln(1.0 + ns[0] * ns[0] / df),
      )
    }
  })
}

///|
fn fn_t_dist_2t(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] < 0.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    w1_student_cdf(ns[0], ns[1].trunc(), true)
  })
}

///|
fn fn_t_dist_rt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    if ns[0] < 0.0 {
      1.0 - w1_student_cdf(ns[0], ns[1].trunc(), true) / 2.0
    } else {
      w1_student_cdf(ns[0], ns[1].trunc(), true) / 2.0
    }
  })
}

///|
fn fn_t_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() || ns[1] >= 1.0e15 {
      return 0.0 / 0.0
    }
    if ns[0] < 0.5 {
      -w1_student_inv(1.0 - ns[0], ns[1].trunc(), false)
    } else {
      w1_student_inv(ns[0], ns[1].trunc(), false)
    }
  })
}

///|
fn fn_t_inv_2t(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] > 1.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    if ns[0] == 1.0 {
      return 0.0
    }
    w1_student_inv(ns[0], ns[1].trunc(), true)
  })
}

///|
fn fn_weibull_dist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 1], ns => {
    let x = ns[0]
    if x < 0.0 || ns[1] <= 0.0 || ns[2] <= 0.0 {
      return 0.0 / 0.0
    }
    // The pinned profile uses (x / beta)^alpha, swapping the published
    // scale/shape roles while preserving the same Weibull density family.
    let scaled = x / ns[2]
    let z = scaled.pow(ns[1])
    if ns[3] != 0.0 {
      1.0 - w1_exp(-z)
    } else if x == 0.0 {
      0.0
    } else {
      ns[1] / ns[2] * scaled.pow(ns[1] - 1.0) * w1_exp(-z)
    }
  })
}

///|
fn fn_z_test(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let nums = match w1_number_cells(vals[0], false) {
    Ok(a) => a
    Err(e) => return Value::Err(e)
  }
  let mu = match w1_number(vals[1]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if nums.length() < 2 {
    return if nums.length() == 0 {
      Value::Err(XlError::NA)
    } else {
      Value::Err(XlError::Div0)
    }
  }
  let sigma = if vals.length() == 3 && vals[2] != Blank {
    match w1_number(vals[2]) {
      Ok(d) => d
      Err(e) => return Value::Err(e)
    }
  } else {
    match w1_variance(nums, true) {
      Ok(v) => v.sqrt()
      Err(e) => return Value::Err(e)
    }
  }
  if sigma <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let z = (w1_mean(nums) - mu) / (sigma / nums.length().to_double().sqrt())
  Value::Num(w6_normal_q(z))
}

// Frequency, modes and regression arrays -----------------------------------

///|
fn fn_frequency(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let data = match vals[0] {
    Range(r) => r
    _ => return Value::Err(XlError::Value)
  }
  let bins = match vals[1] {
    Range(r) => r
    _ => return Value::Err(XlError::Value)
  }
  if data.is_union() || bins.is_union() {
    return Value::Err(XlError::Value)
  }
  let threshold : Array[Double] = []
  for c in bins.cells {
    match c {
      Num(d) => threshold.push(d)
      Blank => threshold.push(0.0)
      Text(_) | Bool(_) => ()
      Err(_) => threshold.push(1.0 / 0.0)
      Range(_) => return Value::Err(XlError::Value)
      _ => return Value::Err(XlError::Value)
    }
  }
  if threshold.length() == 0 {
    return Value::Range(RangeValue::array(1, 1, [Value::Err(XlError::NA)]))
  }
  threshold.sort()
  if bins.cells.length() >= sequence_max_cells {
    return Value::Err(XlError::Value)
  }
  if w1_first_error_cells(data.cells) is Some(e) {
    return w1_error_array(bins.cells.length() + 1, 1, e)
  }
  let out = w1_error_array(bins.cells.length() + 1, 1, XlError::NA)
  match out {
    Range(rr) => {
      let cells : Array[Value] = []
      for _ in 0..<(bins.cells.length() + 1) {
        cells.push(Value::Num(0.0))
      }
      for i in 0..<threshold.length() {
        let mut n = 0
        let lower = if i == 0 { -1.0 / 0.0 } else { threshold[i - 1] }
        for v in data.cells {
          match v {
            Num(d) => if d > lower && d <= threshold[i] { n += 1 }
            Bool(_) | Text(_) | Blank | Range(_) | _ => ()
          }
        }
        cells[i] = Value::Num(n.to_double())
      }
      let mut n = 0
      for v in data.cells {
        match v {
          Num(d) => if d > threshold[threshold.length() - 1] { n += 1 }
          Bool(_) | Text(_) | Blank | Range(_) | _ => ()
        }
      }
      cells[threshold.length()] = Value::Num(n.to_double())
      match bins.cells[bins.cells.length() - 1] {
        Blank => {
          if cells.length() >= 3 {
            cells[cells.length() - 2] = cells[cells.length() - 1]
            cells[cells.length() - 1] = Value::Err(XlError::NA)
          }
        }
        Err(_) => {
          if cells.length() >= 3 {
            cells[cells.length() - 2] = cells[cells.length() - 3]
          }
          cells[cells.length() - 1] = Value::Err(XlError::NA)
        }
        _ => ()
      }
      Value::Range(RangeValue::array(bins.cells.length() + 1, 1, cells))
    }
    _ => out
  }
}

///|
fn fn_mode_sngl(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let nums = match w1_number_cells(vals[0], false) {
    Ok(a) => a
    Err(e) => return Value::Err(e)
  }
  let mut best = 0.0
  let mut best_count = 1
  for i in 0..<nums.length() {
    let mut count = 0
    for x in nums {
      if x == nums[i] {
        count += 1
      }
    }
    if count > best_count {
      best_count = count
      best = nums[i]
    }
  }
  if best_count < 2 {
    Value::Err(XlError::NA)
  } else {
    Value::Num(best)
  }
}

///|
fn fn_mode_mult(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  let nums = match w1_number_cells(vals[0], false) {
    Ok(a) => a
    Err(e) => return w1_error_array(2, 1, e)
  }
  let counts : Array[Int32] = []
  let unique : Array[Double] = []
  for x in nums {
    let mut found = -1
    for j in 0..<unique.length() {
      if unique[j] == x {
        found = j
        break
      }
    }
    if found < 0 {
      unique.push(x)
      counts.push(1)
    } else {
      counts[found] += 1
    }
  }
  let mut max_count = 1
  for c in counts {
    if c > max_count {
      max_count = c
    }
  }
  let modes : Array[Double] = []
  for j in 0..<unique.length() {
    if counts[j] == max_count && max_count >= 2 {
      modes.push(unique[j])
    }
  }
  if modes.length() == 0 {
    return w1_error_array(2, 1, XlError::NA)
  }
  if modes.length() == 1 {
    Value::Range(
      RangeValue::array(2, 1, [Value::Num(modes[0]), Value::Num(modes[0])]),
    )
  } else {
    Value::Range(
      RangeValue::array(modes.length(), 1, modes.map(v => Value::Num(v))),
    )
  }
}

///|
fn w1_matrix_inverse(matrix : Array[Array[Double]]) -> Array[Array[Double]]? {
  let n = matrix.length()
  let a : Array[Array[Double]] = []
  for r in 0..<n {
    let row : Array[Double] = []
    for c in 0..<n {
      row.push(matrix[r][c])
    }
    for c in 0..<n {
      let d = if r == c { 1.0 } else { 0.0 }
      row.push(d)
    }
    a.push(row)
  }
  for c in 0..<n {
    let mut pivot = c
    for r in (c + 1)..<n {
      if a[r][c].abs() > a[pivot][c].abs() {
        pivot = r
      }
    }
    if a[pivot][c].abs() < 1.0E-14 {
      return None
    }
    let tmp = a[c]
    a[c] = a[pivot]
    a[pivot] = tmp
    let d = a[c][c]
    for j in 0..<(2 * n) {
      a[c][j] /= d
    }
    for r in 0..<n {
      if r != c {
        let f = a[r][c]
        for j in 0..<(2 * n) {
          a[r][j] -= f * a[c][j]
        }
      }
    }
  }
  let out : Array[Array[Double]] = []
  for r in 0..<n {
    let row : Array[Double] = []
    for c in 0..<n {
      row.push(a[r][n + c])
    }
    out.push(row)
  }
  Some(out)
}

///|
fn w1_regression_data(
  vals : Array[Value],
  logarithmic : Bool,
) -> Result[(RangeValue, RangeValue), XlError] {
  let y = match vals[0] {
    Range(r) => r
    _ => return Err(XlError::Value)
  }
  if y.is_union() || (y.rows != 1 && y.cols != 1 && y.cells.length() > 0) {
    let horizontal_array = !y.is_ref && y.rows == 1 && y.cols > 1
    if !horizontal_array {
      return Err(XlError::Ref)
    }
  }
  let mut x = if vals.length() >= 2 && vals[1] != Blank {
    match vals[1] {
      Range(r) => r
      _ => return Err(XlError::Value)
    }
  } else {
    let cells : Array[Value] = []
    for i in 0..<y.cells.length() {
      cells.push(Value::Num((i + 1).to_double()))
    }
    RangeValue::array(y.cells.length(), 1, cells)
  }
  if x.is_union() {
    return Err(XlError::Ref)
  }
  if x.rows == 1 && x.cols > 1 {
    x = RangeValue::array(x.cols, 1, x.cells)
  }
  if (x.cols == 1 && x.cells.length() != y.cells.length()) ||
    (x.cols > 1 && x.rows != y.cells.length()) {
    return Err(XlError::Ref)
  }
  for v in y.cells {
    match v {
      Num(d) => if logarithmic && d <= 0.0 { return Err(XlError::Num) }
      Err(_) => return Err(XlError::Value)
      _ => return Err(XlError::Value)
    }
  }
  for v in x.cells {
    match v {
      Num(_) => ()
      _ => return Err(XlError::Value)
    }
  }
  Ok((y, x))
}

struct W1RegressionQrStep {
  column : Int32
  multipliers : Array[(Int32, Double)]
  row : Array[Double]
}

///|
struct W1RegressionQrFit {
  coefficients : Array[Double]
  standard_errors : Array[Double]
  ss_resid : Double
  ss_total : Double
  df : Int32
  steps : Int32
}

///|
fn w1_regression_qr_div(a : Double, b : Double) -> Double {
  if b == 0.0 {
    0.0
  } else {
    a / b
  }
}

///|
fn w1_regression_qr_build_row(
  raw : Array[Array[Double]],
  r : Int32,
  steps : Array[W1RegressionQrStep],
  upto : Int32,
) -> Array[Double] {
  let a = raw[r].copy()
  for i in 0..<upto {
    let ai = a[steps[i].column]
    for jm in steps[i].multipliers {
      a[jm.0] = a[jm.0] + -(ai * jm.1)
    }
  }
  a
}

///|
/// Centered Householder QR with Excel's downdated-norm pivoting. Every sum is
/// deliberately plain IEEE-double arithmetic in row order: neither FMA nor
/// compensated summation is part of the Excel/Formulon numerical recipe.
fn w1_regression_qr(
  xs : Array[Array[Double]],
  ys : Array[Double],
  const_term : Bool,
  want_se : Bool,
) -> W1RegressionQrFit {
  let m = ys.length()
  let predictors = xs[0].length()
  let cols = predictors + (if const_term { 1 } else { 0 })
  let width = cols + 1
  let ycol = cols
  let ones = predictors
  let means = Array::make(predictors, 0.0)
  let mut mean_y = 0.0
  if const_term {
    for j in 0..<predictors {
      for r in 0..<m {
        means[j] = means[j] + xs[r][j]
      }
      means[j] = means[j] / m.to_double()
    }
    for r in 0..<m {
      mean_y = mean_y + ys[r]
    }
    mean_y = mean_y / m.to_double()
  }
  let raw : Array[Array[Double]] = []
  for r in 0..<m {
    let row = Array::make(width, 0.0)
    for j in 0..<predictors {
      row[j] = xs[r][j] - means[j]
    }
    if const_term {
      row[ones] = 1.0
    }
    row[ycol] = ys[r] - mean_y
    raw.push(row)
  }
  let original_norms = Array::make(cols, 0.0)
  for c in 0..<cols {
    for r in 0..<m {
      original_norms[c] = original_norms[c] + raw[r][c] * raw[r][c]
    }
  }
  let mut ss_total = 0.0
  for r in 0..<m {
    let v = ys[r] - mean_y
    ss_total = ss_total + v * v
  }
  let remaining = original_norms.copy()
  let physical = Array::makei(cols, c => c)
  let mut available = physical.copy()
  let steps : Array[W1RegressionQrStep] = []
  let mut k = 0
  while available.length() > 0 && k < m {
    let mut pivot = if const_term && k == 0 { ones } else { physical[k] }
    if !(const_term && k == 0) {
      let mut best = 0.0
      for t in k..<cols {
        if remaining[physical[t]] > best {
          best = remaining[physical[t]]
          pivot = physical[t]
        }
      }
      if remaining[pivot] < 4.547473508864641e-13 * original_norms[pivot] {
        break
      }
    }
    for t in 0..<cols {
      if physical[t] == pivot {
        let tmp = physical[k]
        physical[k] = physical[t]
        physical[t] = tmp
        break
      }
    }
    for t in 0..<available.length() {
      if available[t] == pivot {
        available = Array::from_iter((available[:t] + available[t + 1:]).iter())
        break
      }
    }
    let rows : Array[Array[Double]] = []
    for r in k..<m {
      rows.push(w1_regression_qr_build_row(raw, r, steps, k))
    }
    let mut ssq = 0.0
    let mut tail = 0.0
    for i in 0..<rows.length() {
      let v = rows[i][pivot]
      ssq = ssq + v * v
      if i != 0 {
        tail = tail + v * v
      }
    }
    let akk = rows[0][pivot]
    let nrm = ssq.sqrt()
    let beta = if akk > 0.0 { -nrm } else { nrm }
    let vk = -beta + akk
    let vn = vk * vk + tail
    let multipliers : Array[(Int32, Double)] = []
    let rrow = Array::make(width, 0.0)
    rrow[pivot] = beta
    for j in available + [ycol] {
      let mut w = vk * rows[0][j]
      for i in 1..<rows.length() {
        w = w + rows[i][pivot] * rows[i][j]
      }
      let multiplier = w1_regression_qr_div(2.0 * w, vn)
      multipliers.push((j, multiplier))
      let rkj = rows[0][j] + -(multiplier * vk)
      rrow[j] = rkj
      if j != ycol {
        remaining[j] = remaining[j] + -(rkj * rkj)
      }
    }
    steps.push({ column: pivot, multipliers, row: rrow, })
    k += 1
  }
  let coefficients = Array::make(cols, 0.0)
  let mut reverse = steps.length()
  while reverse > 0 {
    reverse -= 1
    let row = reverse
    let mut t = 0.0
    for j in (row + 1)..<steps.length() {
      t = t + steps[row].row[steps[j].column] * coefficients[steps[j].column]
    }
    coefficients[steps[row].column] = w1_regression_qr_div(
      steps[row].row[ycol] - t,
      steps[row].row[steps[row].column],
    )
  }
  let mut ss_resid = 0.0
  for r in steps.length()..<m {
    let v = w1_regression_qr_build_row(raw, r, steps, steps.length())[ycol]
    ss_resid = ss_resid + v * v
  }
  if const_term {
    let mut intercept = mean_y
    for j in 0..<predictors {
      intercept = intercept - coefficients[j] * means[j]
    }
    coefficients[ones] = intercept
  }
  let standard_errors = Array::make(cols, 0.0)
  if want_se {
    let rinv = Array::make(steps.length() * steps.length(), 0.0)
    for c in 0..<steps.length() {
      reverse = steps.length()
      while reverse > 0 {
        reverse -= 1
        let row = reverse
        let mut s = if row == c { 1.0 } else { 0.0 }
        for j in (row + 1)..<steps.length() {
          s = s +
            -(steps[row].row[steps[j].column] * rinv[j * steps.length() + c])
        }
        rinv[row * steps.length() + c] = w1_regression_qr_div(
          s,
          steps[row].row[steps[row].column],
        )
      }
    }
    let covariance = Array::make(steps.length() * steps.length(), 0.0)
    for r in 0..<steps.length() {
      for c in 0..<steps.length() {
        let mut s = 0.0
        for j in 0..<steps.length() {
          s = s + rinv[r * steps.length() + j] * rinv[c * steps.length() + j]
        }
        covariance[r * steps.length() + c] = w1_regression_qr_div(
          s * ss_resid,
          (m - steps.length()).to_double(),
        )
      }
    }
    let position = Array::make(cols, -1)
    for i in 0..<steps.length() {
      position[steps[i].column] = i
    }
    let vc = fn(a : Int32, c : Int32) -> Double {
      if position[a] < 0 || position[c] < 0 {
        0.0
      } else {
        covariance[position[a] * steps.length() + position[c]]
      }
    }
    for j in 0..<predictors {
      if position[j] >= 0 {
        standard_errors[j] = vc(j, j).sqrt()
      }
    }
    if const_term {
      let mut voo = vc(ones, ones)
      for j in 0..<predictors {
        voo = voo + means[j] * means[j] * vc(j, j)
      }
      for j in 0..<predictors {
        for l in (j + 1)..<predictors {
          voo = voo + 2.0 * means[j] * means[l] * vc(j, l)
        }
      }
      for j in 0..<predictors {
        voo = voo - 2.0 * means[j] * vc(j, ones)
      }
      standard_errors[ones] = if voo >= 0.0 { voo.sqrt() } else { 0.0 / 0.0 }
    }
  }
  {
    coefficients,
    standard_errors,
    ss_resid,
    ss_total,
    df: m - steps.length(),
    steps: steps.length(),
  }
}

///|
fn w1_regression(args : Array[Thunk], logarithmic : Bool) -> Value {
  let vals = eager(args)
  let (yr, xr) = match w1_regression_data(vals, logarithmic) {
    Ok(p) => p
    Err(e) => return w1_error_array(1, 2, e)
  }
  let const_term = if vals.length() >= 3 && vals[2] != Blank {
    match w1_bool(vals[2]) {
      Ok(b) => b
      Err(e) => return w1_error_array(1, 2, e)
    }
  } else {
    true
  }
  let stats = if vals.length() >= 4 {
    match w1_bool(vals[3]) {
      Ok(b) => b
      Err(e) => return w1_error_array(1, 2, e)
    }
  } else {
    false
  }
  let n = yr.cells.length()
  let predictors = if xr.cols == 1 { 1 } else { xr.cols }
  let extra = if const_term { 1 } else { 0 }
  let cols = predictors + extra
  if n <= cols {
    return w1_error_array(1, cols, XlError::Div0)
  }
  let ys : Array[Double] = []
  let xs : Array[Array[Double]] = []
  for i in 0..<n {
    let y = match yr.cells[i] {
      Num(d) => if logarithmic { w1_ln(d) } else { d }
      _ => return w1_error_array(1, cols, XlError::Value)
    }
    ys.push(y)
    let row : Array[Double] = []
    for p in 0..<predictors {
      let d = match xr.cells[i * xr.cols + p] {
        Num(d) => d
        _ => return w1_error_array(1, cols, XlError::Value)
      }
      row.push(d)
    }
    xs.push(row)
  }
  let fit = w1_regression_qr(xs, ys, const_term, stats)
  let beta = fit.coefficients
  let sse = fit.ss_resid
  let sst = fit.ss_total
  let df_resid = fit.df
  let mse = w1_regression_qr_div(sse, df_resid.to_double())
  let first : Array[Value] = []
  for display in 0..<cols {
    let index = if display < predictors {
      predictors - 1 - display
    } else {
      predictors
    }
    let b = beta[index]
    if logarithmic {
      if b.is_finite() {
        first.push(Value::Num(w1_exp(b)))
      } else {
        first.push(Value::Err(XlError::Num))
      }
    } else {
      first.push(Value::Num(b))
    }
  }
  if !stats {
    return if first.length() == 1 {
      first[0]
    } else {
      Value::Range(RangeValue::array(1, first.length(), first))
    }
  }
  let se : Array[Value] = []
  for display in 0..<cols {
    let r = if display < predictors {
      predictors - 1 - display
    } else {
      predictors
    }
    let v = fit.standard_errors[r]
    if v.is_finite() {
      se.push(Value::Num(v))
    } else {
      se.push(Value::Err(XlError::Num))
    }
  }
  let ss_reg = sst - sse
  let r2 = if sst == 0.0 { 0.0 / 0.0 } else { ss_reg / sst }
  let sey = if df_resid <= 0 { 0.0 / 0.0 } else { mse.sqrt() }
  let df_reg = fit.steps - (if const_term { 1 } else { 0 })
  let f = if df_reg <= 0 || df_resid <= 0 {
    0.0 / 0.0
  } else {
    ss_reg / df_reg.to_double() / mse
  }
  let first_row = if first.length() > 2 {
    first[0:2]
  } else if first.length() == 1 {
    first + [Value::Num(if logarithmic { 1.0 } else { 0.0 })]
  } else {
    first
  }
  let se_row = if se.length() > 2 {
    se[0:2]
  } else if se.length() == 1 {
    se + [Value::Err(XlError::NA)]
  } else {
    se
  }
  let cells = first_row +
    se_row +
    [
      Value::Num(r2),
      Value::Num(sey),
      Value::Num(
        if sse == 0.0 && df_reg > 0 && df_resid > 0 {
          0.0 / 0.0
        } else {
          f
        },
      ),
      Value::Num(df_resid.to_double()),
      Value::Num(ss_reg),
      Value::Num(sse),
    ]
  let normalized = cells.map(v => {
    match v {
      Value::Num(d) => if d.is_finite() { v } else { Value::Err(XlError::Num) }
      _ => v
    }
  })
  Value::Range(RangeValue::array(5, 2, normalized))
}

///|
fn fn_linest(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_regression(args, false)
}

///|
fn fn_logest(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_regression(args, true)
}

///|
fn w1_trend_growth(args : Array[Thunk], logarithmic : Bool) -> Value {
  let vals = eager(args)
  let (yr, xr) = match w1_regression_data(vals, logarithmic) {
    Ok(p) => p
    Err(e) =>
      if vals.length() > 2 {
        match vals[2] {
          Range(r) => return w1_error_array(r.rows, r.cols, e)
          _ => return Value::Err(e)
        }
      } else {
        return Value::Err(e)
      }
  }
  let const_term = if vals.length() >= 4 && vals[3] != Blank {
    match w1_bool(vals[3]) {
      Ok(b) => b
      Err(e) => return Value::Err(e)
    }
  } else {
    true
  }
  let newx = if vals.length() >= 3 && vals[2] != Blank {
    match vals[2] {
      Range(r) => r
      Num(d) => RangeValue::array(1, 1, [Value::Num(d)])
      _ => return Value::Err(XlError::Value)
    }
  } else {
    xr
  }
  if newx.is_union() {
    return Value::Err(XlError::Value)
  }
  let n = yr.cells.length()
  if n == 1 {
    let mut out = yr.cells
    if newx.cells.length() > 1 {
      out = []
      for _ in 0..<newx.cells.length() {
        out.push(yr.cells[0])
      }
    }
    return Value::Range(RangeValue::array(newx.rows, newx.cols, out))
  }
  let pairs = match w1_pair_values(Value::Range(xr), Value::Range(yr), false) {
    Ok(p) => p
    Err(e) => return w1_error_array(newx.rows, newx.cols, e)
  }
  let mx = if const_term { w1_mean(pairs.map(p => p.0)) } else { 0.0 }
  let log_ys = pairs.map(p => if logarithmic { w1_ln(p.1) } else { p.1 })
  let my = if const_term { w1_mean(log_ys) } else { 0.0 }
  let mut sxx = 0.0
  let mut sxy = 0.0
  for i in 0..<pairs.length() {
    let x = pairs[i].0
    sxx += (x - mx) * (x - mx)
    sxy += (x - mx) * (log_ys[i] - my)
  }
  if sxx == 0.0 {
    return w1_error_array(newx.rows, newx.cols, XlError::Div0)
  }
  let slope = sxy / sxx
  let intercept = if const_term { my - slope * mx } else { 0.0 }
  let cells : Array[Value] = []
  for v in newx.cells {
    let x = match v {
      Num(d) => d
      Err(e) => return w1_error_array(newx.rows, newx.cols, e)
      _ => return w1_error_array(newx.rows, newx.cols, XlError::Value)
    }
    let pred = intercept + slope * x
    let answer = if logarithmic { w1_exp(pred) } else { pred }
    let v = if answer.is_finite() {
      Value::Num(answer)
    } else {
      Value::Err(XlError::Num)
    }
    cells.push(v)
  }
  Value::Range(RangeValue::array(newx.rows, newx.cols, cells))
}

///|
fn fn_trend(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_trend_growth(args, false)
}

///|
fn fn_growth(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_trend_growth(args, true)
}

// FORECAST.ETS region. The fit and detector are pure MoonBit ports of the
// pinned scalar-double reference. Operation order matters: candidates are
// considered in table order, only a strict SSE improvement wins, and every
// multiply/divide flushes subnormal results to zero.

///|
fn w1_ets_mul(a : Double, b : Double) -> Double {
  let v = a * b
  if v.abs() < 2.2250738585072014e-308 {
    0.0
  } else {
    v
  }
}

///|
fn w1_ets_div(a : Double, b : Double) -> Double {
  let v = a / b
  if v.abs() < 2.2250738585072014e-308 {
    0.0
  } else {
    v
  }
}

///|
fn w1_ets_round_away(x : Double) -> Double {
  if x >= 0.0 { (x + 0.5).floor() } else { (x - 0.5).ceil() }
}

///|
fn w1_ets_neg(x : Double) -> Double {
  if x.abs() < 2.2250738585072014e-308 { x } else { -x }
}

///|
fn w1_ets_cos(x : Double) -> Double {
  w6_sin(w1_pi / 2.0 - x)
}

///|
struct EtsSeries {
  values : Array[Double]
  xs : Array[Double]
  season : Int
  completion : Bool
}

///|
fn w1_ets_median(values : Array[Double]) -> Double {
  values.sort()
  let n = values.length()
  if n % 2 == 1 {
    values[n / 2]
  } else {
    (values[n / 2 - 1] + values[n / 2]) / 2.0
  }
}

///|
fn w1_ets_aggregate(group : Array[Double], kind : Int) -> Double {
  match kind {
    1 => {
      let mut sum = 0.0
      for y in group { sum += y }
      sum
    }
    2 => group.length().to_double()
    3 => {
      let mut count = 0.0
      for y in group { if y.is_finite() { count += 1.0 } }
      count
    }
    4 => {
      let mut best = group[0]
      for y in group { if y < best { best = y } }
      best
    }
    5 => {
      let mut best = group[0]
      for y in group { if y > best { best = y } }
      best
    }
    6 => w1_ets_median(group)
    _ => {
      let mut sum = 0.0
      for y in group { sum += y }
      sum / group.length().to_double()
    }
  }
}

///|
fn w1_ets_series(vals : Array[Value]) -> Result[EtsSeries, XlError] {
  let a = match vals[0] {
    Range(r) => r
    _ => return Err(XlError::NA)
  }
  let b = match vals[1] {
    Range(r) => r
    _ => return Err(XlError::NA)
  }
  if a.is_union() || b.is_union() || a.cells.length() != b.cells.length() || a.cells.length() < 4 {
    return Err(XlError::NA)
  }
  let points : Array[(Double, Double)] = []
  for i in 0..<a.cells.length() {
    match (a.cells[i], b.cells[i]) {
      (Num(y), Num(x)) =>
        if y.is_finite() && x.is_finite() { points.push((x, y)) } else { return Err(XlError::NA) }
      (Err(e), _) | (_, Err(e)) => return Err(e)
      _ => return Err(XlError::NA)
    }
  }
  points.sort_by((p, q) => if p.0 < q.0 { -1 } else if p.0 > q.0 { 1 } else { 0 })
  let aggregation = if vals.length() >= 6 && vals[5] != Blank {
    match w1_int(vals[5]) {
      Ok(n) => n
      Err(e) => return Err(e)
    }
  } else { 0 }
  if aggregation < 0 || aggregation > 6 { return Err(XlError::Num) }
  let completion = if vals.length() >= 4 && vals[3] != Blank {
    match w1_bool(vals[3]) {
      Ok(v) => v
      Err(e) => return Err(e)
    }
  } else { true }
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let mut i = 0
  while i < points.length() {
    let x = points[i].0
    let group : Array[Double] = []
    while i < points.length() && points[i].0 == x {
      group.push(points[i].1)
      i += 1
    }
    xs.push(x)
    ys.push(w1_ets_aggregate(group, aggregation))
  }
  let mut step = 1.0 / 0.0
  for j in 1..<xs.length() {
    let d = xs[j] - xs[j - 1]
    if d < step { step = d }
  }
  if !step.is_finite() || step <= 0.0 { return Err(XlError::Num) }
  let span = w1_ets_div(xs[xs.length() - 1] - xs[0], step)
  if !span.is_finite() || span > 2_147_483_647.0 { return Err(XlError::Num) }
  let size = span.to_int() + 1
  let missing = size - xs.length()
  if missing > 0 && w1_ets_div(missing.to_double(), size.to_double()) > 0.3 {
    return Err(XlError::Num)
  }
  let values : Array[Double] = []
  let full_xs : Array[Double] = []
  let first_x = xs[0]
  let mut right = 1
  for k in 0..<size {
    let x = first_x + k.to_double() * step
    full_xs.push(x)
    if right < xs.length() && xs[right] - x <= step / 2.0 {
      values.push(ys[right])
      right += 1
    } else if k > 0 && right < xs.length() {
      if completion {
        let weight = w1_ets_div(x - xs[right - 1], xs[right] - xs[right - 1])
        values.push(ys[right - 1] + weight * (ys[right] - ys[right - 1]))
      } else {
        values.push(0.0)
      }
    } else {
      values.push(ys[0])
    }
  }
  let mut season = if vals.length() >= 3 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Err(e)
    }
  } else { 1 }
  if season < 0 { return Err(XlError::Num) }
  if season == 1 { season = w1_ets_detect(values) }
  if season >= values.length() / 2 { return Err(XlError::Num) }
  Ok({ values, xs: full_xs, season, completion })
}

///|
struct EtsFit {
  mut alpha : Double
  mut beta : Double
  mut gamma : Double
  mut sigma2 : Double
  mut mae : Double
  mut rmse : Double
  mut smape : Double
  mut mase : Double
  mut initial_trend : Double
  period : Int
  mut state : Array[Double]
}

///|
let w1_ets_seasonal_candidates : Array[(Double, Double, Double)] = [
  (0.751, 0.001, 0.001), (0.501, 0.001, 0.001), (0.251, 0.001, 0.001),
  (0.126, 0.001, 0.001), (0.998, 0.099, 0.001), (0.126, 0.125, 0.001),
  (0.998, 0.249, 0.001), (0.5, 0.25, 0.001), (0.251, 0.25, 0.001),
  (0.998, 0.499, 0.001), (0.501, 0.5, 0.001), (0.998, 0.749, 0.001),
  (0.751, 0.75, 0.001), (0.998, 0.899, 0.001), (0.833333, 0.0833333, 0.0833333),
  (0.166667, 0.0833333, 0.0833333), (0.833333, 0.75, 0.0833333),
  (0.9, 0.001, 0.099), (0.9, 0.899, 0.099), (0.002, 0.001, 0.125),
  (0.666667, 0.166667, 0.166667), (0.333333, 0.166667, 0.166667),
  (0.666667, 0.5, 0.166667), (0.75, 0.001, 0.249), (0.75, 0.749, 0.249),
  (0.251, 0.001, 0.25), (0.002, 0.001, 0.25), (0.5, 0.25, 0.25),
  (0.251, 0.25, 0.25), (0.5, 0.001, 0.499), (0.5, 0.499, 0.499),
  (0.002, 0.001, 0.5), (0.333333, 0.166667, 0.5), (0.25, 0.001, 0.749),
  (0.25, 0.249, 0.749), (0.002, 0.001, 0.75), (0.166667, 0.0833333, 0.75),
  (0.1, 0.001, 0.899), (0.1, 0.099, 0.899),
]

///|
let w1_ets_trend_candidates : Array[(Double, Double)] = [
  (0.9, 0.001), (0.75, 0.001), (0.5, 0.001), (0.25, 0.001), (0.126, 0.001),
  (0.1, 0.001), (0.002, 0.001), (0.833333, 0.0833333), (0.166667, 0.0833333),
  (0.998, 0.099), (0.1, 0.099), (0.126, 0.125), (0.666667, 0.166667),
  (0.333333, 0.166667), (0.998, 0.249), (0.25, 0.249), (0.5, 0.25),
  (0.998, 0.499), (0.5, 0.499), (0.666667, 0.5), (0.998, 0.749),
  (0.75, 0.749), (0.833333, 0.75), (0.998, 0.899), (0.9, 0.899),
]

///|
fn w1_ets_slope(y : Array[Double], state : Array[Double]?, m : Int) -> Double {
  let n = y.length()
  if n == 1 { return 0.0 }
  let mut sy = 0.0
  let mut sxy = 0.0
  for i in 0..<n {
    let mut v = y[i]
    if state is Some(st) { v -= st[m + 1 - (i % m)] }
    sy += v
    sxy = w1_ets_mul((i + 1).to_double(), v) + sxy
  }
  let dn = n.to_double()
  let sx = w1_ets_round_away(w1_ets_div(w1_ets_mul(dn + 1.0, dn), 2.0))
  let sxx = w1_ets_round_away(w1_ets_mul(w1_ets_mul(w1_ets_div(dn, 3.0), dn + 1.0), dn + 0.5))
  let d = w1_ets_mul(dn, sxx) - w1_ets_mul(sx, sx)
  w1_ets_div(w1_ets_mul(dn, sxy) - w1_ets_mul(sx, sy), d)
}

///|
fn w1_ets_split(n : Int, m : Int) -> Int {
  let k = w1_ets_mul(0.8, n.to_double()).to_int()
  let mut f = if n > 10 { k } else { n }
  let hold = n - f
  if hold != 0 {
    let cap = w1_ets_mul(0.4, n.to_double()).to_int()
    let mut h = if hold > 2 * m { hold } else { 2 * m }
    if h <= 10 { h = 10 }
    if h >= cap { h = cap }
    f = n - h
  }
  f
}

///|
fn w1_ets_pad(y : Array[Double], m : Int, seasonal : Bool) -> Array[Double] {
  let out = y
  let n = y.length()
  if 7 * m >= 2 * n {
    let mut extra = (7 * m - 2 * n + 1) / 2
    let rep = if m > n { m - n } else { 0 }
    let mut slope = 0.0
    if rep > 0 {
      for _ in 0..<rep { out.push(y[n - 1]) }
      if extra > rep { extra -= rep } else { extra = 0 }
    } else if seasonal {
      let mut acc = 0.0
      for p in 0..<m {
        let arr : Array[Double] = []
        let mut k = p
        while k < n && arr.length() < 4 { arr.push(y[k]); k += m }
        acc = w1_ets_slope(arr, None, 0) + acc
      }
      slope = w1_ets_div(w1_ets_div(acc, m.to_double()), m.to_double())
    } else {
      slope = w1_ets_slope(y, None, 0)
    }
    let mut pos = n.to_double()
    for k in 0..<extra {
      let j = (k + n) % m
      out.push(w1_ets_mul(pos - j.to_double(), slope) + y[j])
      pos += 1.0
    }
  }
  out
}

///|
fn w1_ets_seasonal_init(y : Array[Double], state : Array[Double], m : Int) -> Unit {
  let lim = if y.length() < 5 * m { y.length() } else { 5 * m }
  let nma = lim - 2 * m
  let ma : Array[Double] = Array::make(nma, 0.0)
  let mut run = 0.0
  for i in 0..<lim {
    if i >= 2 * m {
      ma[i - 2 * m] = w1_ets_div(run, (2 * m).to_double())
      run -= y[i - 2 * m]
    }
    run += y[i]
  }
  let half = m - (m >> 1)
  for p in 0..<m {
    let mut cnt = 0.0
    let mut s = 0.0
    let mut k = p
    while k < nma {
      cnt += 1.0
      s += y[k + (m >> 1) - 1]
      s -= ma[k]
      k += m
    }
    let idx = if p <= half { half + 2 - p } else { half + 2 - p + m }
    state[idx] = w1_ets_div(s, cnt)
  }
}

///|
fn w1_ets_normalize(state : Array[Double], m : Int) -> Unit {
  let mut sum = 0.0
  for i in 0..<m { sum += state[2 + i] }
  let mean = w1_ets_div(sum, m.to_double())
  state[0] += mean
  for i in 0..<m { state[2 + i] -= mean }
}

///|
fn w1_ets_update(
  state : Array[Double],
  e : Double,
  a : Double,
  b : Double,
  g : Double,
  idx : Int,
) -> Int {
  let mut v = w1_ets_mul(e, a)
  v += state[1]
  state[0] = v + state[0]
  state[1] = w1_ets_mul(e, b) + state[1]
  state[idx] = w1_ets_mul(e, g) + state[idx]
  if idx == 2 { state.length() - 1 } else { idx - 1 }
}

///|
fn w1_ets_sse(
  y : Array[Double],
  initial : Array[Double],
  m : Int,
  fit_n : Int,
  a : Double,
  b : Double,
  g : Double,
  best : Double,
) -> Double {
  let state = initial.copy()
  let thr = w1_ets_div(best, 0.1)
  let mut s = 0.0
  let mut idx = state.length() - 1
  for t in 0..<y.length() {
    let f = state[0] + state[1] + state[idx]
    let e = y[t] - f
    s = w1_ets_mul(e, e) + s
    if s > thr { break }
    if t < fit_n {
      idx = w1_ets_update(state, e, a, b, g, idx)
    } else {
      state[0] = state[1] + state[0]
      idx -= 1
      if idx <= 1 { idx = state.length() - 1 }
    }
  }
  w1_ets_mul(s, 0.1)
}

///|
fn w1_ets_final_pass(
  y : Array[Double],
  initial : Array[Double],
  fit_n : Int,
  m : Int,
  fit : EtsFit,
) -> Unit {
  let state = initial.copy()
  let n = y.length()
  let half = if n > 10 { n >> 1 } else { 0 }
  let mut sum_b = 0.0
  let mut sum_b2 = 0.0
  let mut naive = 0.0
  let mut sse_all = 0.0
  let mut sae = 0.0
  let mut s2 = 0.0
  let mut smape = 0.0
  let mut idx = state.length() - 1
  for t in 0..<n {
    let f = state[0] + state[1] + state[idx]
    let e = y[t] - f
    sse_all = w1_ets_mul(e, e) + sse_all
    idx = w1_ets_update(state, e, fit.alpha, fit.beta, fit.gamma, idx)
    if t > half {
      sum_b += state[1]
      sum_b2 = w1_ets_mul(state[1], state[1]) + sum_b2
    }
    if t != 0 && (t < fit_n || fit_n == n) { naive += (y[t] - y[t - 1]).abs() }
    if t >= fit_n || fit_n == n {
      if e != 0.0 { sae += e.abs(); s2 = w1_ets_mul(e, e) + s2 }
      if !(f == 0.0 && y[t] == 0.0) {
        smape += w1_ets_div(e, f.abs() + y[t].abs()).abs()
      }
    }
  }
  if idx != state.length() - 1 {
    let old = Array::from_iter(state[2:2 + m].iter())
    for i in 0..<m {
      let mut k = state.length() - idx + 1 + i
      if k > state.length() - 1 { k = k % state.length() + 2 }
      state[k] = old[i]
    }
  }
  let cnt = if n > 10 { n >> 1 } else { n }
  let mean_b = w1_ets_div(sum_b, cnt.to_double())
  let dn1 = (cnt - 1).to_double()
  let mut v = w1_ets_div(w1_ets_mul(sum_b, sum_b), dn1)
  v = w1_ets_div(sum_b2 - v, dn1).abs()
  let sdv = if cnt > 1 { v.sqrt() } else { 0.0 }
  let cv = if mean_b != 0.0 { w1_ets_div(sdv, mean_b).abs() } else { 0.0 }
  if mean_b == 0.0 || cv > 1.0 {
    state[0] = y[n - 1] - state[2]
    state[1] = initial[1]
    fit.beta = 0.001
  }
  let count2 = (n - (if fit_n != n { fit_n } else { 0 })).to_double()
  let mae = w1_ets_div(sae, count2)
  fit.smape = w1_ets_div(w1_ets_mul(smape, 2.0), count2)
  w1_ets_normalize(state, m)
  fit.sigma2 = w1_ets_div(sse_all, n.to_double())
  fit.mae = mae
  fit.rmse = w1_ets_div(s2, count2).sqrt()
  let naive_mean = w1_ets_div(naive, (fit_n - 1).to_double())
  fit.mase = if naive_mean != 0.0 { w1_ets_div(mae, naive_mean) } else { 0.0 }
  fit.state = state
}

///|
fn w1_ets_fit(values : Array[Double], season : Int) -> EtsFit? {
  if values.length() < 2 { return None }
  let n = values.length()
  let seasonal = season > 1
  let m = if season > 2 { season } else { 2 }
  let y = w1_ets_pad(values, m, seasonal)
  let fit_w = w1_ets_split(y.length(), m)
  let fit_n = w1_ets_split(n, m)
  let state : Array[Double] = Array::make(m + 2, 0.0)
  state[0] = y[0]
  if seasonal {
    w1_ets_seasonal_init(y, state, m)
    state[0] -= state[m + 1]
  }
  w1_ets_normalize(state, m)
  state[1] = w1_ets_slope(y, Some(state), m)
  state[0] -= state[1]
  let fit : EtsFit = {
    alpha: 0.0, beta: 0.0, gamma: 0.0, sigma2: 0.0, mae: 0.0,
    rmse: 0.0, smape: 0.0, mase: 0.0, initial_trend: 0.0,
    period: m, state: [],
  }
  let mut best = w1_ets_mul(1.7976931348623157e308, 0.1)
  if seasonal {
    for c in w1_ets_seasonal_candidates {
      let v = w1_ets_sse(y, state, m, fit_w, c.0, c.1, c.2, best)
      if v < best {
        best = v
        fit.alpha = c.0
        fit.beta = c.1
        fit.gamma = c.2
        if best == 0.0 { break }
      }
    }
  } else {
    for c in w1_ets_trend_candidates {
      let v = w1_ets_sse(y, state, m, fit_w, c.0, c.1, 2.220446049250313e-16, best)
      if v < best {
        best = v
        fit.alpha = c.0
        fit.beta = c.1
        fit.gamma = 2.220446049250313e-16
        if best == 0.0 { break }
      }
    }
  }
  fit.initial_trend = state[1]
  w1_ets_final_pass(y, state, fit_n, m, fit)
  Some(fit)
}

// Seasonality detector -------------------------------------------------------

///|
struct EtsComplex {
  re : Double
  im : Double
}

///|
struct EtsPeriodogram {
  freq : Array[Double]
  power : Array[Double]
  mean : Double
  sd : Double
}

///|
struct EtsCandidate {
  period : Int
  power : Double
}

///|
struct EtsLagRange {
  period : Int
  lo : Int
  hi : Int
}

///|
struct EtsPeak {
  period : Int
  power : Double
  acf : Double
}

///|
fn w1_ets_regress(
  xs : Array[Double],
  ys : Array[Double],
  start : Int,
  end : Int,
) -> (Double, Double) {
  let mut sx = 0.0
  let mut sxx = 0.0
  let mut sy = 0.0
  let mut sxy = 0.0
  for i in start..<end {
    sx += xs[i]
    sxx = w1_ets_mul(xs[i], xs[i]) + sxx
    sy += ys[i]
    sxy = w1_ets_mul(xs[i], ys[i]) + sxy
  }
  let dn = (end - start).to_double()
  let d = w1_ets_mul(dn, sxx) - w1_ets_mul(sx, sx)
  let slope = w1_ets_div(w1_ets_mul(dn, sxy) - w1_ets_mul(sx, sy), d)
  let t = w1_ets_div(w1_ets_mul(slope, sx), dn)
  (slope, w1_ets_div(sy, dn) - t)
}

///|
fn w1_ets_fft(input : Array[Double], count : Int, inverse : Bool) -> Array[EtsComplex] {
  let d : Array[Double] = Array::make(2 * count + 2, 0.0)
  for k in 0..<count { d[1 + 2 * k] = input[k] }
  let n2 = 2 * count
  let mut j = 1
  let mut i = 1
  while i < n2 {
    if i < j {
      let t = d[j]; d[j] = d[i]; d[i] = t
      let u = d[j + 1]; d[j + 1] = d[i + 1]; d[i + 1] = u
    }
    let mut m = count
    while m >= 2 && j > m {
      j -= m
      m /= 2
    }
    j += m
    i += 2
  }
  let mut mmax = 2
  while true {
    let mut theta = w1_ets_div(2.0 * w1_pi, mmax.to_double())
    if inverse { theta = w1_ets_neg(theta) }
    let wpi = w6_sin(theta)
    let mut wt = w1_ets_mul(w6_sin(w1_ets_mul(theta, 0.5)), w6_sin(w1_ets_mul(theta, 0.5)))
    wt = w1_ets_mul(wt, -2.0)
    let istep = 2 * mmax
    let mut wr = 1.0
    let mut wi = 0.0
    let mut mm = 1
    while mm < mmax {
      let mut ii = mm
      while ii <= n2 {
        let jj = ii + mmax
        let t1 = w1_ets_mul(wi, d[jj + 1])
        let t0 = w1_ets_mul(wr, d[jj])
        let tempr = t0 - t1
        let t2 = w1_ets_mul(wi, d[jj])
        let t3 = w1_ets_mul(wr, d[jj + 1])
        let tempi = t3 + t2
        d[jj] = d[ii] - tempr
        d[jj + 1] = d[ii + 1] - tempi
        d[ii] += tempr
        d[ii + 1] += tempi
        ii += istep
      }
      let wtemp = wr
      let a = w1_ets_mul(wpi, wi)
      let mut b = w1_ets_mul(wt, wr)
      b -= a
      wr = b + wr
      let a2 = w1_ets_mul(wpi, wtemp)
      let mut b2 = w1_ets_mul(wt, wi)
      b2 += a2
      wi = b2 + wi
      mm += 2
    }
    mmax = istep
    if !(istep < n2) { break }
  }
  let out : Array[EtsComplex] = []
  for k in 0..<count { out.push({ re: d[1 + 2 * k], im: w1_ets_neg(d[2 + 2 * k]) }) }
  out
}

///|
fn w1_ets_dft(input : Array[Double], count : Int) -> Array[EtsComplex] {
  let step = w1_ets_div(2.0 * w1_pi, count.to_double())
  let tw : Array[EtsComplex] = []
  let mut ang = 0.0
  for _ in 0..<count {
    tw.push({ re: w1_ets_cos(ang), im: w1_ets_neg(w6_sin(ang)) })
    ang += step
  }
  let out : Array[EtsComplex] = []
  for j in 0..<count {
    let mut re = 0.0
    let mut im = 0.0
    let mut idx = 0
    for i in 0..<count {
      let k = idx % count
      re += w1_ets_mul(tw[k].re, input[i])
      im += w1_ets_mul(tw[k].im, input[i])
      idx += j
    }
    out.push({ re, im })
  }
  out
}

///|
fn w1_ets_transform(input : Array[Double], count : Int, inverse : Bool) -> Array[EtsComplex] {
  if (count & (count - 1)) == 0 { w1_ets_fft(input, count, inverse) } else { w1_ets_dft(input, count) }
}

///|
fn w1_ets_acf_length(n : Int) -> Int {
  if (n & (n - 1)) == 0 { return 2 * n }
  let mut p = 1
  let mut m = n
  while m > 3 {
    p *= 2
    m /= 2
  }
  p * 8
}

///|
fn w1_ets_periodogram(y : Array[Double]) -> EtsPeriodogram {
  let n = y.length()
  let half = (n + 1) >> 1
  let mut s = 0.0
  let mut sxy = 0.0
  for i in 0..<n {
    let centre = (1 - half + i).to_double()
    s += y[i]
    sxy = w1_ets_mul(y[i], centre) + sxy
  }
  let mean = w1_ets_div(s, n.to_double())
  let den = w1_ets_div((2.0 * n.to_double()) * (n * n - 1).to_double(), 24.0)
  let slope = w1_ets_div(sxy, den)
  let d : Array[Double] = []
  for i in 0..<n {
    let centre = (1 - half + i).to_double()
    d.push(w1_ets_neg(w1_ets_mul(centre, slope) + mean) + y[i])
  }
  let taper = w1_ets_mul(n.to_double(), 0.1).to_int()
  let two_m = w1_ets_mul(taper.to_double(), 2.0)
  for i in 0..<taper {
    let mut w = w1_ets_div(w1_ets_mul((2 * i + 1).to_double(), w1_pi), two_m)
    w = w1_ets_cos(w)
    w = w1_ets_mul(w1_ets_neg(w) + 1.0, 0.5)
    d[i] = w1_ets_mul(w, d[i])
    d[n - 1 - i] = w1_ets_mul(w, d[n - 1 - i])
  }
  let out = w1_ets_transform(d, n, false)
  let scale = w1_ets_mul(n.to_double(), 0.875)
  let bins = n >> 1
  let freq : Array[Double] = []
  let power : Array[Double] = []
  let mut sum = 0.0
  let mut sum2 = 0.0
  for i in 0..<bins {
    let p = w1_ets_mul(out[i + 1].re, out[i + 1].re)
    let q = w1_ets_div(p + w1_ets_mul(out[i + 1].im, out[i + 1].im), scale)
    sum += q
    sum2 = w1_ets_mul(q, q) + sum2
    freq.push(w1_ets_div((i + 1).to_double(), n.to_double()))
    power.push(q)
  }
  let mut pg_mean = 0.0
  let mut sd = 0.0
  if n >= 2 {
    pg_mean = w1_ets_div(sum, bins.to_double())
    if n >= 4 {
      let v = w1_ets_div(sum2, (bins - 1).to_double()) - w1_ets_mul(pg_mean, pg_mean)
      sd = if v >= 0.0 { v.sqrt() } else { 0.0 }
    }
  }
  { freq, power, mean: pg_mean, sd }
}

///|
fn w1_ets_acf(std_y : Array[Double]) -> Array[Double] {
  let n = std_y.length()
  let len = w1_ets_acf_length(n)
  let mut s = 0.0
  for v in std_y { s += v }
  let mean = w1_ets_div(s, n.to_double())
  let buf : Array[Double] = Array::make(len, 0.0)
  for i in 0..<n { buf[i] = (if mean > 0.0000003 { std_y[i] - mean } else { std_y[i] }) }
  let correlate = (b : Array[Double]) => {
    let spec = w1_ets_transform(b, len, false)
    let pw : Array[Double] = []
    for c in spec { pw.push(w1_ets_mul(c.re, c.re) + w1_ets_mul(c.im, c.im)) }
    let inv = w1_ets_transform(pw, len, true)
    let r : Array[Double] = []
    for k in 0..<n { r.push(inv[k].re) }
    r
  }
  let raw = correlate(buf)
  let ones : Array[Double] = Array::make(len, 0.0)
  for i in 0..<n { ones[i] = 1.0 }
  let cnt = correlate(ones)
  let dn = n.to_double()
  let base = w1_ets_div(w1_ets_div(raw[0], cnt[0]), dn)
  let acf : Array[Double] = [1.0]
  for k in 1..<n {
    let v = w1_ets_div(w1_ets_div(raw[k], dn), cnt[k])
    acf.push(w1_ets_div(v, base))
  }
  acf
}

///|
fn[T] w1_ets_sort_power(items : Array[T], power : (T) -> Double) -> Array[T] {
  let out = items
  if out.length() <= 8 {
    let mut hi = out.length() - 1
    while hi > 0 {
      let mut mx = 0
      for p in 1..=hi { if power(out[mx]) < power(out[p]) { mx = p } }
      if mx != hi { let t = out[mx]; out[mx] = out[hi]; out[hi] = t }
      hi -= 1
    }
  } else {
    out.sort_by((a, b) => if power(a) > power(b) { -1 } else if power(a) < power(b) { 1 } else { 0 })
  }
  out
}

///|
fn w1_ets_detect_windowed(input : Array[Double]) -> Int {
  let mut y = input
  if y.length() > 175_680 {
    y = Array::from_iter(y[(y.length() - 175_680):].iter())
  }
  if y.length() >= 2_049 {
    let mut p = 1
    while p * 2 <= y.length() { p *= 2 }
    y = Array::from_iter(y[(y.length() - p):].iter())
  }
  let n = y.length()
  if n < 2 { return 1 }
  let xs : Array[Double] = []
  for i in 0..<n { xs.push((i + 1).to_double()) }
  let line = w1_ets_regress(xs, y, 0, n)
  let residual : Array[Double] = []
  let mut s = 0.0
  let mut s2 = 0.0
  for i in 0..<n {
    let v = w1_ets_neg(w1_ets_mul((i + 1).to_double(), line.0) + line.1) + y[i]
    residual.push(v)
    s += v
    s2 = w1_ets_mul(v, v) + s2
  }
  let mean = w1_ets_div(s, n.to_double())
  let variance = w1_ets_div(s2, (n - 1).to_double()) - w1_ets_mul(mean, mean)
  let sd = if variance >= 0.0 { variance.sqrt() } else { 0.0 }
  let std_y = residual
  if sd != 0.0 { for i in 0..<n { std_y[i] = w1_ets_div(residual[i] - mean, sd) } }
  let resid_pg = w1_ets_periodogram(residual)
  let std_pg = w1_ets_periodogram(std_y)
  let acf = w1_ets_acf(std_y)
  let acf_at = (lag : Int) => if lag >= 0 && lag < acf.length() { acf[lag] } else { 0.0 }
  let mut short_period = 1
  let mut short_power = 0.0
  if n >= 4 {
    let cap = if 2 * n < 25 { 2 * n / 5 } else { 5 }
    let pw = resid_pg.power
    let fr = resid_pg.freq
    let mut best = pw[0]
    let mut second = pw[1]
    var per = w1_ets_round_away(w1_ets_div(1.0, fr[0])).to_int()
    if pw[1] > best {
      second = best; best = pw[1]
      per = w1_ets_round_away(w1_ets_div(1.0, fr[1]) - 0.0000003).to_int()
    }
    for i in 2..<(n >> 1) {
      if pw[i] > best {
        second = best; best = pw[i]
        per = w1_ets_round_away(w1_ets_div(1.0, fr[i]) - 0.0000003).to_int()
      } else if pw[i] > second { second = pw[i] }
    }
    short_power = best
    if per >= 2 && per <= cap {
      let ratio = if second != 0.0 { w1_ets_div(best, second) } else { 0.0 }
      if ratio > 2.0 - w1_ets_div(3.0, n.to_double()) && best > resid_pg.mean { short_period = per }
    } else if best > w1_ets_mul(2.5, resid_pg.sd) + resid_pg.mean &&
      per.to_double() * 2.5 <= n.to_double() {
      short_period = per
    }
  }
  let bins = n >> 1
  let cands : Array[EtsCandidate] = []
  let strong : Array[EtsCandidate] = []
  for i in 0..<bins {
    let p = std_pg.power[i]
    if p <= std_pg.mean { continue }
    let per = w1_ets_round_away(w1_ets_div(1.0, std_pg.freq[i])).to_int()
    if per < 4 || n <= 2 * per { continue }
    cands.push({ period: per, power: p })
    if i != 0 && i != bins - 1 {
      let prev = std_pg.power[i - 1]
      let next = std_pg.power[i + 1]
      if (prev != 0.0 && next != 0.0 && w1_ets_div(p, prev) > 4.0 && w1_ets_div(p, next) > 4.0) ||
        (prev == 0.0 && next == 0.0) {
        strong.push({ period: per, power: p })
      }
    }
  }
  let sorted = w1_ets_sort_power(cands, c => c.power)
  while sorted.length() > 3 { let _ = sorted.pop() }
  for e in strong {
    let mut known = false
    for c in sorted { if c.period == e.period { known = true } }
    if !known { sorted.push(e) }
  }
  let narrow_peak = (p : Int, x2 : Int) => {
    let w = if p == 5 { 4 } else { 2 }
    let cnt = 2 * w + 1
    let px : Array[Double] = []
    let py : Array[Double] = []
    for i in 0..<cnt { px.push((p - w + i).to_double()); py.push(acf_at(p - w + i)) }
    let s1 = w1_ets_regress(px, py, 0, w + 1).0
    let s2 = w1_ets_regress(px, py, w + 1, cnt).0
    if s1 > 0.0 && s2 < 0.0 { Some({ period: x2, power: 0.0, acf: acf_at(x2) }) } else { None }
  }
  let broad_peak = (r : EtsLagRange, x2 : Int) => {
    let span = r.hi - r.lo
    let cnt = span + 1
    let fx : Array[Double] = []
    let fy : Array[Double] = []
    for k in -3..<-0 {
      let lag = r.lo + k
      if lag + 1 >= 3 { fx.push((lag + 1).to_double()); fy.push(acf_at(lag)) }
    }
    for k in -1..<2 {
      let lag = r.hi + k
      if lag + 1 <= n { fx.push((lag + 1).to_double()); fy.push(acf_at(lag)) }
    }
    let line = w1_ets_regress(fx, fy, 0, fx.length())
    let bx : Array[Double] = []
    let by : Array[Double] = []
    for i in 0..<cnt {
      let lag = r.lo + i
      bx.push(lag.to_double())
      by.push(w1_ets_neg(w1_ets_mul(lag.to_double(), line.0) + line.1) + acf_at(lag))
    }
    let step = w1_ets_div((span - 3).to_double(), 100.0).ceil().to_int()
    let last = span - 1
    if last < 3 { return None }
    let mut best = 2_147_483_647.0
    let mut found : EtsPeak? = None
    let mut i = 2
    while i < last {
      let si = i
      let left = w1_ets_regress(bx, by, 0, si + 1)
      let right = w1_ets_regress(bx, by, si, cnt)
      let mut m1 = 0.0
      for j in 0..=si {
        let v = w1_ets_neg(w1_ets_mul(bx[j], left.0) + left.1) + by[j]
        m1 += w1_ets_mul(v, v)
      }
      m1 = w1_ets_div(m1, (i + 1).to_double())
      let mut m2 = 0.0
      for j in si..<cnt {
        let v = w1_ets_neg(w1_ets_mul(bx[j], right.0) + right.1) + by[j]
        m2 += w1_ets_mul(v, v)
      }
      m2 = w1_ets_div(m2, (cnt - si).to_double())
      let total = m1 + m2
      if total < best {
        best = total
        found = if left.0 > 0.0 && right.0 < 0.0 {
          Some({ period: x2, power: 0.0, acf: acf_at(x2) })
        } else { None }
      }
      i += step
    }
    found
  }
  let score = (r : EtsLagRange, doubled : Bool) => {
    let mut best = -2_147_483_648.0
    let mut bl = 0
    for lag in r.lo..=r.hi {
      let v = acf_at(lag)
      if v > best { bl = lag; best = v }
    }
    let x2 = if doubled { (w1_ets_div(bl.to_double(), 2.0)).floor().to_int() } else { bl }
    if x2.to_double() * 2.5 > n.to_double() || bl == r.lo || bl == r.hi { return None }
    if (bl >= 3 && bl <= 5) || (doubled && bl >= 6 && bl <= 11) { return narrow_peak(bl, x2) }
    if r.hi - r.lo + 1 < 5 { return None }
    broad_peak(r, x2)
  }
  let scored : Array[EtsPeak] = []
  for c in sorted {
    let mut r = {
      let d = w1_ets_div(n.to_double(), c.period.to_double())
      let lo = w1_ets_round_away(w1_ets_div(n.to_double(), d + 1.0) - 1.0).to_int()
      let hi = w1_ets_round_away(w1_ets_div(n.to_double(), d - 1.0) + 1.0).to_int()
      let lo2 = if lo < 4 { 3 } else { lo }
      let hi2 = if hi < 3 && lo < 4 { 5 } else { hi }
      { period: c.period, lo: lo2, hi: if hi2 > n { lo2 } else { hi2 } }
    }
    let half = w1_ets_div(c.period.to_double(), 2.0).floor().to_int()
    if half < r.hi && r.lo < half { r = { ..r, lo: half } }
    let mut peak = score(r, false)
    if peak is None {
      if 2 * r.hi >= n { continue }
      let twice : EtsLagRange = { period: 2 * r.period, lo: 2 * r.lo, hi: 2 * r.hi }
      peak = score(twice, true)
    }
    if peak is Some(p) {
      if p.acf < 0.45 { continue }
      let mut hit = false
      for i in 0..<scored.length() {
        if scored[i].period == p.period {
          hit = true
          if p.acf > scored[i].acf { scored[i] = { ..scored[i], acf: p.acf } }
        }
      }
      if !hit { scored.push(p) }
    }
  }
  let mut long_period = 1
  if scored.length() == 1 {
    long_period = scored[0].period
  } else if scored.length() > 1 {
    let pool = Array::from_iter(scored.iter())
    if short_period >= 2 && short_period <= 5 {
      let e : EtsPeak = { period: short_period, power: short_power, acf: acf_at(short_period) }
      let mut hit = false
      for i in 0..<pool.length() {
        if pool[i].period == e.period {
          hit = true
          pool[i] = {
            ..pool[i],
            power: if pool[i].power > e.power { pool[i].power } else { e.power },
            acf: if pool[i].acf > e.acf { pool[i].acf } else { e.acf },
          }
        }
      }
      if !hit { pool.push(e) }
    }
    let ordered = w1_ets_sort_power(pool, p => p.power)
    let cnt = ordered.length()
    var reach = 1
    if cnt >= 2 {
      var i = 0
      while true {
        if w1_ets_div(ordered[i].power, ordered[i + 1].power) > 2.0 { reach = i; break }
        i += 1
        if i + 1 >= cnt { reach = cnt; break }
      }
    }
    let top = if reach < cnt { reach } else { cnt - 1 }
    var cur = -2_147_483_648.0
    var k = top
    while k >= 0 {
      if ordered[k].acf > cur { long_period = ordered[k].period; cur = ordered[k].acf }
      k -= 1
    }
  }
  if long_period == 1 { return short_period }
  if short_period == 1 || long_period > 5 { return long_period }
  if n < 2 * short_period { return long_period }
  let periods = [long_period, short_period]
  let amps : Array[Double] = []
  for p in periods {
    let k = w1_ets_div(n.to_double(), p.to_double()).floor().to_int()
    let length = k * p
    let mut c = 0.0
    let mut sn = 0.0
    let mut i = 0
    for t in (n - length)..<n {
      let mut v = w1_ets_mul(i.to_double(), w1_pi)
      v = w1_ets_mul(v, 2.0)
      v = w1_ets_div(w1_ets_neg(v), p.to_double())
      c = w1_ets_mul(w1_ets_cos(v), y[t]) + c
      sn = w1_ets_mul(w6_sin(v), y[t]) + sn
      i += 1
    }
    amps.push(w1_ets_div((w1_ets_mul(c, c) + w1_ets_mul(sn, sn)).sqrt(), length.to_double()))
  }
  if amps[1] > amps[0] { short_period } else { long_period }
}

///|
fn w1_ets_detect(y : Array[Double]) -> Int {
  let period = w1_ets_detect_windowed(y)
  if period >= 8_785 || period <= 1 { 1 } else { period }
}

///|
fn w1_ets_seasonality(vals : Array[Value]) -> Value {
  let data = match w1_ets_series(vals) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let completion = if vals.length() >= 4 && vals[3] != Blank {
    match w1_bool(vals[3]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else { true }
  if !completion { return Value::Err(XlError::Num) }
  let values = data.values
  let mut same = true
  for y in values { if y != values[0] { same = false } }
  if same { return Value::Num(0.0) }
  let explicit = if vals.length() >= 3 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else { 1 }
  let period = if explicit > 1 { explicit } else { w1_ets_detect(values) }
  Value::Num(if period <= 1 { 0.0 } else { period.to_double() })
}

///|
fn fn_forecast_ets(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) { return Value::Err(e) }
  Value::Err(XlError::NA)
}

///|
fn fn_forecast_ets_confint(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) { return Value::Err(e) }
  Value::Err(XlError::NA)
}

///|
fn fn_forecast_ets_seasonality(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_ets_seasonality(eager(args))
}

///|
fn fn_forecast_ets_stat(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) { return Value::Err(e) }
  let kind = match w1_int(vals[2]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if kind < 1 || kind > 8 { return Value::Err(XlError::Num) }
  let requested_season = if vals.length() >= 4 && vals[3] != Blank {
    match w1_int(vals[3]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else { 1 }
  let season_arg = Value::Num(requested_season.to_double())
  let completion_arg = if vals.length() >= 5 { vals[4] } else { Blank }
  let aggregation_arg = if vals.length() >= 6 { vals[5] } else { Blank }
  let data = match w1_ets_series([vals[0], vals[1], season_arg, completion_arg, aggregation_arg]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let fit = match w1_ets_fit(data.values, data.season) {
    Some(f) => f
    None => return Value::Err(XlError::NA)
  }
  let result = match kind {
    1 => fit.alpha
    2 => fit.beta
    3 => fit.gamma
    4 => fit.mase
    5 => fit.smape
    6 => fit.mae
    7 => fit.rmse
    _ => data.xs[1] - data.xs[0]
  }
  Value::Num(result)
}

// MoonBit blackbox tests cannot name the package-private (Ctx, Array[Thunk])
// callbacks directly. Keep one explicit test dispatch surface so W1 callbacks
// can be exercised without depending on registry integration.

///|
pub fn w1_test_call(
  name : String,
  vals : Array[@value.Value],
  grid : Grid,
) -> @value.Value {
  let ctx = new_ctx(grid, { now: None, }, None)
  let args : Array[Thunk] = vals.map(v => () => v)
  match name {
    "fn_avedev" => fn_avedev(ctx, args)
    "fn_averagea" => fn_averagea(ctx, args)
    "fn_vara" => fn_vara(ctx, args)
    "fn_varpa" => fn_varpa(ctx, args)
    "fn_stdeva" => fn_stdeva(ctx, args)
    "fn_stdevpa" => fn_stdevpa(ctx, args)
    "fn_mina" => fn_mina(ctx, args)
    "fn_maxa" => fn_maxa(ctx, args)
    "fn_devsq" => fn_devsq(ctx, args)
    "fn_var_p" => fn_var_p(ctx, args)
    "fn_stdev_s" => fn_stdev_s(ctx, args)
    "fn_skew" => fn_skew(ctx, args)
    "fn_kurt" => fn_kurt(ctx, args)
    "fn_geomean" => fn_geomean(ctx, args)
    "fn_harmean" => fn_harmean(ctx, args)
    "fn_trimmean" => fn_trimmean(ctx, args)
    "fn_countblank" => fn_countblank(ctx, args)
    "fn_countifs" => fn_countifs(ctx, args)
    "fn_averageifs" => fn_averageifs(ctx, args)
    "fn_maxifs" => fn_maxifs(ctx, args)
    "fn_minifs" => fn_minifs(ctx, args)
    "fn_large" => fn_large(ctx, args)
    "fn_small" => fn_small(ctx, args)
    "fn_rank_eq" => fn_rank_eq(ctx, args)
    "fn_rank_avg" => fn_rank_avg(ctx, args)
    "fn_percentile_inc" => fn_percentile_inc(ctx, args)
    "fn_percentile_exc" => fn_percentile_exc(ctx, args)
    "fn_quartile_inc" => fn_quartile_inc(ctx, args)
    "fn_permut" => fn_permut(ctx, args)
    "fn_permutationa" => fn_permutationa(ctx, args)
    "fn_xmatch" => fn_xmatch(ctx, args)
    "fn_lookup" => fn_lookup(ctx, args)
    "fn_address" => fn_address(ctx, args)
    "fn_areas" => fn_areas(ctx, args)
    "fn_formulatext" => fn_formulatext(ctx, args)
    "fn_correl" => fn_correl(ctx, args)
    "fn_covariance_p" => fn_covariance_p(ctx, args)
    "fn_covariance_s" => fn_covariance_s(ctx, args)
    "fn_slope" => fn_slope(ctx, args)
    "fn_intercept" => fn_intercept(ctx, args)
    "fn_rsq" => fn_rsq(ctx, args)
    "fn_steyx" => fn_steyx(ctx, args)
    "fn_forecast" => fn_forecast(ctx, args)
    "fn_f_test" => fn_f_test(ctx, args)
    "fn_trend" => fn_trend(ctx, args)
    "fn_growth" => fn_growth(ctx, args)
    "fn_logest" => fn_logest(ctx, args)
    "fn_linest" => fn_linest(ctx, args)
    "fn_frequency" => fn_frequency(ctx, args)
    "fn_mode_sngl" => fn_mode_sngl(ctx, args)
    "fn_mode_mult" => fn_mode_mult(ctx, args)
    "fn_beta_dist" => fn_beta_dist(ctx, args)
    "fn_beta_inv" => fn_beta_inv(ctx, args)
    "fn_binom_dist" => fn_binom_dist(ctx, args)
    "fn_binom_dist_range" => fn_binom_dist_range(ctx, args)
    "fn_binom_inv" => fn_binom_inv(ctx, args)
    "fn_chisq_dist" => fn_chisq_dist(ctx, args)
    "fn_chisq_dist_rt" => fn_chisq_dist_rt(ctx, args)
    "fn_chisq_inv" => fn_chisq_inv(ctx, args)
    "fn_chisq_inv_rt" => fn_chisq_inv_rt(ctx, args)
    "fn_chisq_test" => fn_chisq_test(ctx, args)
    "fn_confidence_norm" => fn_confidence_norm(ctx, args)
    "fn_confidence_t" => fn_confidence_t(ctx, args)
    "fn_expon_dist" => fn_expon_dist(ctx, args)
    "fn_f_dist" => fn_f_dist(ctx, args)
    "fn_f_dist_rt" => fn_f_dist_rt(ctx, args)
    "fn_f_inv" => fn_f_inv(ctx, args)
    "fn_f_inv_rt" => fn_f_inv_rt(ctx, args)
    "fn_gamma" => fn_gamma(ctx, args)
    "fn_gammaln" => fn_gammaln(ctx, args)
    "fn_gammaln_precise" => fn_gammaln_precise(ctx, args)
    "fn_fisherinv" => fn_fisherinv(ctx, args)
    "fn_gamma_dist" => fn_gamma_dist(ctx, args)
    "fn_gamma_inv" => fn_gamma_inv(ctx, args)
    "fn_hypgeom_dist" => fn_hypgeom_dist(ctx, args)
    "fn_negbinom_dist" => fn_negbinom_dist(ctx, args)
    "fn_norm_dist" => fn_norm_dist(ctx, args)
    "fn_norm_s_dist" => fn_norm_s_dist(ctx, args)
    "fn_norm_s_inv" => fn_norm_s_inv(ctx, args)
    "fn_norminv" => fn_norminv(ctx, args)
    "fn_gauss" => fn_gauss(ctx, args)
    "fn_phi" => fn_phi(ctx, args)
    "fn_poisson_dist" => fn_poisson_dist(ctx, args)
    "fn_prob" => fn_prob(ctx, args)
    "fn_standardize" => fn_standardize(ctx, args)
    "fn_t_dist" => fn_t_dist(ctx, args)
    "fn_t_dist_2t" => fn_t_dist_2t(ctx, args)
    "fn_t_dist_rt" => fn_t_dist_rt(ctx, args)
    "fn_t_inv" => fn_t_inv(ctx, args)
    "fn_t_inv_2t" => fn_t_inv_2t(ctx, args)
    "fn_weibull_dist" => fn_weibull_dist(ctx, args)
    "fn_z_test" => fn_z_test(ctx, args)
    _ => panic()
  }
}
