// M10 W6: compatibility distributions, database aggregates and deterministic
// local/web-text helpers. Numerical kernels are self-contained so the engine
// remains pure and performs no host, network, COM or filesystem operations.

///|
let w6_tiny : Double = 1.0e-300

///|
let w6_eps : Double = 3.0e-15

///|
let w6_pi : Double = 3.141592653589793238462643383279502884

///|
let w6_ln2 : Double = 0.693147180559945309417232121458176568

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
  let r = x - n.to_double() * w6_ln2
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
  if x <= 0.0 || x.is_nan() {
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
  let mut out = 0.0
  for i in 0..<kk {
    out = out + w6_ln((n - i).to_double()) - w6_ln((i + 1).to_double())
  }
  out
}

// Regularized incomplete gamma P(a,x), using a series near the origin and
// Lentz's continued fraction in the upper tail.

///|
fn w6_gamma_p(a : Double, x : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  let log_front = -x + a * w6_ln(x) - w6_log_gamma(a)
  if x < a + 1.0 {
    let mut term = 1.0 / a
    let mut sum = term
    let mut ap = a
    for _ in 1..<1000 {
      ap += 1.0
      term *= x / ap
      sum += term
      if term.abs() <= sum.abs() * w6_eps {
        break
      }
    }
    return sum * w6_exp(log_front)
  }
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
  1.0 - w6_exp(log_front) * h
}

///|
fn w6_gamma_q(a : Double, x : Double) -> Double {
  if x <= 0.0 {
    return 1.0
  }
  1.0 - w6_gamma_p(a, x)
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
    return 0.0
  }
  w6_gamma_q(0.5, x * x / 2.0) / 2.0
}

///|
fn w6_normal_cdf(z : Double) -> Double {
  if z >= 0.0 {
    1.0 - w6_normal_q(z)
  } else {
    w6_normal_q(z)
  }
}

///|
fn w6_normal_inverse(p : Double) -> Double {
  if p <= 0.0 || p >= 1.0 {
    return 0.0 / 0.0
  }
  if p > 0.5 {
    return -w6_normal_inverse(1.0 - p)
  }
  let mut lo = -40.0
  let mut hi = 0.0
  for _ in 0..<180 {
    let mid = (lo + hi) / 2.0
    if w6_normal_cdf(mid) < p {
      lo = mid
    } else {
      hi = mid
    }
  }
  (lo + hi) / 2.0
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
    return if k == n { 1.0 } else { 0.0 }
  }
  w6_exp(
    w6_log_choose(n, k) +
    k.to_double() * w6_ln(p) +
    (n - k).to_double() * w6_ln(1.0 - p),
  )
}

