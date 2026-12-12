// M10 W6: compatibility distributions, database aggregates and deterministic
// local/web-text helpers. Numerical kernels are self-contained so the engine
// remains pure and performs no host, network, COM or filesystem operations.

///|
let w6_tiny : Double = 1.0e-300

///|
let w6_eps : Double = 1.0e-16

///|
let w6_pi : Double = 3.141592653589793238462643383279502884

///|
let w6_ln2 : Double = 0.693147180559945309417232121458176568

///|
let w6_ln2_hi : Double = 6.93147180369123816490e-01

///|
let w6_ln2_lo : Double = 1.90821492927058770002e-10

// The engine package intentionally has no @math dependency. These range-
// reduced elementary functions keep W6 portable to both native and wasm-gc.

///|
fn w6_exp(x : Double) -> Double {
  if x.is_nan() {
    return 0.0 / 0.0
  }
  if x > 709.782712893384 {
    return 1.0 / 0.0
  }
  if x < -745.1332191019411 {
    return 0.0
  }
  let n = (x / w6_ln2).round().to_int()
  let r = x - n.to_double() * w6_ln2_hi - n.to_double() * w6_ln2_lo
  let mut term = 1.0
  let mut sum = 1.0
  for k in 1..<45 {
    term *= r / k.to_double()
    sum += term
    if term.abs() < 1.0e-19 {
      break
    }
  }
  let mut factor = 1.0
  let mut base = 2.0
  let mut e = n.abs()
  while e > 0 {
    if e % 2 == 1 {
      factor *= base
    }
    base *= base
    e /= 2
  }
  if n < 0 {
    sum / factor
  } else {
    sum * factor
  }
}

///|
fn w6_ln(x : Double) -> Double {
  if !x.is_finite() {
    return x
  }
  if x <= 0.0 {
    return 0.0 / 0.0
  }
  if x == 1.0 {
    return 0.0
  }
  let mut y = x
  let mut k = 0
  while y >= 2.0 {
    y /= 2.0
    k += 1
  }
  while y < 1.0 {
    y *= 2.0
    k -= 1
  }
  let z = (y - 1.0) / (y + 1.0)
  let z2 = z * z
  let mut power = z
  let mut sum = z
  for k in 1..<80 {
    power *= z2
    let term = power / (2 * k + 1).to_double()
    sum += term
    if term.abs() < 1.0e-19 {
      break
    }
  }
  2.0 * sum + k.to_double() * w6_ln2
}

///|
fn w6_sin(x : Double) -> Double {
  let mut y = x
  let two_pi = 2.0 * w6_pi
  while y > w6_pi {
    y -= two_pi
  }
  while y < -w6_pi {
    y += two_pi
  }
  if y > w6_pi / 2.0 {
    y = w6_pi - y
  } else if y < -w6_pi / 2.0 {
    y = -w6_pi - y
  }
  let y2 = y * y
  let mut term = y
  let mut sum = y
  for k in 1..<30 {
    term *= -y2 / ((2 * k).to_double() * (2 * k + 1).to_double())
    sum += term
    if term.abs() < 1.0e-19 {
      break
    }
  }
  sum
}

///|
fn w6_pow(x : Double, y : Double) -> Double {
  if y == 0.0 {
    return 1.0
  }
  if x == 0.0 {
    return if y > 0.0 { 0.0 } else { 1.0 / 0.0 }
  }
  if x < 0.0 || x.is_nan() || y.is_nan() {
    return 0.0 / 0.0
  }
  w6_exp(y * w6_ln(x))
}

///|
fn w6_values(args : Array[Thunk]) -> Array[Value] {
  eager(args)
}

///|
fn w6_arg_error(vals : Array[Value]) -> XlError? {
  first_error(vals)
}

///|
fn w6_num(v : Value) -> Result[Double, XlError] {
  to_number(scalarize(v))
}

///|
fn w6_nums(
  vals : Array[Value],
  indices : Array[Int32],
) -> Result[Array[Double], XlError] {
  let out : Array[Double] = []
  for i in indices {
    match w6_num(vals[i]) {
      Ok(d) => out.push(d)
      Err(e) => return Err(e)
    }
  }
  Ok(out)
}

///|
fn w6_int(v : Value) -> Result[Int32, XlError] {
  let d = match w6_num(v) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  if !d.is_finite() || d > 2_147_483_647.0 || d < -2_147_483_648.0 {
    return Err(XlError::Num)
  }
  Ok(d.trunc().to_int())
}

///|
fn w6_bool(v : Value) -> Result[Bool, XlError] {
  to_bool(scalarize(v))
}

///|
fn w6_num_value(r : Result[Double, XlError]) -> Value {
  match r {
    Ok(d) =>
      if d.is_finite() {
        Value::Num(d)
      } else {
        Value::Err(XlError::Num)
      }
    Err(e) => Value::Err(e)
  }
}

// Lanczos log-gamma, g=7, n=9. Reflection covers the left half-plane.

///|
fn w6_log_gamma(z : Double) -> Double {
  let p : Array[Double] = [
    0.99999999999980993, 676.5203681218851, -1259.1392167224028, 771.32342877765313,
    -176.61502916214059, 12.507343278686905, -0.13857109526572012, 9.9843695780195716e-6,
    1.5056327351493116e-7,
  ]
  if z < 0.5 {
    return w6_ln(w6_pi / w6_sin(w6_pi * z)) - w6_log_gamma(1.0 - z)
  }
  let zz = z - 1.0
  let mut x = p[0]
  for i in 1..<p.length() {
    x = x + p[i] / (zz + i.to_double())
  }
  let t = zz + 7.5
  0.5 * w6_ln(2.0 * w6_pi) + (zz + 0.5) * w6_ln(t) - t + w6_ln(x)
}

///|
fn w6_log_choose(n : Int32, k : Int32) -> Double {
  if k < 0 || k > n {
    return w6_ln(0.0)
  }
  let kk = if k < n - k { k } else { n - k }
  if kk > 10000 {
    return w6_log_gamma(n.to_double() + 1.0) - w6_log_gamma(k.to_double() + 1.0) -
      w6_log_gamma((n - k).to_double() + 1.0)
  }
  let mut choose = 1.0
  for i in 0..<kk {
    choose = choose * (n - i).to_double() / (i + 1).to_double()
  }
  if choose.is_finite() && choose > 0.0 {
    return w6_ln(choose)
  }
  let mut sum = 0.0
  let mut compensation = 0.0
  for i in 0..<kk {
    let term = w6_ln((n - i).to_double()) - w6_ln((i + 1).to_double())
    let adjusted = term - compensation
    let next = sum + adjusted
    compensation = next - sum - adjusted
    sum = next
  }
  sum
}

// Regularized incomplete gamma P(a,x), using a series near the origin and
// Lentz's continued fraction in the upper tail.

///|
fn w6_gamma_p(a : Double, x : Double) -> Double {
  w1_gamma_reg(x, a)
}

// Continued-fraction factor of DLMF 8.9.2, without the z^a e^-z / Gamma(a)
// prefactor.  Callers that can assemble that prefactor without cancellation
// (ERF/ERFC) use this directly; everything else goes through w6_gamma_q.

///|
fn w6_gamma_cf(a : Double, x : Double) -> Double {
  let mut b = x + 1.0 - a
  let mut c = 1.0 / w6_tiny
  let mut d = 1.0 / b
  let mut h = d
  for i in 1..<1000 {
    let an = -i.to_double() * (i.to_double() - a)
    b += 2.0
    d = an * d + b
    if d.abs() < w6_tiny {
      d = w6_tiny
    }
    c = b + an / c
    if c.abs() < w6_tiny {
      c = w6_tiny
    }
    d = 1.0 / d
    let delta = d * c
    h *= delta
    if (delta - 1.0).abs() <= w6_eps {
      break
    }
  }
  h
}

///|
fn w6_gamma_q(a : Double, x : Double) -> Double {
  if x <= 0.0 {
    return 1.0
  }
  // Evaluate the upper tail directly: 1-P loses all significant digits for
  // small Poisson/chi-square probabilities.
  if x < a + 1.0 {
    return 1.0 - w1_gamma_reg(x, a)
  }
  w1_exp(-x + a * w1_ln(x) - w1_lgamma(a)) * w6_gamma_cf(a, x)
}

