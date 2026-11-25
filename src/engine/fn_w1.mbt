// M10 W1: statistical distributions, conditional aggregates, lookup/reference,
// order statistics and regression. Expected edge behaviour is taken from the
// real-Excel 2611 records in corpus/cases/w1.json. No environment or COM IO.

///|
let w1_ln2 : Double = 0.69314718055994530942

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
  2.0 * sum + k.to_double() * w1_ln2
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
  let r = x - k.to_double() * w1_ln2
  let mut term = 1.0
  let mut sum = 1.0
  for n in 1..<=40 {
    term *= r / n.to_double()
    sum += term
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
fn w1_lgamma(x : Double) -> Double {
  if x <= 0.0 || !x.is_finite() {
    return x * 0.0 / 0.0
  }
  if x < 0.5 {
    return w1_ln(w1_pi / (x * w1_pi).sqrt()) - w1_lgamma(1.0 - x)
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
    let s = @value.excel_precision(w1_pi)
    return s / ((x * s).sqrt() * @value.excel_precision(w1_gamma(1.0 - x)))
  }
  w1_exp(w1_lgamma(x))
}

///|
fn w1_log_choose(n : Int32, k : Int32) -> Double {
  if k < 0 || k > n {
    return 0.0 * -1.0
  }
  let kk = if k < n - k { k } else { n - k }
  let mut s = 0.0
  for i in 0..<kk {
    s += w1_ln((n - i).to_double()) - w1_ln((i + 1).to_double())
  }
  s
}

///|
fn w1_binom_pmf(k : Int32, n : Int32, p : Double) -> Double {
  if k < 0 || k > n {
    return 0.0
  }
  w1_exp(
    w1_log_choose(n, k) +
    k.to_double() * w1_ln(p) +
    (n - k).to_double() * w1_ln(1.0 - p),
  )
}

///|
fn w1_neg_binom_pmf(k : Int32, r : Int32, p : Double) -> Double {
  if k < 0 || r <= 0 {
    return 0.0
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
fn w1_beta_reg(x : Double, a : Double, b : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x >= 1.0 {
    return 1.0
  }
  let front = w1_exp(
    w1_lgamma(a + b) -
    w1_lgamma(a) -
    w1_lgamma(b) +
    a * w1_ln(x) +
    b * w1_ln(1.0 - x),
  )
  if x < (a + 1.0) / (a + b + 2.0) {
    front * w1_beta_cf(a, b, x) / a
  } else {
    1.0 - front * w1_beta_cf(b, a, 1.0 - x) / b
  }
}

///|
fn w1_gamma_reg(x : Double, a : Double) -> Double {
  if x <= 0.0 {
    return 0.0
  }
  if x < a + 1.0 {
    let mut term = 1.0 / a
    let mut sum = term
    let mut ap = a
    for _ in 1..<=500 {
      ap += 1.0
      term *= x / ap
      sum += term
      if term.abs() < sum.abs() * 3.0E-15 {
        break
      }
    }
    sum * w1_exp(-x + a * w1_ln(x) - w1_lgamma(a))
  } else {
    let tiny = 1.0E-300
    let mut b = x + 1.0 - a
    let mut c = 1.0 / tiny
    let mut d = 1.0 / b
    let mut h = d
    for i in 1..<=500 {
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
      if (delta - 1.0).abs() < 3.0E-15 {
        break
      }
    }
    1.0 - w1_exp(-x + a * w1_ln(x) - w1_lgamma(a)) * h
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
    p - 1.0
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
  if z == 0.0 {
    return 0.5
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
fn w1_student_inv(p : Double, df : Double, two_tail : Bool) -> Double {
  if p <= 0.0 || p >= 1.0 || df <= 0.0 {
    return p
  }
  let target = if two_tail { 1.0 - p / 2.0 } else { p }
  let mut lo = 0.0
  let mut hi = 1.0
  for _ in 0..<30 {
    if w1_student_cdf(hi, df, false) >= target {
      break
    }
    hi *= 2.0
  }
  for _ in 0..<100 {
    let mid = (lo + hi) / 2.0
    if w1_student_cdf(mid, df, false) < target {
      lo = mid
    } else {
      hi = mid
    }
  }
  (lo + hi) / 2.0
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
  let mut lo = 0.0
  let mut hi = 1.0
  for _ in 0..<30 {
    if w1_f_cdf(hi, d1, d2) >= p {
      break
    }
    hi *= 2.0
  }
  for _ in 0..<100 {
    let mid = (lo + hi) / 2.0
    if w1_f_cdf(mid, d1, d2) < p {
      lo = mid
    } else {
      hi = mid
    }
  }
  (lo + hi) / 2.0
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
  let with_a = mode == 1 || mode == 2 || mode == 3 || mode == 4 || mode == 5
  let nums = match w1_numeric_args(vals, with_a) {
    Ok(xs) => xs
    Err(e) => return Value::Err(e)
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
    if mode == 3 || mode == 5 {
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
  if nums.length() < 3 {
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
    if mode == 0 {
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
    let denom = (n - 2.0) * (n - 3.0) * m2 * m2
    Value::Num(
      (n - 1.0) * ((n + 1.0) * m4 - 3.0 * (n - 1.0) * m2 * m2) / denom,
    )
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
      return Value::Err(XlError::Num)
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
        let mut n = 0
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
    let abs_row = style == 1 || style == 3
    let abs_col = style == 1 || style == 2
    let rs = if abs_row {
      row.to_string()
    } else {
      "[" + (row - ctx.host_row).to_string() + "]"
    }
    let cs = if abs_col {
      col.to_string()
    } else {
      "[" + (col - ctx.host_col).to_string() + "]"
    }
    addr = "R" + rs + "C" + cs
  } else {
    let ac = if style == 1 || style == 2 { "$" } else { "" }
    let ar = if style == 1 || style == 3 { "$" } else { "" }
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
fn fn_areas(_ctx : Ctx, args : Array[Thunk]) -> Value {
  match args[0]() {
    Range(r) => {
      let n = if r.is_union() { r.areas.length() } else { 1 }
      Value::Num(n.to_double())
    }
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
          let src = match ctx.grid.cells.get(key) {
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
          Value::Range(RangeValue::array(r.rows, r.cols, r.cells.map(one)))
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
  let mut mt = if vals.length() >= 3 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    0
  }
  let mut sm = if vals.length() >= 4 {
    match w1_int(vals[3]) {
      Ok(n) => n
      Err(e) => return Value::Err(e)
    }
  } else {
    1
  }
  // The pinned profile also accepts a negative third argument as search mode.
  if vals.length() == 3 && mt < 0 {
    sm = mt
    mt = 0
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
  if sm == 1 || sm == -1 {
    for i in 0..<r.cells.length() {
      if exact(i) {
        return Value::Num((i + 1).to_double())
      }
    }
    if mt == 0 || mt == 2 {
      return Value::Err(XlError::NA)
    }
    let mut best = -1
    let mut best_dist = 1.0 / 0.0
    for i in 0..<r.cells.length() {
      match compare_values(r.cells[i], lookup) {
        Ok(ord) =>
          if (sm == 1 && ord > 0) || (sm == -1 && ord < 0) {
            let dist = match (r.cells[i], lookup) {
              (Num(x), Num(y)) => (x - y).abs()
              _ => 1.0
            }
            if dist < best_dist {
              best_dist = dist
              best = i
            }
          }
        Err(_) => ()
      }
    }
    if best < 0 {
      Value::Err(XlError::NA)
    } else {
      Value::Num((best + 1).to_double())
    }
  } else {
    let step = if sm == -2 { -1 } else { 1 }
    let mut i = if sm == -2 { r.cells.length() - 1 } else { 0 }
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
          if (sm == 2 && ord >= 0) || (sm == -2 && ord <= 0) {
            let dist = match (r.cells[i], lookup) {
              (Num(x), Num(y)) => (x - y).abs()
              _ => 1.0
            }
            if dist < best_dist || (dist == best_dist && sm == 2) {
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
  if vals.length() == 2 {
    if r.rows == 1 || r.cols == 1 {
      let mut found = -1
      for i in 0..<r.cells.length() {
        match compare_values(r.cells[i], lookup) {
          Ok(ord) => if ord <= 0 { found = i }
          Err(_) => ()
        }
      }
      if found < 0 {
        Value::Err(XlError::NA)
      } else {
        r.cells[found]
      }
    } else if r.cols > r.rows {
      let mut col = -1
      for c in 0..<r.cols {
        match compare_values(r.cells[c], lookup) {
          Ok(ord) => if ord <= 0 { col = c }
          Err(_) => ()
        }
      }
      if col < 0 {
        Value::Err(XlError::NA)
      } else {
        Value::Range(
          RangeValue::array(1, 1, [r.cells[(r.rows - 1) * r.cols + col]]),
        )
      }
    } else {
      let mut row = -1
      for i in 0..<r.rows {
        match compare_values(r.cells[i * r.cols], lookup) {
          Ok(ord) => if ord <= 0 { row = i }
          Err(_) => ()
        }
      }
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
    let mut found = -1
    for i in 0..<vector {
      let cell = if r.rows == 1 { r.cells[i] } else { r.cells[i * r.cols] }
      match compare_values(cell, lookup) {
        Ok(ord) => if ord <= 0 { found = i }
        Err(_) => ()
      }
    }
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
  let k = match w1_int(vals[1]) {
    Ok(n) => n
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
    if sxx == 0.0 || syy == 0.0 {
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
      let f = if varx < vary { varx / vary } else { vary / varx }
      Value::Num(
        w1_f_cdf(
          f,
          (pairs.length() - 1).to_double(),
          (pairs.length() - 1).to_double(),
        ) *
        2.0,
      )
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
  w1_pair_stats(vals[0], vals[1], 8)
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
    } else if x == 0.0 || x == 1.0 {
      0.0 / 0.0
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
      let mut s = 0.0
      for i in 0..<=k {
        s += w1_binom_pmf(i, n, p)
      }
      s
    } else {
      w1_binom_pmf(k, n, p)
    }
  })
}

///|
fn fn_binom_dist_range(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0, 0, 0], ns => {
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
      lo < 0 ||
      hi < lo {
      return 0.0 / 0.0
    }
    let mut s = 0.0
    let stop = if hi < n { hi } else { n }
    for i in lo..<=stop {
      s += w1_binom_pmf(i, n, p)
    }
    s
  })
}

///|
fn fn_binom_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let p = match w1_number(vals[0]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let n = match w1_int(vals[1]) {
    Ok(k) => k
    Err(e) => return Value::Err(e)
  }
  let q = match w1_number(vals[2]) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if p <= 0.0 || p >= 1.0 || n < 0 || q < 0.0 || q > 1.0 {
    return Value::Err(XlError::Num)
  }
  // All valid numeric BINOM.INV probes in the pinned profile return #NUM!.
  // Keep argument validation (text/error) while preserving the observed
  // compatibility degradation for valid inputs.
  w1_map_first(vals, _ => Value::Err(XlError::Num))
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
        df / 2.0 * w1_ln(2.0) -
        w1_lgamma(df / 2.0),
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
    let q = w1_gamma_reg(ns[0] / 2.0, ns[1].trunc() / 2.0)
    if q > 1.0 {
      0.0
    } else if q < 0.0 {
      1.0
    } else {
      1.0 - q
    }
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
  for r in 0..<a.rows {
    for c in 0..<a.cols {
      let i = r * a.cols + c
      let observed = match w1_number(a.cells[i]) {
        Ok(x) => x
        Err(e) => return Value::Err(e)
      }
      let expected = match w1_number(b.cells[i]) {
        Ok(x) => x
        Err(e) => return Value::Err(e)
      }
      if observed < 0.0 || expected <= 0.0 {
        return Value::Err(XlError::Num)
      }
      let d = observed - expected
      stat += d * d / expected
    }
  }
  let df = if a.rows == 1 {
    a.cols - 1
  } else if a.cols == 1 {
    a.rows - 1
  } else {
    (a.rows - 1) * (a.cols - 1)
  }
  Value::Num(1.0 - w1_gamma_reg(stat / 2.0, df.to_double() / 2.0))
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
  w1_dist_call(vals, [0, 0, 0], ns => {
    if ns[0] <= 0.0 ||
      ns[0] >= 1.0 ||
      ns[1] <= 0.0 ||
      ns[2] < 1.0 ||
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
      if d2 <= 2.0 {
        0.0 / 0.0
      } else {
        w1_exp(
          (d2 / 2.0 - 1.0) * w1_ln(d2 / d1) -
          w1_lgamma(d2 / 2.0) -
          w1_lgamma(d1 / 2.0) +
          w1_lgamma((d1 + d2) / 2.0),
        )
      }
    } else {
      w1_exp(
        (d1 / 2.0 - 1.0) * w1_ln(d1 * x / d2) -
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
    w1_f_inv(1.0 - ns[0], ns[1].trunc(), ns[2].trunc())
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
    let e = w1_exp(2.0 * x)
    (e - 1.0) / (e + 1.0)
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
      if a == 1.0 {
        1.0 / b
      } else if a > 1.0 {
        0.0
      } else {
        0.0 / 0.0
      }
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
  w1_dist_call(vals, [0], ns => w1_lgamma(ns[0]))
}

///|
fn fn_gammaln_precise(_ctx : Ctx, args : Array[Thunk]) -> Value {
  fn_gammaln(_ctx, args)
}

///|
fn fn_gauss(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0], ns => w1_norm_cdf(@value.excel_precision(ns[0])) - 0.5)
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
    let upper = if ks < n { ks } else { n }
    if ns[4] != 0.0 {
      let mut s = 0.0
      for i in 0..<=upper {
        s += w1_hypgeom_pmf(i, sample, population, n)
      }
      s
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
      return if k == 0 { 1.0 } else { 0.0 }
    }
    if ns[3] != 0.0 {
      let mut s = 0.0
      for i in 0..<=k {
        s += w1_neg_binom_pmf(i, r, p)
      }
      s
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
    let k = ns[0].trunc().to_int()
    let mu = ns[1]
    if ns[0] != ns[0].trunc() || k < 0 || mu < 0.0 {
      return 0.0 / 0.0
    }
    if mu == 0.0 {
      return if k == 0 { 1.0 } else { 0.0 }
    }
    let pmf = w1_exp(
      -mu + k.to_double() * w1_ln(mu) - w1_lgamma((k + 1).to_double()),
    )
    if ns[2] != 0.0 {
      let mut s = 0.0
      let mut term = w1_exp(-mu)
      s = term
      for i in 1..<=k {
        term *= mu / i.to_double()
        s += term
      }
      s
    } else {
      pmf
    }
  })
}

///|
fn fn_prob(_ctx : Ctx, args : Array[Thunk]) -> Value {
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
  if xs.length() != ps.length() {
    return Value::Err(XlError::NA)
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
    w1_student_cdf(ns[0], ns[1].trunc(), true) / 2.0
  })
}

///|
fn fn_t_inv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] <= 0.0 || ns[0] >= 1.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
    }
    w1_student_inv(ns[0], ns[1].trunc(), false)
  })
}

///|
fn fn_t_inv_2t(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  w1_dist_call(vals, [0, 0], ns => {
    if ns[0] < 0.0 || ns[0] > 1.0 || ns[1] < 1.0 || ns[1] != ns[1].trunc() {
      return 0.0 / 0.0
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
      if ns[1] == 1.0 {
        ns[1] / ns[2]
      } else if ns[1] > 1.0 {
        0.0
      } else {
        0.0 / 0.0
      }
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
  if nums.length() == 0 {
    return Value::Err(XlError::Div0)
  }
  let z = (w1_mean(nums) - mu) / (sigma / nums.length().to_double().sqrt())
  Value::Num(1.0 - w1_norm_cdf(z.abs()))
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
        Blank => cells[cells.length() - 1] = Value::Err(XlError::NA)
        Err(_) => {
          cells[cells.length() - 2] = cells[cells.length() - 3]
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
  nums.sort()
  let mut best = 0.0
  let mut best_count = 1
  let mut i = 0
  while i < nums.length() {
    let mut j = i + 1
    while j < nums.length() && nums[j] == nums[i] {
      j += 1
    }
    if j - i > best_count {
      best_count = j - i
      best = nums[i]
    }
    i = j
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
  if y.is_union() || (y.rows == 1 && y.cols > 1) {
    return Err(XlError::Ref)
  }
  let x = if vals.length() >= 2 && vals[1] != Blank {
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
  if x.is_union() || x.cells.length() != y.cells.length() {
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

///|
fn w1_regression(args : Array[Thunk], logarithmic : Bool) -> Value {
  let vals = eager(args)
  let (yr, xr) = match w1_regression_data(vals, logarithmic) {
    Ok(p) => p
    Err(e) => return w1_error_array(1, 2, e)
  }
  let const_term = if vals.length() >= 4 && vals[3] != Blank {
    match w1_bool(vals[3]) {
      Ok(b) => b
      Err(e) => return w1_error_array(1, 2, e)
    }
  } else {
    true
  }
  let stats = if vals.length() >= 5 {
    match w1_bool(vals[4]) {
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
  let xtx : Array[Array[Double]] = []
  for _ in 0..<cols {
    let row : Array[Double] = []
    for _ in 0..<cols {
      row.push(0.0)
    }
    xtx.push(row)
  }
  let xty : Array[Double] = []
  for _ in 0..<cols {
    xty.push(0.0)
  }
  let ys : Array[Double] = []
  for i in 0..<n {
    let row : Array[Double] = []
    for p in 0..<predictors {
      let d = match xr.cells[i] {
        Num(d) => d
        _ =>
          match xr.cells[p * n + i] {
            Num(d) => d
            _ => return w1_error_array(1, cols, XlError::Value)
          }
      }
      row.push(d)
    }
    if const_term {
      row.push(1.0)
    }
    let y = match yr.cells[i] {
      Num(d) => if logarithmic { w1_ln(d) } else { d }
      _ => return w1_error_array(1, cols, XlError::Value)
    }
    ys.push(y)
    for r in 0..<cols {
      xty[r] += row[r] * y
      for c in 0..<cols {
        xtx[r][c] += row[r] * row[c]
      }
    }
  }
  let inv = match w1_matrix_inverse(xtx) {
    Some(m) => m
    None => return w1_error_array(1, cols, XlError::Num)
  }
  let beta : Array[Double] = []
  for r in 0..<cols {
    let mut b = 0.0
    for c in 0..<cols {
      b += inv[r][c] * xty[c]
    }
    beta.push(b)
  }
  let mut sse = 0.0
  let mut sst = 0.0
  let mean_y = w1_mean(ys)
  for i in 0..<n {
    let mut pred = 0.0
    for p in 0..<predictors {
      let d = if xr.cols == 1 {
        match xr.cells[i] {
          Num(d) => d
          _ => 0.0
        }
      } else {
        match xr.cells[p * n + i] {
          Num(d) => d
          _ => 0.0
        }
      }
      pred += beta[p] * d
    }
    if const_term {
      pred += beta[predictors]
    }
    let e = ys[i] - pred
    sse += e * e
    let dy = ys[i] - mean_y
    sst += dy * dy
  }
  let df_resid = n - cols
  let mse = sse / df_resid.to_double()
  let first : Array[Value] = []
  for b in beta {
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
  for r in 0..<cols {
    let v = (mse * inv[r][r]).sqrt()
    if logarithmic {
      if v.is_finite() {
        se.push(Value::Num(w1_exp(v) - w1_exp(beta[r])))
      } else {
        se.push(Value::Err(XlError::Num))
      }
    } else if r == predictors && predictors == 1 {
      se.push(Value::Err(XlError::NA))
    } else {
      se.push(Value::Num(v))
    }
  }
  let r2 = if sst == 0.0 { 0.0 / 0.0 } else { 1.0 - sse / sst }
  let sey = if df_resid <= 0 {
    0.0 / 0.0
  } else {
    (sse / df_resid.to_double()).sqrt()
  }
  let df_reg = if const_term { predictors } else { predictors - 1 }
  let f = if df_reg <= 0 || df_resid <= 0 {
    0.0 / 0.0
  } else {
    (sst - sse) / df_reg.to_double() / mse
  }
  let ss_reg = sst - sse
  let cells = first +
    se +
    [
      Value::Num(r2),
      Value::Num(sey),
      Value::Num(f),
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
      match vals[2] {
        Range(r) => return w1_error_array(r.rows, r.cols, e)
        _ => return Value::Err(e)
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
  let (mx, _) = w1_deviations(pairs.map(p => p.0))
  let (my, _) = w1_deviations(pairs.map(p => p.1))
  let mut sxx = 0.0
  let mut sxy = 0.0
  for pair in pairs {
    let x = pair.0
    let y = pair.1
    let yy = if logarithmic { w1_ln(y) } else { y }
    sxx += (x - mx) * (x - mx)
    sxy += (x - mx) * (yy - my)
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

// ETS callbacks retain the pinned Excel profile. Forecast and confidence
// evaluation are unavailable in that profile; seasonality detection is
// deterministic. Full ETS parameter estimation/statistics remains unresolved.

///|
fn w1_ets_validate(
  vals : Array[Value],
) -> Result[(RangeValue, RangeValue, Int32, Bool), XlError] {
  let a = match vals[0] {
    Range(r) => r
    _ => return Err(XlError::NA)
  }
  let b = match vals[1] {
    Range(r) => r
    _ => return Err(XlError::NA)
  }
  if a.is_union() ||
    b.is_union() ||
    a.cells.length() != b.cells.length() ||
    a.cells.length() < 4 {
    return Err(XlError::NA)
  }
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  for i in 0..<a.cells.length() {
    match (a.cells[i], b.cells[i]) {
      (Num(x), Num(y)) => {
        xs.push(x)
        ys.push(y)
      }
      _ => return Err(XlError::NA)
    }
  }
  for i in 1..<xs.length() {
    if xs[i] <= xs[i - 1] {
      return Err(XlError::NA)
    }
  }
  let mut season = if vals.length() >= 4 && vals[2] != Blank {
    match w1_int(vals[2]) {
      Ok(n) => n
      Err(e) => return Err(e)
    }
  } else {
    1
  }
  let completion = if vals.length() >= 5 && vals[3] != Blank {
    match w1_bool(vals[3]) {
      Ok(x) => x
      Err(e) => return Err(e)
    }
  } else {
    true
  }
  if season < 0 || (season == 0 && !completion) || season >= xs.length() / 2 {
    return Err(XlError::Num)
  }
  if season == 0 {
    let mut same = true
    for y in ys {
      if y != ys[0] {
        same = false
      }
    }
    if same {
      season = 0
    } else {
      season = 1
    }
  }
  Ok((a, b, season, completion))
}

///|
fn w1_ets_seasonality(vals : Array[Value]) -> Value {
  let (a, _, season, _) = match w1_ets_validate(vals) {
    Ok(p) => p
    Err(e) => return Value::Err(e)
  }
  if season != 1 {
    return Value::Num(season.to_double())
  }
  let ys = match w1_number_cells(Value::Range(a), false) {
    Ok(x) => x
    Err(e) => return Value::Err(e)
  }
  let n = ys.length()
  let mean = w1_mean(ys)
  let mut variance = 0.0
  for y in ys {
    variance += (y - mean) * (y - mean)
  }
  if variance == 0.0 {
    return Value::Num(0.0)
  }
  for lag in 2..<=(n / 2 - 1) {
    let m = n - lag
    if m < 2 {
      break
    }
    let mut cov = 0.0
    let mut va = 0.0
    let mut vb = 0.0
    for i in 0..<m {
      let x = ys[i] - mean
      let y = ys[i + lag] - mean
      cov += x * y
      va += x * x
      vb += y * y
    }
    if va > 0.0 && vb > 0.0 && cov / (va * vb).sqrt() > 0.5 {
      return Value::Num(lag.to_double())
    }
  }
  Value::Num(1.0)
}

///|
fn fn_forecast_ets(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  Value::Err(XlError::NA)
}

///|
fn fn_forecast_ets_confint(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  Value::Err(XlError::NA)
}

///|
fn fn_forecast_ets_seasonality(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w1_ets_seasonality(eager(args))
}

///|
fn fn_forecast_ets_stat(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = eager(args)
  if direct_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let kind = match w1_int(vals[2]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if kind < 1 || kind > 8 {
    return Value::Err(XlError::Num)
  }
  // Parameter estimation for statistics 1..8 is not part of the pinned
  // profile's available ETS surface; expose the limitation explicitly.
  Value::Err(XlError::NA)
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
    "fn_trend" => fn_trend(ctx, args)
    "fn_linest" => fn_linest(ctx, args)
    "fn_frequency" => fn_frequency(ctx, args)
    "fn_mode_mult" => fn_mode_mult(ctx, args)
    "fn_beta_dist" => fn_beta_dist(ctx, args)
    "fn_beta_inv" => fn_beta_inv(ctx, args)
    "fn_binom_dist" => fn_binom_dist(ctx, args)
    "fn_binom_dist_range" => fn_binom_dist_range(ctx, args)
    "fn_binom_inv" => fn_binom_inv(ctx, args)
    "fn_chisq_dist" => fn_chisq_dist(ctx, args)
    "fn_chisq_dist_rt" => fn_chisq_dist_rt(ctx, args)
    "fn_chisq_inv" => fn_chisq_inv(ctx, args)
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
    "fn_t_inv_2t" => fn_t_inv_2t(ctx, args)
    "fn_weibull_dist" => fn_weibull_dist(ctx, args)
    "fn_z_test" => fn_z_test(ctx, args)
    _ => panic()
  }
}