///|
fn w6_binomial_cdf(k : Int32, n : Int32, p : Double) -> Double {
  if k < 0 {
    return 0.0
  }
  if k >= n {
    return 1.0
  }
  let mut sum = 0.0
  for i in 0..<=k {
    sum += w6_binomial_pmf(i, n, p)
  }
  if sum > 1.0 {
    1.0
  } else {
    sum
  }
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
    Value::Num(w6_binomial_cdf(k, n, ns[2]))
  } else {
    Value::Num(w6_binomial_pmf(k, n, ns[2]))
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
  w6_num_value(Ok(2.0 * x))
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
  let rows = if a.length() == ar.cells.length() { ar.rows } else { 1 }
  let cols = if a.length() == ar.cells.length() { ar.cols } else { a.length() }
  let mut df = (rows - 1) * (cols - 1)
  if df < 1 {
    df = 1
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
  if p < 0.0 || p > 1.0 || alpha < 0.0 || alpha > 1.0 {
    return Value::Err(XlError::Num)
  }
  let mut lo = 0
  let mut hi = n
  while lo < hi {
    let mid = lo + (hi - lo) / 2
    if w6_binomial_cdf(mid, n, p) < alpha {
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
        (x : Double) => 1.0 - w6_f_survival(x, d1, d2),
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
  let tail = w6_f_survival(
    f,
    (a.length() - 1).to_double(),
    (b.length() - 1).to_double(),
  )
  let p = 2.0 * (if tail < 0.5 { tail } else { 1.0 - tail })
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
  w6_exp(
    (a - 1.0) * w6_ln(x / scale) - x / scale - w6_log_gamma(a) - w6_ln(scale),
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
  let a = ns[1].trunc()
  if ns[0] < 0.0 || a < 1.0 || ns[2] <= 0.0 {
    return Value::Err(XlError::Num)
  }
  if !cumulative && ns[0] == 0.0 {
    return Value::Err(XlError::Num)
  }
  Value::Num(
    if cumulative {
      w6_gamma_p(a, ns[0] / ns[2])
    } else {
      w6_gamma_pdf(ns[0], a, ns[2])
    },
  )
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
  let a = ns[1].trunc()
  if ns[0] < 0.0 || ns[0] >= 1.0 || a < 1.0 || ns[2] <= 0.0 {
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
  Value::Num(w6_normal_cdf((w6_ln(ns[0]) - ns[1]) / ns[2]))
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
  let logp = w6_log_choose(f + r - 1, f) +
    r.to_double() * w6_ln(ns[2]) +
    f.to_double() * w6_ln(1.0 - ns[2])
  Value::Num(w6_exp(logp))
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
  Value::Num(
    if cumulative {
      w6_normal_cdf(z)
    } else {
      w6_exp(-0.5 * z * z) / ((2.0 * w6_pi).sqrt() * ns[2])
    },
  )
}

///|
fn fn_normsdist(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match w6_num(args[0]()) {
    Ok(z) => Value::Num(w6_normal_cdf(z))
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
  let k = match w6_valid_int(vals[0], 0) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let mean = match w6_num(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let cumulative = match w6_bool(vals[2]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if mean < 0.0 {
    return Value::Err(XlError::Num)
  }
  if mean == 0.0 {
    return Value::Num(if k == 0 { 1.0 } else { 0.0 })
  }
  if cumulative {
    Value::Num(w6_gamma_p((k + 1).to_double(), mean))
  } else {
    Value::Num(
      w6_exp(
        -mean + k.to_double() * w6_ln(mean) - w6_log_gamma((k + 1).to_double()),
      ),
    )
  }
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
  let a = match w6_numeric_cells(vals[0]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  let b = match w6_numeric_cells(vals[1]) {
    Ok(v) => v
    Err(e) => return Value::Err(e)
  }
  if a.length() < 2 || b.length() < 2 {
    return Value::Err(XlError::NA)
  }
  if kind == 1 {
    if a.length() != b.length() {
      return Value::Err(XlError::NA)
    }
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
    let mut ss = 0.0
    for x in nums {
      ss += (x - mean) * (x - mean)
    }
    (ss / nums.length().to_double()).sqrt()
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
  for c in 0..<criteria.cols {
    let name = match scalarize(criteria.cells[c]) {
      Text(s) => s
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
  }
  let groups : Array[Array[(Int32, Criteria)]] = []
  for r in 1..<criteria.rows {
    let pairs : Array[(Int32, Criteria)] = []
    for c in 0..<criteria.cols {
      let crit = match criteria.cells[r * criteria.cols + c] {
        Err(_) => return Err(XlError::Value)
        v => parse_criteria(v)
      }
      pairs.push((cols[c], crit))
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

// Host-dependent functions deliberately expose only deterministic offline
// errors. They never simulate a connection, add-in, pivot cache or web success.
// IMAGE's #BLOCKED! and STOCKHISTORY's #GETTING_DATA probe sentinels have no
// shared XlError representation yet; those two use #VALUE! as the offline
// fallback rather than returning text or fabricating host data.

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
  Value::Err(XlError::NA)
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
fn fn_webservice(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_stockhistory(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_image(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Value)
}

///|
fn fn_getpivotdata(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Err(XlError::Ref)
}