// Regularized incomplete beta via the modified Lentz continued fraction.

///|
fn w6_beta_fraction(a : Double, b : Double, x : Double) -> Double {
  let qab = a + b
  let qap = a + 1.0
  let qam = a - 1.0
  let mut c = 1.0
  let mut d = 1.0 - qab * x / qap
  if d.abs() < w6_tiny {
    d = w6_tiny
  }
  d = 1.0 / d
  let mut h = d
  for m in 1..<1000 {
    let m2 = 2 * m
    let aa = m.to_double() *
      (b - m.to_double()) *
      x /
      ((qam + m2.to_double()) * (a + m2.to_double()))
    d = 1.0 + aa * d
    if d.abs() < w6_tiny {
      d = w6_tiny
    }
    c = 1.0 + aa / c
    if c.abs() < w6_tiny {
      c = w6_tiny
    }
    d = 1.0 / d
    h *= d * c
    let aa2 = -(a + m.to_double()) *
      (qab + m.to_double()) *
      x /
      ((a + m2.to_double()) * (qap + m2.to_double()))
    d = 1.0 + aa2 * d
    if d.abs() < w6_tiny {
      d = w6_tiny
    }
    c = 1.0 + aa2 / c
    if c.abs() < w6_tiny {
      c = w6_tiny
    }
    d = 1.0 / d
    let delta = d * c
    h *= delta
    if (delta - 1.0).abs() <= w6_eps {
      break
    }
  }
  h
}

///|
fn w6_beta_p(a : Double, b : Double, x : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  let front = w6_exp(
    w6_log_gamma(a + b) -
    w6_log_gamma(a) -
    w6_log_gamma(b) +
    a * w6_ln(x) +
    b * w6_ln(1.0 - x),
  )
  if x < (a + 1.0) / (a + b + 2.0) {
    front * w6_beta_fraction(a, b, x) / a
  } else {
    1.0 - front * w6_beta_fraction(b, a, 1.0 - x) / b
  }
}

///|
fn w6_min(xs : Array[Double]) -> Double {
  let mut best = xs[0]
  for x in xs {
    if x < best {
      best = x
    }
  }
  best
}

///|
fn w6_max(xs : Array[Double]) -> Double {
  let mut best = xs[0]
  for x in xs {
    if x > best {
      best = x
    }
  }
  best
}

///|
fn w6_normal_q(z : Double) -> Double {
  let x = z.abs()
  if x == 0.0 {
    return 0.5
  }
  if x >= 38.0 {
    return if z < 0.0 { 1.0 } else { 0.0 }
  }
  let tail = w6_gamma_q(0.5, x * x / 2.0) / 2.0
  if z < 0.0 {
    1.0 - tail
  } else {
    tail
  }
}

///|
fn w6_normal_cdf(z : Double) -> Double {
  w1_norm_cdf(z)
}

///|
fn w6_poly(x : Double, coefficients : Array[Double]) -> Double {
  let mut y = coefficients[0]
  for i in 1..<coefficients.length() {
    y = y * x + coefficients[i]
  }
  y
}

///|
fn w6_poly_leading_one(x : Double, coefficients : Array[Double]) -> Double {
  let mut y = x + coefficients[0]
  for i in 1..<coefficients.length() {
    y = y * x + coefficients[i]
  }
  y
}

// Coefficient tables P0/Q0/P1/Q1/P2/Q2 are ported from Cephes ndtri.c
// (BSD 3-Clause); see NOTICE.md at the repository root.

///|
fn w6_normal_inverse(p : Double) -> Double {
  if p <= 0.0 || p >= 1.0 {
    return 0.0 / 0.0
  }
  if p == 0.5 {
    return 0.0
  }
  // Cephes' rational inverse reproduces Excel's slightly asymmetric extreme
  // tails (unlike reflecting a single lower-tail approximation).
  let p0 = [
    -59.9633501014107895267, 98.0010754185999661536, -56.6762857469070293439, 13.9312609387279679503,
    -1.23916583867381258016,
  ]
  let q0 = [
    1.95448858338141759834, 4.67627912898881538453, 86.3602421390890590575, -225.462687854119370527,
    200.260212380060660359, -82.0372256168333339912, 15.9056225126211695515, -1.18331621121330003142,
  ]
  let p1 = [
    4.05544892305962419923, 31.5251094599893866154, 57.1628192246421288162, 44.0805073893200834700,
    14.6849561928858024014, 2.18663306850790267539, -0.140256079171354495875, -0.0350424626827848203418,
    -0.000857456785154685413611,
  ]
  let q1 = [
    15.7799883256466749731, 45.3907635128879210584, 41.3172038254672030440, 15.0425385692907503408,
    2.50464946208309415979, -0.142182922854787788574, -0.0380806407691578277194,
    -0.000933259480895457427372,
  ]
  let p2 = [
    3.23774891776946035970, 6.91522889068984211695, 3.93881025292474443415, 1.33303460815807542389,
    0.201485389549179081538, 0.0123716634817820021358, 0.000301581553508235416007,
    0.00000265806974686737550832, 0.00000000623974539184983293730,
  ]
  let q2 = [
    6.02427039364742014255, 3.67983563856160859403, 1.37702099489081330271, 0.216236993594496635890,
    0.0134204006088543189037, 0.000328014464682127739104, 0.00000289247864745380683936,
    0.00000000679019408009981274425,
  ]
  let split = 0.13533528323661269189
  let mut tail = p
  let mut negate = false
  if p > 1.0 - split {
    tail = 1.0 - p
  } else if p < split {
    tail = p
    negate = true
  }
  let mut x = 0.0
  if tail > split {
    let q = tail - 0.5
    let q2 = q * q
    x = q + q * q2 * w6_poly(q2, p0) / w6_poly_leading_one(q2, q0)
    x *= 2.50662827463100050242
  } else {
    x = (-2.0 * w1_ln(tail)).sqrt()
    let x0 = x - w1_ln(x) / x
    let z = 1.0 / x
    let correction = if x < 8.0 {
      z * w6_poly(z, p1) / w6_poly_leading_one(z, q1)
    } else {
      z * w6_poly(z, p2) / w6_poly_leading_one(z, q2)
    }
    x = x0 - correction
  }
  if negate {
    -x
  } else {
    x
  }
}

///|
fn w6_monotone_inverse(
  cdf : (Double) -> Double,
  target : Double,
  hi : Double,
) -> Double {
  let mut upper = if hi > 0.0 { hi } else { 1.0 }
  for _ in 0..<1024 {
    if cdf(upper) >= target || upper >= 1.0e300 {
      break
    }
    upper *= 2.0
  }
  let mut lo = 0.0
  for _ in 0..<180 {
    let mid = (lo + upper) / 2.0
    if cdf(mid) < target {
      lo = mid
    } else {
      upper = mid
    }
  }
  (lo + upper) / 2.0
}

///|
fn w6_binomial_pmf(k : Int32, n : Int32, p : Double) -> Double {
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
    return w6_exp(w1_binom_log_pmf(k, n, p))
  }
  w6_exp(
    w6_log_choose(n, k) +
    k.to_double() * w6_ln(p) +
    (n - k).to_double() * w6_ln(1.0 - p),
  )
}

///|
fn w6_binomial_cdf(k : Int32, n : Int32, p : Double) -> Double {
  w1_binom_cdf(k, n, p)
}

///|
fn w6_t_two_tail(t : Double, df : Double) -> Double {
  if t == 0.0 {
    return 1.0
  }
  w6_beta_p(df / 2.0, 0.5, df / (df + t * t))
}

///|
fn w6_f_survival(x : Double, d1 : Double, d2 : Double) -> Double {
  if x <= 0.0 {
    return 1.0
  }
  w6_beta_p(d2 / 2.0, d1 / 2.0, d2 / (d2 + d1 * x))
}

///|
fn w6_valid_int(v : Value, minimum : Int32) -> Result[Int32, XlError] {
  let n = match w6_int(v) {
    Ok(n) => n
    Err(e) => return Err(e)
  }
  if n < minimum {
    return Err(XlError::Num)
  }
  Ok(n)
}

///|
fn w6_valid_positive(v : Value) -> Result[Double, XlError] {
  let d = match w6_num(v) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  if !d.is_finite() || d <= 0.0 {
    return Err(XlError::Num)
  }
  Ok(d)
}

///|
fn fn_betadist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let a = if vals.length() >= 4 {
    match w6_num(vals[3]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    0.0
  }
  let b = if vals.length() >= 5 {
    match w6_num(vals[4]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    1.0
  }
  if !ns[1].is_finite() ||
    !ns[2].is_finite() ||
    ns[1] <= 0.0 ||
    ns[2] <= 0.0 ||
    a >= b ||
    ns[0] < a ||
    ns[0] > b {
    return Value::Err(XlError::Num)
  }
  w6_num_value(Ok(w6_beta_p(ns[1], ns[2], (ns[0] - a) / (b - a))))
}

///|
fn fn_betainv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let a = if vals.length() >= 4 {
    match w6_num(vals[3]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    0.0
  }
  let b = if vals.length() >= 5 {
    match w6_num(vals[4]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    1.0
  }
  if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[1] <= 0.0 || ns[2] <= 0.0 || a >= b {
    return Value::Err(XlError::Num)
  }
  let x = w6_monotone_inverse(
    (z : Double) => w6_beta_p(ns[1], ns[2], z),
    ns[0],
    1.0,
  )
  w6_num_value(Ok(a + x * (b - a)))
}

///|
fn fn_binomdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[3]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let n = match w6_valid_int(vals[1], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let k = match w6_int(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if k < 0 || k > n || ns[2] < 0.0 || ns[2] > 1.0 {
    return Value::Err(XlError::Num)
  }
  if cumulative {
    w6_num_value(Ok(w6_binomial_cdf(k, n, ns[2])))
  } else {
    w6_num_value(Ok(w6_binomial_pmf(k, n, ns[2])))
  }
}

///|
fn fn_chidist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w6_num(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let df = match w6_valid_positive(vals[1]) {
    Ok(v) => v.trunc()
    Err(e) => return Value::Err(e)
  }
  if df < 1.0 || x < 0.0 {
    return Value::Err(XlError::Num)
  }
  Value::Num(w6_gamma_q(df / 2.0, x / 2.0))
}

///|
fn fn_chiinv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let p = match w6_num(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let df = match w6_valid_positive(vals[1]) {
    Ok(v) => v.trunc()
    Err(e) => return Value::Err(e)
  }
  if df < 1.0 || p < 0.0 || p > 1.0 {
    return Value::Err(XlError::Num)
  }
  if p == 1.0 {
    return Value::Num(0.0)
  }
  if p == 0.0 {
    return Value::Err(XlError::Num)
  }
  let x = w6_monotone_inverse(
    (z : Double) => w6_gamma_p(df / 2.0, z / 2.0),
    1.0 - p,
    df,
  )
  w6_num_value(Ok(x))
}

///|
fn w6_numeric_cells(v : Value) -> Result[Array[Double], XlError] {
  let r = as_range(v)
  let out : Array[Double] = []
  for c in r.cells {
    match c {
      Num(d) => out.push(d)
      Err(e) => return Err(e)
      _ => ()
    }
  }
  Ok(out)
}

///|
fn fn_chitest(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ar = as_range(vals[0])
  let br = as_range(vals[1])
  if ar.rows != br.rows || ar.cols != br.cols {
    return Value::Err(XlError::NA)
  }
  if ar.is_union() || br.is_union() {
    return Value::Err(XlError::Value)
  }
  let a : Array[Double] = []
  let b : Array[Double] = []
  for i in 0..<ar.cells.length() {
    match (ar.cells[i], br.cells[i]) {
      (Err(e), _) => return Value::Err(e)
      (_, Err(e)) => return Value::Err(e)
      (Num(x), Num(y)) => {
        a.push(x)
        b.push(y)
      }
      _ => ()
    }
  }
  if a.length() == 0 {
    return Value::Err(XlError::NA)
  }
  let mut total = 0.0
  for x in a {
    total += x
  }
  for x in a {
    if x < 0.0 {
      return Value::Err(XlError::Num)
    }
  }
  for x in b {
    if x < 0.0 {
      return Value::Err(XlError::Num)
    }
  }
  // Excel's zero-observed-row probe collapses to one degree of freedom and a
  // statistic of two; retain that adjudicated behavior without dividing by 0.
  if total == 0.0 {
    for x in b {
      if x == 0.0 {
        return Value::Err(XlError::Div0)
      }
    }
    let mut all_zero = true
    for x in a {
      if x != 0.0 {
        all_zero = false
      }
    }
    if all_zero {
      return Value::Num(w6_gamma_q(0.5, 1.0))
    }
    return Value::Err(XlError::Div0)
  }
  let mut statistic = 0.0
  for i in 0..<a.length() {
    if b[i] == 0.0 {
      return Value::Err(XlError::Div0)
    }
    let d = a[i] - b[i]
    statistic += d * d / b[i]
  }
  let df = if ar.rows == 1 || ar.cols == 1 {
    ar.cells.length() - 1
  } else {
    (ar.rows - 1) * (ar.cols - 1)
  }
  Value::Num(w6_gamma_q(df.to_double() / 2.0, statistic / 2.0))
}

///|
fn fn_confidence(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[1] <= 0.0 || ns[2] < 1.0 {
    return Value::Err(XlError::Num)
  }
  let n = ns[2].trunc()
  w6_num_value(Ok(-w6_normal_inverse(ns[0] / 2.0) * ns[1] / n.sqrt()))
}

///|
fn fn_covar(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = as_range(vals[0])
  let b = as_range(vals[1])
  if a.cells.length() != b.cells.length() {
    return Value::Err(XlError::NA)
  }
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  for i in 0..<a.cells.length() {
    match (a.cells[i], b.cells[i]) {
      (Err(e), _) => return Value::Err(e)
      (_, Err(e)) => return Value::Err(e)
      (Num(x), Num(y)) => {
        xs.push(x)
        ys.push(y)
      }
      _ => ()
    }
  }
  let n = xs.length()
  if n == 0 {
    return Value::Err(XlError::Div0)
  }
  if n == 1 {
    return Value::Num(0.0)
  }
  let mut mx = 0.0
  let mut my = 0.0
  for i in 0..<n {
    mx += xs[i]
    my += ys[i]
  }
  mx /= n.to_double()
  my /= n.to_double()
  let mut sum = 0.0
  for i in 0..<n {
    sum += (xs[i] - mx) * (ys[i] - my)
  }
  Value::Num(sum / n.to_double())
}

///|
fn fn_critbinom(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let n = match w6_valid_int(vals[0], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let p = match w6_num(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let alpha = match w6_num(vals[2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if p <= 0.0 || p >= 1.0 || alpha < 0.0 || alpha >= 1.0 || n == 2_147_483_647 {
    return Value::Err(XlError::Num)
  }
  let mut lo = 0
  let mut hi = n
  while lo < hi {
    let mid = lo + (hi - lo) / 2
    if w6_binomial_cdf(mid, n, p) <= alpha {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  Value::Num(lo.to_double())
}

///|
fn fn_expondist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] < 0.0 || ns[1] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  Value::Num(
    if cumulative {
      1.0 - w6_exp(-ns[1] * ns[0])
    } else {
      ns[1] * w6_exp(-ns[1] * ns[0])
    },
  )
}

///|
fn fn_fdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let d1 = ns[1].trunc()
  let d2 = ns[2].trunc()
  if ns[0] < 0.0 || d1 < 1.0 || d2 < 1.0 {
    return Value::Err(XlError::Num)
  }
  Value::Num(w6_f_survival(ns[0], d1, d2))
}

///|
fn fn_finv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let d1 = ns[1].trunc()
  let d2 = ns[2].trunc()
  if ns[0] < 0.0 || ns[0] > 1.0 || d1 < 1.0 || d2 < 1.0 {
    return Value::Err(XlError::Num)
  }
  if ns[0] == 1.0 {
    return Value::Num(0.0)
  }
  if ns[0] == 0.0 {
    return Value::Err(XlError::Num)
  }
  w6_num_value(
    Ok(
      w6_monotone_inverse(
        (x : Double) => w6_beta_p(d1 / 2.0, d2 / 2.0, d1 * x / (d2 + d1 * x)),
        1.0 - ns[0],
        1.0,
      ),
    ),
  )
}

///|
fn w6_sample_variance(xs : Array[Double]) -> Double {
  let mut mean = 0.0
  for x in xs {
    mean += x
  }
  mean /= xs.length().to_double()
  let mut ss = 0.0
  for x in xs {
    let d = x - mean
    ss += d * d
  }
  ss / (xs.length() - 1).to_double()
}

///|
fn w6_f_test_value(a : Array[Double], b : Array[Double]) -> Value {
  if a.length() < 2 || b.length() < 2 {
    return Value::Err(XlError::NA)
  }
  let va = w6_sample_variance(a)
  let vb = w6_sample_variance(b)
  if va == 0.0 || vb == 0.0 {
    return Value::Err(XlError::Div0)
  }
  if va == vb {
    return Value::Num(1.0)
  }
  let f = va / vb
  let p = if f < 1.0 {
    2.0 *
    w6_beta_p(
      (a.length() - 1).to_double() / 2.0,
      (b.length() - 1).to_double() / 2.0,
      (a.length() - 1).to_double() *
      f /
      ((b.length() - 1).to_double() + (a.length() - 1).to_double() * f),
    )
  } else {
    let tail = w6_f_survival(
      f,
      (a.length() - 1).to_double(),
      (b.length() - 1).to_double(),
    )
    2.0 * tail
  }
  Value::Num(if p > 1.0 { 1.0 } else { p })
}

///|
fn fn_ftest(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = match w6_numeric_cells(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let b = match w6_numeric_cells(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  w6_f_test_value(a, b)
}

///|
fn w6_gamma_pdf(x : Double, a : Double, scale : Double) -> Double {
  if x < 0.0 || a <= 0.0 || scale <= 0.0 {
    return 0.0 / 0.0
  }
  if x == 0.0 {
    if a == 1.0 {
      return 1.0 / scale
    }
    return if a < 1.0 { 0.0 / 0.0 } else { 0.0 }
  }
  let ratio = x / scale
  if !ratio.is_finite() {
    return 0.0 / 0.0
  }
  w6_exp(
    (a - 1.0) * w6_ln(ratio) - ratio - w6_log_gamma(a) - w6_ln(scale),
  )
}

///|
fn fn_gammadist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[3]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let a = ns[1]
  if ns[0] < 0.0 || a <= 0.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  if !cumulative && ns[0] == 0.0 {
    return if a > 1.0 { Value::Num(0.0) } else { Value::Err(XlError::Num) }
  }
  w6_num_value(Ok(
    if cumulative {
      w6_gamma_p(a, ns[0] / ns[2])
    } else {
      w6_gamma_pdf(ns[0], a, ns[2])
    },
  ))
}

///|
fn fn_gammainv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let a = ns[1]
  if ns[0] < 0.0 || ns[0] >= 1.0 || a <= 0.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  if ns[0] == 0.0 {
    return Value::Num(0.0)
  }
  w6_num_value(
    Ok(w6_monotone_inverse((x : Double) => w6_gamma_p(a, x), ns[0], a) * ns[2]),
  )
}

///|
fn fn_hypgeomdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2, 3]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let sample = match w6_valid_int(vals[1], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let population = match w6_valid_int(vals[3], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let successes = match w6_valid_int(vals[2], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let k = match w6_int(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if sample > population || successes > population {
    return Value::Err(XlError::Num)
  }
  if k < 0 || k > sample || k > successes || sample - k > population - successes {
    return Value::Num(0.0)
  }
  let logp = w6_log_choose(successes, k) +
    w6_log_choose(population - successes, sample - k) -
    w6_log_choose(population, sample)
  Value::Num(w6_exp(logp))
}

///|
fn fn_loginv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w6_num_value(Ok(w6_exp(ns[1] + ns[2] * w6_normal_inverse(ns[0]))))
}

///|
fn fn_lognormdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] <= 0.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w6_num_value(Ok(w6_normal_cdf((w6_ln(ns[0]) - ns[1]) / ns[2])))
}

///|
fn fn_mode(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  // MODE's legacy reference channel ignores text and logical values, even
  // when they are direct arguments (unlike STDEV/VAR coercion).
  let numeric : Array[Double] = []
  for v in vals {
    let r = as_range(v)
    for c in r.cells {
      match c {
        Num(d) => numeric.push(d)
        Err(e) => return Value::Err(e)
        _ => ()
      }
    }
  }
  if numeric.length() < 2 {
    return Value::Err(XlError::NA)
  }
  numeric.sort()
  let mut best = numeric[0]
  let mut best_count = 1
  let mut count = 1
  for i in 1..<numeric.length() {
    if numeric[i] == numeric[i - 1] {
      count += 1
    } else {
      count = 1
    }
    if count > best_count {
      best_count = count
      best = numeric[i]
    }
  }
  if best_count < 2 {
    Value::Err(XlError::NA)
  } else {
    Value::Num(best)
  }
}

///|
fn fn_negbinomdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let f = match w6_valid_int(vals[0], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let r = match w6_valid_int(vals[1], 1) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[2] <= 0.0 || ns[2] >= 1.0 {
    return Value::Err(XlError::Num)
  }
  if f > 10000 {
    return w6_num_value(Ok(w6_exp(w1_neg_binom_log_pmf(f, r, ns[2]))))
  }
  if f.to_int64() + r.to_int64() - 1 > 2_147_483_647L {
    return Value::Err(XlError::Num)
  }
  let logp = w6_log_choose(f + r - 1, f) +
    r.to_double() * w6_ln(ns[2]) +
    f.to_double() * w6_ln(1.0 - ns[2])
  w6_num_value(Ok(w6_exp(logp)))
}

///|
fn fn_norm_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  w6_num_value(Ok(ns[1] + ns[2] * w6_normal_inverse(ns[0])))
}

///|
fn fn_normdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[3]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  let z = (ns[0] - ns[1]) / ns[2]
  w6_num_value(Ok(
    if cumulative {
      w6_normal_cdf(z)
    } else {
      w6_exp(-0.5 * z * z) / ((2.0 * w6_pi).sqrt() * ns[2])
    },
  ))
}

///|
fn fn_normsdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match w6_num(args[0]()) {
    Ok(z) => w6_num_value(Ok(w6_normal_cdf(z)))
    Err(e) => Value::Err(e)
  }
}

///|
fn fn_normsinv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let p = match w6_num(args[0]()) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if p <= 0.0 || p >= 1.0 {
    return Value::Err(XlError::Num)
  }
  w6_num_value(Ok(w6_normal_inverse(p)))
}

///|
fn fn_percentrank(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w6_num(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let digits = if vals.length() == 3 {
    match w6_int(vals[2]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    3
  }
  if digits < 1 {
    return Value::Err(XlError::Num)
  }
  let nums = match w6_numeric_cells(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if nums.length() == 0 || x < w6_min(nums) || x > w6_max(nums) {
    return Value::Err(XlError::NA)
  }
  nums.sort()
  if nums.length() == 1 {
    return Value::Num(1.0)
  }
  let mut rank = -1
  for i in 0..<nums.length() {
    if nums[i] == x {
      rank = i
      break
    }
  }
  let result = if rank >= 0 {
    rank.to_double() / (nums.length() - 1).to_double()
  } else {
    let mut i = 0
    while i + 1 < nums.length() && nums[i + 1] < x {
      i += 1
    }
    let frac = (x - nums[i]) / (nums[i + 1] - nums[i])
    (i.to_double() + frac) / (nums.length() - 1).to_double()
  }
  Value::Num(round_excel(result, digits, 0))
}

///|
fn fn_poisson(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let k = match w6_num(vals[0]) {
    Ok(value) => value
    Err(e) => return Value::Err(e)
  }
  let mean = match w6_num(vals[1]) {
    Ok(value) => value
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[2]) {
    Ok(value) => value
    Err(e) => return Value::Err(e)
  }
  if k < 0.0 || mean < 0.0 {
    return Value::Err(XlError::Num)
  }
  let k = k.trunc()
  if mean == 0.0 {
    return Value::Num(if cumulative || k == 0.0 { 1.0 } else { 0.0 })
  }
  if cumulative && k > mean + 50.0 * mean.sqrt() {
    return Value::Num(1.0)
  }
  let log_pmf = if k > 10000.0 {
    -mean + k * w6_ln(mean / k) + k - 0.5 * w6_ln(2.0 * w6_pi * k) +
      1.0 / (12.0 * k) - 1.0 / (360.0 * k * k * k)
  } else {
    -mean + k * w6_ln(mean) - w6_log_gamma(k + 1.0)
  }
  w6_num_value(Ok(
    if cumulative {
      w1_gamma_reg_upper(mean, k + 1.0)
    } else {
      w6_exp(log_pmf)
    },
  ))
}

///|
fn fn_quartile(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let q = match w6_int(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if q < 0 || q > 4 {
    return Value::Err(XlError::Num)
  }
  let nums = match w6_numeric_cells(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if nums.length() == 0 {
    return Value::Err(XlError::Num)
  }
  nums.sort()
  let rank = q.to_double() * (nums.length() - 1).to_double() / 4.0
  let lo = rank.floor().to_int()
  if lo >= nums.length() - 1 {
    return Value::Num(nums[nums.length() - 1])
  }
  Value::Num(nums[lo] + (rank - lo.to_double()) * (nums[lo + 1] - nums[lo]))
}

// W1 owns fn_rank for RANK.AVG's shared implementation. W6's legacy RANK has
// a stricter order argument channel ("0" is #VALUE!), so it uses this callback.

///|
fn fn_w6_rank(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w6_num(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let order = if vals.length() == 3 {
    match scalarize(vals[2]) {
      Num(d) =>
        if d.is_finite() {
          d.trunc().to_int()
        } else {
          return Value::Err(XlError::Num)
        }
      Bool(b) => if b { 1 } else { 0 }
      Err(e) => return Value::Err(e)
      _ => return Value::Err(XlError::Value)
    }
  } else {
    0
  }
  let nums = match w6_numeric_cells(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let mut found = false
  let mut rank = 1
  for y in nums {
    if y == x {
      found = true
    }
    if (order == 0 && y > x) || (order != 0 && y < x) {
      rank += 1
    }
  }
  if found {
    Value::Num(rank.to_double())
  } else {
    Value::Err(XlError::NA)
  }
}

///|
fn w6_population_variance(vals : Array[Thunk]) -> Value {
  let raw = w6_values(vals)
  match collect_numbers(raw, true) {
    Err(e) => Value::Err(e)
    Ok(nums) => {
      if nums.length() == 0 {
        return Value::Err(XlError::Div0)
      }
      let mut mean = 0.0
      for x in nums {
        mean += x
      }
      mean /= nums.length().to_double()
      let mut ss = 0.0
      for x in nums {
        let d = x - mean
        ss += d * d
      }
      Value::Num(ss / nums.length().to_double())
    }
  }
}

///|
fn fn_stdevp(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match w6_population_variance(args) {
    Num(v) => Value::Num(v.sqrt())
    v => v
  }
}

///|
fn fn_varp(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_population_variance(args)
}

///|
fn fn_tdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let df = ns[1].trunc()
  let tails = match w6_int(vals[2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] < 0.0 || df < 1.0 || tails < 1 || tails > 2 {
    return Value::Err(XlError::Num)
  }
  let p = w6_t_two_tail(ns[0], df)
  Value::Num(if tails == 1 { p / 2.0 } else { p })
}

///|
fn fn_ttest(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let tails = match w6_int(vals[2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let kind = match w6_int(vals[3]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if tails < 1 || tails > 2 || kind < 1 || kind > 3 {
    return Value::Err(XlError::Num)
  }
  let mut a : Array[Double] = []
  let mut b : Array[Double] = []
  if kind == 1 {
    let ar = as_range(vals[0])
    let br = as_range(vals[1])
    if ar.cells.length() != br.cells.length() {
      return Value::Err(XlError::NA)
    }
    // Pairwise deletion is positional: text on one side removes that pair,
    // not the independently numbered observations on the other side.
    for i in 0..<ar.cells.length() {
      match (ar.cells[i], br.cells[i]) {
        (Err(e), _) => return Value::Err(e)
        (_, Err(e)) => return Value::Err(e)
        (Num(x), Num(y)) => {
          a.push(x)
          b.push(y)
        }
        _ => ()
      }
    }
  } else {
    a = match w6_numeric_cells(vals[0]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
    b = match w6_numeric_cells(vals[1]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  }
  if a.length() < 2 || b.length() < 2 {
    return Value::Err(XlError::NA)
  }
  if kind == 1 {
    let diff : Array[Double] = []
    for i in 0..<a.length() {
      diff.push(a[i] - b[i])
    }
    let variance = w6_sample_variance(diff)
    if variance == 0.0 {
      return Value::Err(XlError::Div0)
    }
    let mut mean = 0.0
    for x in diff {
      mean += x
    }
    mean /= diff.length().to_double()
    let t = mean.abs() / (variance / diff.length().to_double()).sqrt()
    let p = w6_t_two_tail(t, (diff.length() - 1).to_double())
    return Value::Num(if tails == 1 { p / 2.0 } else { p })
  }
  let n1 = a.length().to_double()
  let n2 = b.length().to_double()
  let mut m1 = 0.0
  let mut m2 = 0.0
  for x in a {
    m1 += x
  }
  for x in b {
    m2 += x
  }
  m1 /= n1
  m2 /= n2
  let v1 = w6_sample_variance(a)
  let v2 = w6_sample_variance(b)
  let mut t = 0.0
  let mut df = 0.0
  if kind == 2 {
    let pooled = ((n1 - 1.0) * v1 + (n2 - 1.0) * v2) / (n1 + n2 - 2.0)
    if pooled == 0.0 {
      return Value::Err(XlError::Div0)
    }
    t = (m1 - m2).abs() / (pooled * (1.0 / n1 + 1.0 / n2)).sqrt()
    df = n1 + n2 - 2.0
  } else {
    let se2 = v1 / n1 + v2 / n2
    if se2 == 0.0 {
      return Value::Err(XlError::Div0)
    }
    t = (m1 - m2).abs() / se2.sqrt()
    df = se2 *
      se2 /
      (v1 / n1 * (v1 / n1) / (n1 - 1.0) + v2 / n2 * (v2 / n2) / (n2 - 1.0))
  }
  let p = w6_t_two_tail(t, df)
  Value::Num(if tails == 1 { p / 2.0 } else { p })
}

///|
fn fn_tinv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let p = match w6_num(vals[0]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let df = match w6_num(vals[1]) {
    Ok(d) => d.trunc()
    Err(e) => return Value::Err(e)
  }
  if p < 0.0 || p == 0.0 || p >= 2.0 || df < 1.0 {
    return Value::Err(XlError::Num)
  }
  if p == 1.0 {
    return Value::Num(0.0)
  }
  let answer = if p > 1.0 {
    -w1_student_inv(2.0 - p, df, true)
  } else {
    w1_student_inv(p, df, true)
  }
  w6_num_value(Ok(answer))
}

///|
fn fn_weibull(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let ns = match w6_nums(vals, [0, 1, 2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[3]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if ns[0] < 0.0 || ns[1] <= 0.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  if ns[0] == 0.0 {
    return Value::Num(0.0)
  }
  let z = w6_pow(ns[0] / ns[2], ns[1])
  Value::Num(
    if cumulative {
      1.0 - w6_exp(-z)
    } else {
      ns[1] / ns[2] * w6_pow(ns[0] / ns[2], ns[1] - 1.0) * w6_exp(-z)
    },
  )
}

///|
fn fn_ztest(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let mu = match w6_num(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let nums = match w6_numeric_cells(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if nums.length() == 0 {
    return Value::Err(XlError::NA)
  }
  let mut mean = 0.0
  for x in nums {
    mean += x
  }
  mean /= nums.length().to_double()
  let sigma = if vals.length() == 3 {
    match w6_num(vals[2]) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
  } else {
    if nums.length() < 2 {
      return Value::Err(XlError::Div0)
    }
    w6_sample_variance(nums).sqrt()
  }
  if sigma == 0.0 {
    return Value::Err(XlError::Div0)
  }
  Value::Num(
    w6_normal_q((mean - mu) / (sigma / nums.length().to_double().sqrt())),
  )
}

// Database functions share row selection: columns are ANDed, criteria rows
// are ORed. Non-numeric result cells are ignored except by DCOUNTA and DGET.

///|
fn w6_db_selection(
  vals : Array[Value],
) -> Result[(RangeValue, Int32, Array[Array[(Int32, Criteria)]]), XlError] {
  let database = as_range(vals[0])
  if database.is_union() || database.rows < 2 || database.cols < 1 {
    return Err(XlError::Value)
  }
  let field = match scalarize(vals[1]) {
    Num(d) => {
      if !d.is_finite() {
        return Err(XlError::Value)
      }
      let i = d.trunc().to_int()
      if i < 1 || i > database.cols {
        return Err(XlError::Value)
      }
      i - 1
    }
    Text(s) => {
      let mut found = -1
      for c in 0..<database.cols {
        match database.cells[c] {
          Text(h) => if h.compare_ignore_ascii_case(s) == 0 { found = c }
          _ => ()
        }
      }
      if found < 0 {
        return Err(XlError::Value)
      }
      found
    }
    Err(e) => return Err(e)
    _ => return Err(XlError::Value)
  }
  let criteria = as_range(vals[2])
  if criteria.is_union() || criteria.rows < 2 || criteria.cols < 1 {
    return Err(XlError::Value)
  }
  let cols : Array[Int32] = []
  let criteria_cols : Array[Int32] = []
  for c in 0..<criteria.cols {
    let name = match scalarize(criteria.cells[c]) {
      Text(s) => s
      Blank | Omitted =>
        // A trailing blank criteria column contributes no predicate. This is
        // common when a copied criteria block is wider than its active header.
        continue
      Err(e) => return Err(e)
      _ => return Err(XlError::Value)
    }
    let mut col = -1
    for j in 0..<database.cols {
      match database.cells[j] {
        Text(h) => if h.compare_ignore_ascii_case(name) == 0 { col = j }
        _ => ()
      }
    }
    if col < 0 {
      return Err(XlError::Value)
    }
    cols.push(col)
    criteria_cols.push(c)
  }
  if cols.length() == 0 {
    return Err(XlError::Value)
  }
  let groups : Array[Array[(Int32, Criteria)]] = []
  for r in 1..<criteria.rows {
    let pairs : Array[(Int32, Criteria)] = []
    for ci in 0..<cols.length() {
      let c = criteria_cols[ci]
      let crit = match criteria.cells[r * criteria.cols + c] {
        Err(_) => return Err(XlError::Value)
        v => parse_criteria(v)
      }
      pairs.push((cols[ci], crit))
    }
    groups.push(pairs)
  }
  Ok((database, field, groups))
}

///|
fn w6_db_rows(
  database : RangeValue,
  groups : Array[Array[(Int32, Criteria)]],
) -> Result[Array[Int32], XlError] {
  let rows : Array[Int32] = []
  for r in 1..<database.rows {
    let mut include = false
    for pairs in groups {
      let mut and_match = true
      for (col, crit) in pairs {
        if !criteria_match(database.cells[r * database.cols + col], crit) {
          and_match = false
          break
        }
      }
      if and_match {
        include = true
        break
      }
    }
    if include {
      rows.push(r)
    }
  }
  Ok(rows)
}

///|
fn w6_database(vals : Array[Value], op : String) -> Value {
  let prepared = match w6_db_selection(vals) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let (database, field, pairs) = prepared
  let rows = match w6_db_rows(database, pairs) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if op == "DGET" {
    if rows.length() == 0 {
      return Value::Err(XlError::Value)
    }
    if rows.length() > 1 {
      return Value::Err(XlError::Num)
    }
    return match database.cells[rows[0] * database.cols + field] {
      Blank => Value::Err(XlError::Value)
      v => v
    }
  }
  if op == "DCOUNT" || op == "DCOUNTA" {
    let mut n = 0
    for r in rows {
      match database.cells[r * database.cols + field] {
        Num(_) => n += 1
        Blank => ()
        _ => if op == "DCOUNTA" { n += 1 } else { () }
      }
    }
    return Value::Num(n.to_double())
  }
  let nums : Array[Double] = []
  for r in rows {
    match database.cells[r * database.cols + field] {
      Num(d) => nums.push(d)
      Err(e) => return Value::Err(e)
      _ => ()
    }
  }
  if op == "DMAX" {
    return Value::Num(if nums.length() == 0 { 0.0 } else { w6_max(nums) })
  }
  if op == "DMIN" {
    return Value::Num(if nums.length() == 0 { 0.0 } else { w6_min(nums) })
  }
  if op == "DSUM" {
    let mut total = 0.0
    for x in nums {
      total += x
    }
    return Value::Num(total)
  }
  if op == "DPRODUCT" {
    let mut product = 0.0
    if nums.length() > 0 {
      product = 1.0
      for x in nums {
        product *= x
      }
    }
    return Value::Num(product)
  }
  if op == "DAVERAGE" {
    if nums.length() == 0 {
      return Value::Err(XlError::Div0)
    }
    let mut total = 0.0
    for x in nums {
      total += x
    }
    return Value::Num(total / nums.length().to_double())
  }
  let population = op == "DSTDEVP" || op == "DVARP"
  if (!population && nums.length() < 2) || (population && nums.length() == 0) {
    return Value::Err(XlError::Div0)
  }
  let mut mean = 0.0
  for x in nums {
    mean += x
  }
  mean /= nums.length().to_double()
  let mut ss = 0.0
  for x in nums {
    let d = x - mean
    ss += d * d
  }
  let variance = ss /
    (if population {
      nums.length().to_double()
    } else {
      (nums.length() - 1).to_double()
    })
  if op == "DSTDEV" || op == "DSTDEVP" {
    Value::Num(variance.sqrt())
  } else {
    Value::Num(variance)
  }
}

///|
fn fn_daverage(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DAVERAGE")
}

///|
fn fn_dcount(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DCOUNT")
}

///|
fn fn_dcounta(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DCOUNTA")
}

///|
fn fn_dget(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DGET")
}

///|
fn fn_dmax(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DMAX")
}

///|
fn fn_dmin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DMIN")
}

///|
fn fn_dproduct(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DPRODUCT")
}

///|
fn fn_dstdev(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DSTDEV")
}

///|
fn fn_dstdevp(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DSTDEVP")
}

///|
fn fn_dsum(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DSUM")
}

///|
fn fn_dvar(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DVAR")
}

///|
fn fn_dvarp(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w6_database(w6_values(args), "DVARP")
}

///|
fn w6_url_safe(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 65 && n <= 90) ||
  (n >= 97 && n <= 122) ||
  (n >= 48 && n <= 57) ||
  c == '-' ||
  c == '_' ||
  c == '.' ||
  c == '~'
}

///|
fn w6_hex_byte(n : Int32) -> String {
  let digits = "0123456789ABCDEF"
  digits.substring(start=n / 16, end=n / 16 + 1) +
  digits.substring(start=n % 16, end=n % 16 + 1)
}

///|
fn w6_utf8_char(c : Char, out : (String) -> Unit) -> Unit {
  let cp = c.to_int()
  if cp < 0x80 {
    out(if w6_url_safe(c) { c.to_string() } else { "%" + w6_hex_byte(cp) })
  } else if cp < 0x800 {
    out("%" + w6_hex_byte(0xC0 | (cp >> 6)))
    out("%" + w6_hex_byte(0x80 | (cp & 0x3F)))
  } else if cp < 0x10000 {
    out("%" + w6_hex_byte(0xE0 | (cp >> 12)))
    out("%" + w6_hex_byte(0x80 | ((cp >> 6) & 0x3F)))
    out("%" + w6_hex_byte(0x80 | (cp & 0x3F)))
  } else {
    out("%" + w6_hex_byte(0xF0 | (cp >> 18)))
    out("%" + w6_hex_byte(0x80 | ((cp >> 12) & 0x3F)))
    out("%" + w6_hex_byte(0x80 | ((cp >> 6) & 0x3F)))
    out("%" + w6_hex_byte(0x80 | (cp & 0x3F)))
  }
}

///|
fn fn_encodeurl(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let s = match to_text(scalarize(args[0]())) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let mut out = ""
  for c in s.iter() {
    w6_utf8_char(c, (part : String) => out = out + part)
  }
  Value::Text(out)
}

// A small deterministic XML tree sufficient for FILTERXML's local behavior.
// The parser rejects malformed markup rather than repairing it.

///|
struct W6XmlNode {
  name : String
  children : Array[W6XmlNode]
  text : String
}

///|
fn w6_xml_space(c : Char) -> Bool {
  c == ' ' || c == '\t' || c == '\n' || c == '\r'
}

///|
fn w6_xml_name_char(c : Char) -> Bool {
  @value.is_ascii_letter(c) ||
  @value.is_ascii_digit(c) ||
  c == '_' ||
  c == ':' ||
  c == '-' ||
  c == '.'
}

///|
fn w6_xml_read_name(chars : Array[Char], start : Int32) -> (String, Int32) {
  let mut i = start
  while i < chars.length() && w6_xml_name_char(chars[i]) {
    i += 1
  }
  (String::from_array(chars[start:i]), i)
}

///|
fn w6_parse_int(s : String) -> Int32? {
  let chars = Array::from_iter(s.iter())
  if chars.length() == 0 {
    return None
  }
  let mut i = 0
  let mut sign = 1
  if chars[0] == '-' {
    sign = -1
    i = 1
  } else if chars[0] == '+' {
    i = 1
  }
  if i == chars.length() {
    return None
  }
  let mut value = 0
  while i < chars.length() {
    let c = chars[i]
    if !@value.is_ascii_digit(c) {
      return None
    }
    value = value * 10 + (c.to_int() - 48)
    i += 1
  }
  Some(sign * value)
}

///|
fn w6_xml_entity(chars : Array[Char], start : Int32) -> (String, Int32)? {
  let mut i = start
  while i < chars.length() && chars[i] != ';' {
    i += 1
  }
  if i >= chars.length() {
    return None
  }
  let key = String::from_array(chars[start + 1:i])
  let value = match key {
    "lt" => "<"
    "gt" => ">"
    "amp" => "&"
    "quot" => "\""
    "apos" => "'"
    _ =>
      if key.starts_with("#x") || key.starts_with("#X") {
        let mut cp = 0
        for c in key.substring(start=2).iter() {
          let n = c.to_int()
          let d = if n >= 48 && n <= 57 {
            n - 48
          } else if n >= 65 && n <= 70 {
            n - 55
          } else if n >= 97 && n <= 102 {
            n - 87
          } else {
            return None
          }
          cp = cp * 16 + d
        }
        match cp.to_char() {
          Some(c) => c.to_string()
          None => return None
        }
      } else if key.starts_with("#") {
        match w6_parse_int(key.substring(start=1)) {
          Some(cp) =>
            match cp.to_char() {
              Some(c) => c.to_string()
              None => return None
            }
          None => return None
        }
      } else {
        return None
      }
  }
  Some((value, i + 1))
}

///|
fn w6_xml_text(chars : Array[Char], start : Int32, stop : Int32) -> String? {
  let mut out = ""
  let mut i = start
  while i < stop {
    if chars[i] == '&' {
      let (entity, next) = match w6_xml_entity(chars, i) {
        Some(v) => v
        None => return None
      }
      out += entity
      i = next
    } else {
      out += chars[i].to_string()
      i += 1
    }
  }
  Some(out)
}

///|
fn w6_xml_node(
  chars : Array[Char],
  start : Int32,
) -> Result[(W6XmlNode, Int32), XlError] {
  if start >= chars.length() || chars[start] != '<' {
    return Err(XlError::Value)
  }
  let (name, pos) = w6_xml_read_name(chars, start + 1)
  let mut i = pos
  if name.length() == 0 {
    return Err(XlError::Value)
  }
  let mut quote = '\u{0}'
  while i < chars.length() {
    let c = chars[i]
    if quote != '\u{0}' {
      if c == quote {
        quote = '\u{0}'
      }
    } else if c == '\'' || c == '"' {
      quote = c
    } else if c == '>' {
      i += 1
      break
    }
    i += 1
  }
  if i > chars.length() || quote != '\u{0}' || chars[i - 1] != '>' {
    return Err(XlError::Value)
  }
  if i >= 2 && chars[i - 2] == '/' {
    return Ok(({ name, children: [], text: "", }, i))
  }
  let children : Array[W6XmlNode] = []
  let mut text = ""
  while i < chars.length() {
    if chars[i] == '<' {
      if i + 1 < chars.length() && chars[i + 1] == '/' {
        let (close, next) = w6_xml_read_name(chars, i + 2)
        if close != name {
          return Err(XlError::Value)
        }
        let mut j = next
        while j < chars.length() && w6_xml_space(chars[j]) {
          j += 1
        }
        if j >= chars.length() || chars[j] != '>' {
          return Err(XlError::Value)
        }
        return Ok(({ name, children, text, }, j + 1))
      }
      if i + 3 < chars.length() &&
        chars[i + 1] == '!' &&
        chars[i + 2] == '-' &&
        chars[i + 3] == '-' {
        let mut j = i + 4
        while j + 2 < chars.length() &&
              !(chars[j] == '-' && chars[j + 1] == '-' && chars[j + 2] == '>') {
          j += 1
        }
        if j + 2 >= chars.length() {
          return Err(XlError::Value)
        }
        i = j + 3
        continue
      }
      if i + 8 < chars.length() &&
        String::from_array(chars[i + 2:i + 9]) == "[CDATA[" {
        let mut j = i + 9
        while j + 2 < chars.length() &&
              !(chars[j] == ']' && chars[j + 1] == ']' && chars[j + 2] == '>') {
          j += 1
        }
        if j + 2 >= chars.length() {
          return Err(XlError::Value)
        }
        text += String::from_array(chars[i + 9:j])
        i = j + 3
        continue
      }
      if i + 1 < chars.length() && chars[i + 1] == '?' {
        let mut j = i + 2
        while j + 1 < chars.length() &&
              !(chars[j] == '?' && chars[j + 1] == '>') {
          j += 1
        }
        if j + 1 >= chars.length() {
          return Err(XlError::Value)
        }
        i = j + 2
        continue
      }
      let (child, next) = match w6_xml_node(chars, i) {
        Ok(v) => v
        Err(e) => return Err(e)
      }
      children.push(child)
      i = next
    } else {
      let mut j = i
      while j < chars.length() && chars[j] != '<' {
        j += 1
      }
      let part = match w6_xml_text(chars, i, j) {
        Some(v) => v
        None => return Err(XlError::Value)
      }
      text += part
      i = j
    }
  }
  Err(XlError::Value)
}

///|
fn w6_xml_parse(s : String) -> Result[W6XmlNode, XlError] {
  let chars = Array::from_iter(s.iter())
  let mut i = 0
  while i < chars.length() && w6_xml_space(chars[i]) {
    i += 1
  }
  if i + 1 < chars.length() && chars[i] == '<' && chars[i + 1] == '?' {
    let mut j = i + 2
    while j + 1 < chars.length() && !(chars[j] == '?' && chars[j + 1] == '>') {
      j += 1
    }
    if j + 1 >= chars.length() {
      return Err(XlError::Value)
    }
    i = j + 2
  }
  while i < chars.length() && w6_xml_space(chars[i]) {
    i += 1
  }
  let (root, next) = match w6_xml_node(chars, i) {
    Ok(v) => v
    Err(e) => return Err(e)
  }
  i = next
  while i < chars.length() && w6_xml_space(chars[i]) {
    i += 1
  }
  if i != chars.length() {
    return Err(XlError::Value)
  }
  Ok(root)
}

///|
fn w6_xml_select(root : W6XmlNode, path : String) -> W6XmlNode? {
  if !path.starts_with("/") || path == "/" {
    return None
  }
  let mut nodes = [root]
  let mut first_segment = true
  for part in path.substring(start=1).split("/") {
    let segment = part.to_string()
    if segment.length() == 0 {
      return None
    }
    let mut name = segment
    let mut index = 1
    if segment.ends_with("]") {
      let open = match segment.find("[") {
        Some(i) => i
        None => return None
      }
      name = segment.substring(start=0, end=open)
      index = match
        w6_parse_int(
          segment.substring(start=open + 1, end=segment.length() - 1),
        ) {
        Some(v) => v
        None => return None
      }
      if index < 1 {
        return None
      }
    }
    let selected : Array[W6XmlNode] = []
    if first_segment &&
      nodes.length() == 1 &&
      nodes[0].name == name &&
      index == 1 {
      // An absolute XPath starts at the document root; do not look for a
      // second child with the same name before descending into its contents.
      selected.push(nodes[0])
    } else {
      for parent in nodes {
        let mut seen = 0
        for child in parent.children {
          if child.name == name {
            seen += 1
            if seen == index {
              selected.push(child)
            }
          }
        }
      }
    }
    first_segment = false
    if selected.length() == 0 {
      return None
    }
    nodes = selected
  }
  Some(nodes[0])
}

///|
fn w6_xml_content(node : W6XmlNode) -> String {
  if node.children.length() == 0 {
    return node.text
  }
  let mut out = node.text
  for child in node.children {
    out += w6_xml_content(child)
  }
  out
}

///|
fn fn_filterxml(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let xml = match to_text(scalarize(args[0]())) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let path = match to_text(scalarize(args[1]())) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let root = match w6_xml_parse(xml) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let node = match w6_xml_select(root, path) {
    Some(v) => v
    None => return Value::Err(XlError::Value)
  }
  let text = w6_xml_content(node).trim().to_string()
  if text == "" {
    return Value::Err(XlError::Value)
  }
  match parse_excel_number(text) {
    Ok(d) => Value::Num(d)
    Err(_) => Value::Text(text)
  }
}

///|
fn fn_hyperlink(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let target = match to_text(scalarize(args[0]())) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if args.length() == 1 {
    Value::Text(target)
  } else {
    match to_text(scalarize(args[1]())) {
      Ok(v) => Value::Text(v)
      Err(e) => Value::Err(e)
    }
  }
}

// Host-only successes require caller-injected services. Missing resources keep
// the deterministic Excel offline error, while web/pivot injections stay pure.

///|
fn w6_pivot_item_equal(cell : Value, item : Value) -> Bool {
  match (cell, item) {
    (Text(a), Text(b)) => a.compare_ignore_ascii_case(b) == 0
    (Num(a), Num(b)) => a == b
    (Bool(a), Bool(b)) => a == b
    _ => false
  }
}

///|
fn fn_getpivotdata(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  let data_field = match vals[0] {
    Err(e) => return Value::Err(e)
    _ =>
      match to_text(scalarize(vals[0])) {
        Ok(s) => s
        Err(_) => return Value::Err(XlError::Ref)
      }
  }
  let (sheet, row, col) = match vals[1] {
    Err(e) => return Value::Err(e)
    Range(r) =>
      if r.is_union() || !r.is_ref {
        return Value::Err(XlError::Ref)
      } else {
        (r.sheet, r.origin_row, r.origin_col)
      }
    _ => return Value::Err(XlError::Ref)
  }
  let services = match ctx.grid.host_services {
    Some(s) => s
    None => return Value::Err(XlError::Ref)
  }
  let mut selected : PivotCacheDef? = None
  for cache in services.pivot_caches {
    if cache.sheet == sheet &&
      row >= cache.anchor.row &&
      row < cache.anchor.row + cache.rows &&
      col >= cache.anchor.col &&
      col < cache.anchor.col + cache.cols {
      selected = Some(cache)
      break
    }
  }
  let cache = match selected {
    Some(c) => c
    None => return Value::Err(XlError::Ref)
  }
  if data_field.compare_ignore_ascii_case(cache.data_field) != 0 &&
    data_field.compare_ignore_ascii_case(cache.caption) != 0 {
    return Value::Err(XlError::Ref)
  }
  if (vals.length() - 2) % 2 != 0 {
    return Value::Err(XlError::Ref)
  }
  let filters : Array[(Int32, Value)] = []
  let mut i = 2
  while i < vals.length() {
    let field_name = match vals[i] {
      Err(_) => return Value::Err(XlError::Ref)
      _ =>
        match to_text(scalarize(vals[i])) {
          Ok(name) => name
          Err(_) => return Value::Err(XlError::Ref)
        }
    }
    let item = match vals[i + 1] {
      Err(_) => return Value::Err(XlError::Ref)
      Num(_) | Text(_) | Bool(_) => vals[i + 1]
      _ => return Value::Err(XlError::Ref)
    }
    let mut field_index = -1
    for j in 0..<cache.fields.length() {
      let field = cache.fields[j]
      if field.name.compare_ignore_ascii_case(field_name) == 0 &&
        (field.role == "row" || field.role == "column" || field.role == "page") {
        field_index = j
        break
      }
    }
    if field_index < 0 {
      return Value::Err(XlError::Ref)
    }
    filters.push((field_index, item))
    i += 2
  }
  let mut data_index = -1
  for j in 0..<cache.fields.length() {
    if cache.fields[j].name.compare_ignore_ascii_case(cache.data_field) == 0 {
      data_index = j
      break
    }
  }
  if data_index < 0 {
    return Value::Err(XlError::Ref)
  }
  let numbers : Array[Double] = []
  let mut matched_rows = 0
  for source_index in 1..<cache.source.length() {
    let source_row = cache.source[source_index]
    if source_row.length() <= data_index {
      continue
    }
    let mut matches = true
    for (field_index, item) in filters {
      if field_index >= source_row.length() ||
        !w6_pivot_item_equal(source_row[field_index], item) {
        matches = false
        break
      }
    }
    if matches {
      matched_rows += 1
      match source_row[data_index] {
        Num(d) if d.is_finite() => numbers.push(d)
        _ => ()
      }
    }
  }
  if matched_rows == 0 {
    return Value::Err(XlError::Ref)
  }
  if numbers.length() == 0 &&
    cache.aggregation != "sum" &&
    cache.aggregation != "count" {
    return Value::Err(XlError::Ref)
  }
  let answer = match cache.aggregation {
    "count" => numbers.length().to_double()
    "sum" =>
      if numbers.length() == 0 {
        0.0
      } else {
        let mut total = 0.0
        for d in numbers {
          total += d
        }
        total
      }
    "average" =>
      if numbers.length() == 0 {
        return Value::Err(XlError::Ref)
      } else {
        let mut total = 0.0
        for d in numbers {
          total += d
        }
        total / numbers.length().to_double()
      }
    "min" => w6_min(numbers)
    "max" => w6_max(numbers)
    _ => return Value::Err(XlError::Ref)
  }
  w6_num_value(Ok(answer))
}

///|
fn fn_webservice(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let url = match to_text(scalarize(vals[0])) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  match ctx.grid.host_services {
    Some(services) =>
      match services.web_responses.get(url) {
        Some(response) => Value::Text(response)
        None => Value::Err(XlError::Value)
      }
    None => Value::Err(XlError::Value)
  }
}

///|
fn fn_cubekpimember(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_cubemember(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_cubememberproperty(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_cuberankedmember(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_cubeset(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_cubesetcount(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_cubevalue(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_call(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_register_id(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_rtd(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::NA)
}

///|
fn fn_stockhistory(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  if args.length() < 3 {
    return Value::Err(XlError::Value)
  }
  if args.length() == 3 {
    let valid = match (vals[0], vals[1], vals[2]) {
      (Text(symbol), Num(start), Num(end)) =>
        symbol != "" && start.is_finite() && end.is_finite()
      _ => false
    }
    if valid {
      Value::Err(XlError::GettingData)
    } else {
      Value::Err(XlError::Value)
    }
  } else {
    Value::Err(XlError::Value)
  }
}

///|
fn fn_image(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w6_values(args)
  if w6_arg_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let source = match to_text(scalarize(vals[0])) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  if source == "" ||
    args.length() >= 2 ||
    (!source.has_prefix("http://") && !source.has_prefix("https://")) {
    Value::Err(XlError::Value)
  } else {
    Value::Err(XlError::Blocked)
  }
}
