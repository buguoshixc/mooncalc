// M10 W3: math, trigonometry and engineering functions.  This file is kept
// self-contained so the W3 integration does not require new package imports.

///|
let w3_pi : Double = 3.1415926535897932384626433832795028841971693993751

///|
// Excel's desktop trig reducer leaves this slightly larger residual at exact
// quadrant boundaries (visible in COS(PI()/2), CSC(PI()) and TAN(PI()/2)).
let w3_trig_eps : Double = 1.22514845490862e-16

///|
let w3_euler : Double = 0.5772156649015328606065120900824024310421593359399

///|
let w3_ln2 : Double = 0.6931471805599453094172321214581765680755001343603

///|
let w3_ln2_lo : Double = 2.3190468138462995584177719922338908023902605422474e-17

///|
fn w3_two_product(a : Double, b : Double) -> (Double, Double) {
  let split = 134217729.0
  let p = a * b
  let ca = split * a
  let ah = ca + (a - ca)
  let al = a - ah
  let cb = split * b
  let bh = cb + (b - cb)
  let bl = b - bh
  let error = ah * bh - p + ah * bl + al * bh + al * bl
  (p, error)
}

///|
fn w3_values(args : Array[Thunk]) -> Array[Value] {
  eager(args)
}

///|
fn w3_scalar(v : Value) -> Value {
  scalarize(v)
}

///|
fn w3_number(v : Value) -> Result[Double, XlError] {
  to_number(w3_scalar(v))
}

// Engineering functions generally coerce numeric text but reject logicals.

///|
fn w3_real(v : Value) -> Result[Double, XlError] {
  match w3_scalar(v) {
    Bool(_) => Err(XlError::Value)
    _ => to_number(w3_scalar(v))
  }
}

///|
fn w3_real_arg(vals : Array[Value], i : Int32) -> Result[Double, XlError] {
  w3_real(vals[i])
}

///|
fn w3_number_arg(vals : Array[Value], i : Int32) -> Result[Double, XlError] {
  w3_number(vals[i])
}

///|
fn w3_text_arg(vals : Array[Value], i : Int32) -> Result[String, XlError] {
  to_text(w3_scalar(vals[i]))
}

///|
fn w3_int(v : Value) -> Result[Int32, XlError] {
  match w3_real(v) {
    Ok(d) =>
      if d.is_finite() {
        Ok(d.trunc().to_int())
      } else {
        Err(XlError::Num)
      }
    Err(e) => Err(e)
  }
}

///|
fn w3_optional_real(
  vals : Array[Value],
  i : Int32,
  default : Double,
) -> Result[Double, XlError] {
  if i < vals.length() {
    w3_real(vals[i])
  } else {
    Ok(default)
  }
}

///|
fn w3_optional_int(
  vals : Array[Value],
  i : Int32,
  default : Int32,
) -> Result[Int32, XlError] {
  if i < vals.length() {
    w3_int(vals[i])
  } else {
    Ok(default)
  }
}

///|
fn w3_finite(d : Double) -> Value {
  if d.is_finite() {
    Value::Num(d)
  } else {
    Value::Err(XlError::Num)
  }
}

///|
fn w3_abs(d : Double) -> Double {
  if d < 0.0 {
    -d
  } else {
    d
  }
}

///|
fn w3_min(a : Double, b : Double) -> Double {
  if a < b {
    a
  } else {
    b
  }
}

///|
fn w3_max(a : Double, b : Double) -> Double {
  if a > b {
    a
  } else {
    b
  }
}

///|
fn w3_round_nearest(d : Double) -> Double {
  if d >= 0.0 {
    d.floor() + 0.5
  } else {
    d.ceil() - 0.5
  }
}

// exp with range reduction.  Keeping the reduced argument in [-ln2/2,ln2/2]
// avoids overflow in the Taylor terms and gives full Double precision.

///|
fn w3_exp(x : Double) -> Double {
  if x.is_nan() {
    return x
  }
  if x > 709.782712893384 {
    return 1.0 / 0.0
  }
  if x < -745.1332191019411 {
    return 0.0
  }
  let k = w3_round_nearest(x / w3_ln2).to_int()
  let kd = k.to_double()
  let product = w3_two_product(kd, w3_ln2)
  let r = x - product.0 - product.1 - kd * w3_ln2_lo
  let mut term = 1.0
  let mut sum = 1.0
  let mut compensation = 0.0
  let mut n = 1
  while n < 40 {
    term = term * r / n.to_double()
    let adjusted = term - compensation
    let next = sum + adjusted
    compensation = next - sum - adjusted
    if next == sum {
      n = 40
    } else {
      sum = next
      n += 1
    }
  }
  sum * 2.0.pow(k.to_double())
}

// ln via frexp-like power-of-two reduction and atanh's series.

///|
fn w3_ln(x : Double) -> Double {
  if !x.is_finite() || x < 0.0 {
    return x
  }
  if x == 0.0 {
    return -1.0 / 0.0
  }
  if x == 1.0 {
    return 0.0
  }
  let mut m = x
  let mut k = 0
  while m > 1.5 {
    m /= 2.0
    k += 1
  }
  while m < 0.75 {
    m *= 2.0
    k -= 1
  }
  let y = (m - 1.0) / (m + 1.0)
  let y2 = y * y
  let mut power = y
  let mut sum = y
  let mut compensation = 0.0
  let mut j = 1
  while j < 80 {
    power *= y2
    let add = power / (2 * j + 1).to_double()
    let adjusted = add - compensation
    let next = sum + adjusted
    compensation = next - sum - adjusted
    if next == sum {
      j = 80
    } else {
      sum = next
      j += 1
    }
  }
  let kd = k.to_double()
  let scale = w3_two_product(kd, w3_ln2)
  2.0 * sum + scale.0 + scale.1 + kd * w3_ln2_lo
}

///|
fn w3_sin_cos(x : Double) -> (Double, Double) {
  let q = w3_round_nearest(x / (w3_pi / 2.0)).to_int()
  let reduction = w3_two_product(q.to_double(), w3_pi / 2.0)
  let r = x - reduction.0 - reduction.1 - q.to_double() * (w3_trig_eps / 2.0)
  let r2 = r * r
  let mut sin_term = r
  let mut sin_sum = r
  let mut cos_term = 1.0
  let mut cos_sum = 1.0
  let mut sin_compensation = 0.0
  let mut cos_compensation = 0.0
  let mut n = 1
  while n < 30 {
    sin_term = -sin_term * r2 / (2 * n * (2 * n + 1)).to_double()
    cos_term = -cos_term * r2 / ((2 * n - 1) * (2 * n)).to_double()
    let sin_adjusted = sin_term - sin_compensation
    let cos_adjusted = cos_term - cos_compensation
    let sn = sin_sum + sin_adjusted
    let cn = cos_sum + cos_adjusted
    sin_compensation = sn - sin_sum - sin_adjusted
    cos_compensation = cn - cos_sum - cos_adjusted
    if sn == sin_sum && cn == cos_sum {
      n = 30
    } else {
      sin_sum = sn
      cos_sum = cn
      n += 1
    }
  }
  let quadrant = (q % 4 + 4) % 4
  match quadrant {
    0 => (sin_sum, cos_sum)
    1 => (cos_sum, -sin_sum)
    2 => (-sin_sum, -cos_sum)
    _ => (-cos_sum, sin_sum)
  }
}

///|
fn w3_sin(x : Double) -> Double {
  w3_sin_cos(x).0
}

///|
fn w3_cos(x : Double) -> Double {
  w3_sin_cos(x).1
}

///|
fn w3_atan(x : Double) -> Double {
  if x.is_nan() {
    return x
  }
  if x == 1.0 / 0.0 {
    return w3_pi / 2.0
  }
  if x == -1.0 / 0.0 {
    return -w3_pi / 2.0
  }
  if x > 1.0 {
    return w3_pi / 2.0 - w3_atan(1.0 / x)
  }
  if x < -1.0 {
    return -w3_pi / 2.0 - w3_atan(1.0 / x)
  }
  let y = x / (1.0 + (1.0 + x * x).sqrt())
  let y2 = y * y
  let mut power = y
  let mut sum = y
  let mut n = 1
  while n < 80 {
    power *= -y2
    let add = power / (2 * n + 1).to_double()
    let next = sum + add
    if next == sum {
      n = 80
    } else {
      sum = next
      n += 1
    }
  }
  2.0 * sum
}

///|
fn w3_atan2(y : Double, x : Double) -> Double {
  if x > 0.0 {
    w3_atan(y / x)
  } else if x < 0.0 && y >= 0.0 {
    w3_atan(y / x) + w3_pi
  } else if x < 0.0 {
    w3_atan(y / x) - w3_pi
  } else if y > 0.0 {
    w3_pi / 2.0
  } else if y < 0.0 {
    -w3_pi / 2.0
  } else {
    0.0 / 0.0
  }
}

///|
fn w3_asin(x : Double) -> Double {
  if x == 1.0 {
    w3_pi / 2.0
  } else if x == -1.0 {
    -w3_pi / 2.0
  } else {
    w3_atan(x / (1.0 - x * x).sqrt())
  }
}

///|
fn w3_acos(x : Double) -> Double {
  w3_pi / 2.0 - w3_asin(x)
}

///|
fn w3_asinh(x : Double) -> Double {
  if x == 0.0 {
    return 0.0
  }
  let a = w3_abs(x)
  let r = w3_ln(a + (1.0 + a * a).sqrt())
  if x < 0.0 {
    -r
  } else {
    r
  }
}

///|
fn w3_acosh(x : Double) -> Double {
  w3_ln(x + (x * x - 1.0).sqrt())
}

///|
fn w3_expm1(x : Double) -> Double {
  if w3_abs(x) > 0.5 {
    return w3_exp(x) - 1.0
  }
  let mut term = x
  let mut sum = x
  let mut n = 1
  while n < 40 {
    term *= x / (n + 1).to_double()
    let next = sum + term
    if next == sum {
      n = 40
    } else {
      sum = next
      n += 1
    }
  }
  sum
}

///|
fn w3_log1p(x : Double) -> Double {
  if w3_abs(x) > 0.5 {
    return w3_ln(1.0 + x)
  }
  let mut term = x
  let mut sum = x
  let mut n = 1
  while n < 80 {
    term *= -x
    let add = term / (n + 1).to_double()
    let next = sum + add
    if next == sum {
      n = 80
    } else {
      sum = next
      n += 1
    }
  }
  sum
}

///|
fn w3_atanh(x : Double) -> Double {
  0.5 * (w3_log1p(x) - w3_log1p(-x))
}

///|
fn w3_sinh(x : Double) -> Double {
  if x > 710.0 || x < -710.0 {
    return if x < 0.0 { -1.0 / 0.0 } else { 1.0 / 0.0 }
  }
  let e = w3_exp(w3_abs(x))
  let magnitude = if w3_abs(x) < 0.5 {
    (w3_expm1(w3_abs(x)) - w3_expm1(-w3_abs(x))) / 2.0
  } else {
    (e - 1.0 / e) / 2.0
  }
  if x < 0.0 {
    -magnitude
  } else {
    magnitude
  }
}

///|
fn w3_cosh(x : Double) -> Double {
  let e = w3_exp(w3_abs(x))
  (e + 1.0 / e) / 2.0
}

///|
fn w3_tanh(x : Double) -> Double {
  let a = w3_abs(x)
  if a > 20.0 {
    if x < 0.0 {
      -1.0
    } else {
      1.0
    }
  } else {
    let r = w3_expm1(2.0 * a) / (w3_expm1(2.0 * a) + 2.0)
    if x < 0.0 {
      -r
    } else {
      r
    }
  }
}

// Unary modes used by the small callback wrappers below.

///|
fn w3_unary(args : Array[Thunk], mode : Int32) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if !x.is_finite() {
    return Value::Err(XlError::Num)
  }
  if (
      mode == 1 ||
      mode == 2 ||
      mode == 3 ||
      mode == 4 ||
      mode == 5 ||
      mode == 29 ||
      mode == 30 ||
      mode == 31 ||
      mode == 32
    ) &&
    w3_abs(x) > 1.0e9 {
    return Value::Err(XlError::Num)
  }
  let out = match mode {
    0 => w3_sin(x)
    1 => w3_cos(x)
    2 => w3_sin(x) / w3_cos(x)
    3 => {
      let c = w3_cos(x)
      if c == 0.0 {
        return Value::Err(XlError::Div0)
      }
      w3_sin(x) / c
    }
    4 => w3_sin(x)
    5 => w3_cos(x)
    6 => {
      let c = w3_cos(x)
      if c == 0.0 {
        return Value::Err(XlError::Div0)
      }
      1.0 / c
    }
    7 => w3_sinh(x)
    8 => w3_cosh(x)
    9 => w3_tanh(x)
    10 => {
      if x == 0.0 {
        return Value::Err(XlError::Div0)
      }
      1.0 / w3_sinh(x)
    }
    11 => 1.0 / w3_cosh(x)
    12 => {
      if x == 0.0 {
        return Value::Err(XlError::Div0)
      }
      1.0 / w3_tanh(x)
    }
    13 => {
      if w3_abs(x) > 1.0 {
        return Value::Err(XlError::Num)
      }
      w3_asin(x)
    }
    14 => {
      if w3_abs(x) > 1.0 {
        return Value::Err(XlError::Num)
      }
      w3_acos(x)
    }
    15 => w3_atan(x)
    16 => w3_asinh(x)
    17 => {
      if x < 1.0 {
        return Value::Err(XlError::Num)
      }
      w3_acosh(x)
    }
    18 => {
      if w3_abs(x) >= 1.0 {
        return Value::Err(XlError::Num)
      }
      w3_atanh(x)
    }
    19 => {
      if w3_abs(x) <= 1.0 {
        return Value::Err(XlError::Num)
      }
      let magnitude = 0.5 * w3_ln((w3_abs(x) + 1.0) / (w3_abs(x) - 1.0))
      if x < 0.0 {
        -magnitude
      } else {
        magnitude
      }
    }
    20 =>
      if x == 0.0 {
        w3_pi / 2.0
      } else if x < 0.0 {
        w3_atan(1.0 / x) + w3_pi
      } else {
        w3_atan(1.0 / x)
      }
    21 => x * 180.0 / w3_pi
    22 => x * w3_pi / 180.0
    23 => w3_exp(x)
    24 => {
      if x <= 0.0 {
        return Value::Err(XlError::Num)
      }
      w3_ln(x)
    }
    25 => {
      if x <= 0.0 {
        return Value::Err(XlError::Num)
      }
      w3_ln(x) / w3_ln(10.0)
    }
    26 => if x < 0.0 { -1.0 } else if x > 0.0 { 1.0 } else { 0.0 }
    27 => {
      if x < 0.0 {
        return Value::Err(XlError::Num)
      }
      (x * w3_pi).sqrt()
    }
    28 => {
      if x == 0.0 {
        return Value::Err(XlError::Div0)
      }
      let s = w3_sin(x)
      if s == 0.0 {
        return Value::Err(XlError::Div0)
      }
      1.0 / s
    }
    29 => {
      let s = w3_sin(x)
      if s == 0.0 {
        return Value::Err(XlError::Div0)
      }
      w3_cos(x) / s
    }
    30 => {
      let s = w3_sin(x)
      if s == 0.0 {
        return Value::Err(XlError::Div0)
      }
      1.0 / s
    }
    31 => 1.0 / w3_cos(x)
    32 => {
      let c = w3_cos(x)
      if c == 0.0 {
        return Value::Err(XlError::Div0)
      }
      1.0 / c
    }
    33 => w3_sinh(x)
    34 => w3_cosh(x)
    35 => w3_tanh(x)
    36 => 1.0 / w3_sinh(x)
    37 => 1.0 / w3_cosh(x)
    38 => 1.0 / w3_tanh(x)
    39 => w3_sin(x)
    40 => w3_cos(x)
    41 => w3_sin(x) / w3_cos(x)
    _ => 0.0 / 0.0
  }
  w3_finite(out)
}

///|
fn fn_sin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 0)
}

///|
fn fn_cos(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 1)
}

///|
fn fn_tan(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 2)
}

///|
fn fn_cot(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 29)
}

///|
fn fn_csc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 28)
}

///|
fn fn_sec(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 31)
}

///|
fn fn_sinh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 7)
}

///|
fn fn_cosh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 8)
}

///|
fn fn_tanh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 9)
}

///|
fn fn_coth(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 12)
}

///|
fn fn_csch(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 10)
}

///|
fn fn_sech(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 11)
}

///|
fn fn_asin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 13)
}

///|
fn fn_acos(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 14)
}

///|
fn fn_atan(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 15)
}

///|
fn fn_asinh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 16)
}

///|
fn fn_acosh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 17)
}

///|
fn fn_atanh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 18)
}

///|
fn fn_acoth(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 19)
}

///|
fn fn_acot(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 20)
}

///|
fn fn_degrees(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 21)
}

///|
fn fn_radians(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 22)
}

///|
fn fn_exp(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 23)
}

///|
fn fn_ln(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 24)
}

///|
fn fn_log10(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 25)
}

///|
fn fn_sign(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_unary(args, 26)
}

///|
fn fn_sqrtpi(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match w3_scalar(vals[0]) {
    Bool(_) => return Value::Err(XlError::Value)
    _ => ()
  }
  let x = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if x < 0.0 {
    return Value::Err(XlError::Num)
  }
  w3_finite((x * w3_pi).sqrt())
}

///|
fn fn_pi(_ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Num(w3_pi)
}

///|
fn fn_atan2(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let y = match w3_number_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if x == 0.0 && y == 0.0 {
    return Value::Err(XlError::Div0)
  }
  w3_finite(w3_atan2(y, x))
}

///|
fn fn_log(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let b = match w3_optional_number(vals, 1, 10.0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if x <= 0.0 || b <= 0.0 {
    return Value::Err(XlError::Num)
  }
  if b == 1.0 {
    return Value::Err(XlError::Div0)
  }
  w3_finite(w3_ln(x) / w3_ln(b))
}

///|
fn w3_optional_number(
  vals : Array[Value],
  i : Int32,
  default : Double,
) -> Result[Double, XlError] {
  if i < vals.length() {
    w3_number(vals[i])
  } else {
    Ok(default)
  }
}

///|
fn fn_even(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_odd_even(args, false)
}

///|
fn fn_odd(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_odd_even(args, true)
}

///|
fn w3_odd_even(args : Array[Thunk], odd : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if x == 0.0 {
    return Value::Num(if odd { 1.0 } else { 0.0 })
  }
  let a = w3_abs(x)
  let q = if odd {
    let f = a.floor()
    if f % 2.0 == 1.0 {
      if a == f {
        f
      } else {
        f + 2.0
      }
    } else {
      f + 1.0
    }
  } else {
    let c = a.ceil()
    if c % 2.0 == 0.0 {
      c
    } else {
      c + 1.0
    }
  }
  w3_finite(if x < 0.0 { -q } else { q })
}

///|
fn w3_ceiling_floor(
  args : Array[Thunk],
  ceiling : Bool,
  precise : Bool,
) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let significance = match w3_optional_number(vals, 1, 1.0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let away = if !precise && vals.length() >= 3 {
    match w3_number(vals[2]) {
      Ok(d) => d != 0.0
      Err(e) => return Value::Err(e)
    }
  } else {
    false
  }
  if x == 0.0 || significance == 0.0 {
    return Value::Num(0.0)
  }
  let s = w3_abs(significance)
  let q = w3_abs(x) / s
  let r = if away {
    if ceiling {
      q.ceil()
    } else {
      q.floor()
    }
  } else if (ceiling && x < 0.0) || (!ceiling && x >= 0.0) {
    q.floor()
  } else {
    q.ceil()
  }
  let magnitude = r * s
  let sign = if x < 0.0 { -1.0 } else { 1.0 }
  w3_finite(sign * magnitude)
}

///|
fn fn_ceiling_math(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_ceiling_floor(args, true, false)
}

///|
fn fn_floor_math(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_ceiling_floor(args, false, false)
}

///|
fn fn_ceiling_precise(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_ceiling_floor(args, true, true)
}

///|
fn fn_floor_precise(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_ceiling_floor(args, false, true)
}

///|
fn fn_iso_ceiling(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_ceiling_floor(args, true, true)
}

///|
fn fn_mround(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let m = match w3_real_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if m == 0.0 || x == 0.0 {
    return Value::Num(0.0)
  }
  if (x < 0.0) != (m < 0.0) {
    return Value::Err(XlError::Num)
  }
  let q = x / m
  let rounded = if q >= 0.0 { (q + 0.5).floor() } else { (q - 0.5).ceil() }
  w3_finite(rounded * m)
}

///|
fn fn_trunc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let digits = match w3_optional_int(vals, 1, 0) {
    Ok(d) => if d > 400 { 400 } else if d < -400 { -400 } else { d }
    Err(e) => return Value::Err(e)
  }
  w3_finite(round_excel(x, digits, 2))
}

///|
fn fn_quotient(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let b = match w3_real_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if b == 0.0 {
    return Value::Err(XlError::Div0)
  }
  w3_finite((a / b).trunc())
}

///|
fn fn_combin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let n = match w3_number_arg(vals, 0) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  let k = match w3_number_arg(vals, 1) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  if n < 0 || k < 0 || k > n || n > 100000 {
    return Value::Err(XlError::Num)
  }
  let kk = w3_min(k.to_double(), (n - k).to_double()).to_int()
  let mut result = 1.0
  let mut i = 1
  while i <= kk {
    result = result * (n - kk + i).to_double() / i.to_double()
    if !result.is_finite() {
      return Value::Err(XlError::Num)
    }
    i += 1
  }
  Value::Num(@value.excel_precision(result))
}

///|
fn fn_combina(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  // Excel coerces a reference array to its top-left scalar here (unlike the
  // range-aggregating COMBIN family in some third-party implementations).
  let number = match vals[0] {
    Range(r) => {
      if r.cells.length() == 0 {
        return Value::Err(XlError::Value)
      }
      r.cells[0]
    }
    value => value
  }
  let n_raw = match w3_number(number) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let k_raw = match w3_number_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if !n_raw.is_finite() || !k_raw.is_finite() {
    return Value::Err(XlError::Num)
  }
  let n_double = n_raw.trunc()
  let k_double = k_raw.trunc()
  if n_double > 0.0 && k_raw < 0.0 {
    return Value::Err(XlError::Num)
  }
  if n_double < 0.0 || n_double > 2147483647.0 ||
      k_double < 0.0 || k_double > 2147483647.0 {
    return Value::Err(XlError::Num)
  }
  let n = n_double.to_int()
  let k = k_double.to_int()
  if n.to_int64() + k.to_int64() - 1L >= 2147483647L {
    return Value::Err(XlError::Num)
  }
  if k == 0 {
    return Value::Num(1.0)
  }
  if n == 0 {
    return if k == 0 { Value::Num(1.0) } else { Value::Err(XlError::Num) }
  }
  if n == 1 {
    return Value::Num(1.0)
  }
  let kk = if k < n - 1 { k } else { n - 1 }
  if kk > 100000 {
    return Value::Err(XlError::Num)
  }
  let total = n + k - 1
  let mut result = 1.0
  let mut i = 1
  while i <= kk {
    result = result * (total - kk + i).to_double() / i.to_double()
    if !result.is_finite() {
      return Value::Err(XlError::Num)
    }
    i += 1
  }
  Value::Num(@value.excel_precision(result))
}

///|
fn fn_fact(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_factorial(args, false)
}

///|
fn fn_factdouble(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_factorial(args, true)
}

///|
fn w3_factorial(args : Array[Thunk], double_factorial : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  if double_factorial {
    match w3_scalar(vals[0]) {
      Bool(_) => return Value::Err(XlError::Value)
      _ => ()
    }
  }
  let x = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let n = x.trunc().to_int()
  if !double_factorial && x < 0.0 {
    return Value::Err(XlError::Num)
  }
  if n <= 0 {
    return Value::Num(1.0)
  }
  let mut result = 1.0
  let mut i = if double_factorial { n } else { n }
  while i > 0 {
    result *= i.to_double()
    if !result.is_finite() {
      return Value::Err(XlError::Num)
    }
    i -= if double_factorial { 2 } else { 1 }
  }
  Value::Num(@value.excel_precision(result))
}

///|
fn w3_integer_args(
  vals : Array[Value],
  reject_bool : Bool,
) -> Result[Array[Int32], XlError] {
  let out : Array[Int32] = []
  for v in vals {
    match v {
      Range(r) =>
        if r.is_union() {
          return Err(XlError::Value)
        } else {
          for c in r.cells {
            match c {
              Num(d) =>
                if d.is_finite() && d.trunc() == d {
                  out.push(d.trunc().to_int())
                } else if d.is_finite() {
                  out.push(d.trunc().to_int())
                } else {
                  return Err(XlError::Num)
                }
              Err(e) => return Err(e)
              Blank => ()
              _ => return Err(XlError::Value)
            }
          }
        }
      _ => {
        if reject_bool {
          match w3_scalar(v) {
            Bool(_) => return Err(XlError::Value)
            _ => ()
          }
        }
        match w3_number(v) {
          Ok(d) =>
            if d.is_finite() {
              out.push(d.trunc().to_int())
            } else {
              return Err(XlError::Num)
            }
          Err(e) => return Err(e)
        }
      }
    }
  }
  Ok(out)
}

///|
fn w3_gcd_pair(a : Int32, b : Int32) -> Int32 {
  let mut x = if a < 0 { -a } else { a }
  let mut y = if b < 0 { -b } else { b }
  while y != 0 {
    let r = x % y
    x = y
    y = r
  }
  x
}

///|
fn w3_gcd_lcm(args : Array[Thunk], lcm : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let nums = match w3_integer_args(vals, true) {
    Ok(ns) => ns
    Err(e) => return Value::Err(e)
  }
  let mut result = if lcm { 1 } else { 0 }
  for n in nums {
    if n < 0 {
      return Value::Err(XlError::Num)
    }
    if n == 0 {
      if lcm {
        return Value::Num(0.0)
      }
    } else if lcm {
      let g = w3_gcd_pair(result, n)
      if g != 0 {
        result = result / g * n
      }
    } else {
      result = w3_gcd_pair(result, n)
    }
    if !result.to_double().is_finite() {
      return Value::Err(XlError::Num)
    }
  }
  Value::Num(result.to_double())
}

///|
fn fn_gcd(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_gcd_lcm(args, false)
}

///|
fn fn_lcm(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_gcd_lcm(args, true)
}

///|
fn fn_multinomial(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let nums = match w3_integer_args(vals, true) {
    Ok(ns) => ns
    Err(e) => return Value::Err(e)
  }
  let mut total : Int64 = 0
  for n in nums {
    if n < 0 {
      return Value::Err(XlError::Num)
    }
    total += n.to_int64()
  }
  if total > 2_147_483_647L {
    return Value::Err(XlError::Num)
  }
  let mut remaining = total.to_int()
  let mut result = 1.0
  for n in nums {
    let choose = match w3_comb_value(remaining, n) {
      Ok(d) => d
      Err(e) => return Value::Err(e)
    }
    result *= choose
    remaining -= n
  }
  Value::Num(@value.excel_precision(result))
}

///|
fn w3_comb_value(n : Int32, k : Int32) -> Result[Double, XlError] {
  if n < 0 || k < 0 || k > n {
    return Err(XlError::Num)
  }
  let kk = if k < n - k { k } else { n - k }
  if kk > 100000 {
    return Err(XlError::Num)
  }
  let mut result = 1.0
  let mut i = 1
  while i <= kk {
    result = result * (n - kk + i).to_double() / i.to_double()
    if !result.is_finite() {
      return Err(XlError::Num)
    }
    i += 1
  }
  Ok(result)
}

///|
fn fn_delta(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_pair_test(args, false)
}

///|
fn fn_gestep(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_pair_test(args, true)
}

///|
fn w3_pair_test(args : Array[Thunk], step : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let b = match w3_optional_real(vals, 1, 0.0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  Value::Num(
    if step {
      if a >= b {
        1.0
      } else {
        0.0
      }
    } else if a == b {
      1.0
    } else {
      0.0
    },
  )
}

///|
fn w3_digit_value(c : Char) -> Int32 {
  let n = c.to_int()
  if n >= 48 && n <= 57 {
    n - 48
  } else if n >= 65 && n <= 90 {
    n - 65 + 10
  } else if n >= 97 && n <= 122 {
    n - 97 + 10
  } else {
    -1
  }
}

///|
let w3_base_chars : Array[Char] = [
  '0', '1', '2', '3', '4', '5', '6', '7', '8', '9', 'A', 'B', 'C', 'D', 'E', 'F',
  'G', 'H', 'I', 'J', 'K', 'L', 'M', 'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V',
  'W', 'X', 'Y', 'Z',
]

///|
fn w3_base_digits(n : UInt64, base : Int32) -> String {
  if n == 0UL {
    return "0"
  }
  let mut value = n
  let chars : Array[Char] = []
  while value > 0UL {
    let rem = (value % base.to_uint64()).to_int()
    chars.push(w3_base_chars[rem])
    value /= base.to_uint64()
  }
  let mut out = ""
  let mut i = chars.length() - 1
  while i >= 0 {
    out += chars[i].to_string()
    i -= 1
  }
  out
}

///|
fn w3_pad_left(s : String, width : Int32) -> String {
  if s.length() >= width {
    s
  } else {
    let mut out = s
    let mut n = s.length()
    while n < width {
      out = "0" + out
      n += 1
    }
    out
  }
}

///|
fn w3_parse_digits(
  s : String,
  base : Int32,
  max_digits : Int32,
) -> Result[UInt64, XlError] {
  if s.length() > max_digits {
    return Err(XlError::Num)
  }
  if s.length() == 0 {
    return Ok(0UL)
  }
  let mut n = 0UL
  for c in s.iter() {
    let d = w3_digit_value(c)
    if d < 0 || d >= base {
      return Err(XlError::Num)
    }
    n = n * base.to_uint64() + d.to_uint64()
  }
  Ok(n)
}

///|
fn w3_radix_arg(vals : Array[Value], i : Int32) -> Result[String, XlError] {
  match w3_scalar(vals[i]) {
    Bool(_) => Err(XlError::Value)
    Blank => Ok("")
    Num(d) =>
      if !d.is_finite() {
        Err(XlError::Num)
      } else {
        Ok(number_to_text(d))
      }
    Text(s) => Ok(s)
    Err(e) => Err(e)
    Range(_) => Err(XlError::Value)
    Callable(_) => Err(XlError::Value)
    Omitted => Err(XlError::Value)
  }
}

///|
fn w3_places_arg(vals : Array[Value]) -> Result[Int32, XlError] {
  if vals.length() < 2 {
    return Ok(0)
  }
  let n = match w3_int(vals[1]) {
    Ok(n) => n
    Err(e) => return Err(e)
  }
  if n <= 0 || n > 10 {
    Err(XlError::Num)
  } else {
    Ok(n)
  }
}

///|
fn w3_signed_bits(n : UInt64, bits : Int32) -> Int64 {
  let sign = 1UL << (bits - 1)
  let mask = (1UL << bits) - 1UL
  let v = n & mask
  if (v & sign) != 0UL {
    (v | w3_lnot_mask(bits)).reinterpret_as_int64()
  } else {
    v.reinterpret_as_int64()
  }
}

///|
fn w3_lnot_mask(bits : Int32) -> UInt64 {
  let low = (1UL << bits) - 1UL
  low.lnot()
}

///|
fn w3_format_from_signed(
  n : Int64,
  base : Int32,
  bits : Int32,
  places : Int32,
) -> Result[String, XlError] {
  let mask = (1UL << bits) - 1UL
  let u = n.reinterpret_as_uint64() & mask
  let minimum = if places > 0 { places } else if n < 0 { 10 } else { 0 }
  let s = w3_base_digits(u, base)
  if s.length() > 10 || (places > 0 && n >= 0 && s.length() > places) {
    return Err(XlError::Num)
  }
  Ok(w3_pad_left(s, minimum))
}

///|
fn fn_bin2dec(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_from_radix(args, 2, 10, 0)
}

///|
fn fn_hex2dec(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_from_radix(args, 16, 10, 0)
}

///|
fn fn_oct2dec(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_from_radix(args, 8, 10, 0)
}

///|
fn w3_from_radix(
  args : Array[Thunk],
  base : Int32,
  max_digits : Int32,
  _unused : Int32,
) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let s = match w3_radix_arg(vals, 0) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let n = match w3_parse_digits(s, base, max_digits) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let bits = if base == 2 { 10 } else if base == 8 { 30 } else { 40 }
  Value::Num(w3_signed_bits(n, bits).to_double())
}

///|
fn fn_bin2hex(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_radix_convert(args, 2, 16, 10, 40)
}

///|
fn fn_bin2oct(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_radix_convert(args, 2, 8, 10, 30)
}

///|
fn fn_oct2hex(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_radix_convert(args, 8, 16, 30, 40)
}

///|
fn fn_oct2bin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_radix_convert(args, 8, 2, 30, 10)
}

///|
fn fn_hex2bin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_radix_convert(args, 16, 2, 40, 10)
}

///|
fn fn_hex2oct(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_radix_convert(args, 16, 8, 40, 30)
}

///|
fn w3_radix_convert(
  args : Array[Thunk],
  from : Int32,
  to : Int32,
  source_bits : Int32,
  target_bits : Int32,
) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let places = match w3_places_arg(vals) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let s = match w3_radix_arg(vals, 0) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let u = match w3_parse_digits(s, from, if from == 16 { 10 } else { 10 }) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let signed = w3_signed_bits(u, source_bits)
  let target_sign = 1UL << (target_bits - 1)
  let target_mask = (1UL << target_bits) - 1UL
  let target_u = signed.reinterpret_as_uint64() & target_mask
  if signed >= 0 && (target_u & target_sign) != 0UL {
    return Value::Err(XlError::Num)
  }
  if signed < 0 && target_u < target_sign {
    return Value::Err(XlError::Num)
  }
  let minimum = if places > 0 { places } else if signed < 0 { 10 } else { 0 }
  let out = w3_pad_left(w3_base_digits(target_u, to), minimum)
  if out.length() > 10 || (places > 0 && signed >= 0 && out.length() > places) {
    return Value::Err(XlError::Num)
  }
  Value::Text(out)
}

///|
fn fn_dec2bin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_decimal_convert(args, 2, 10, 512)
}

///|
fn fn_dec2oct(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_decimal_convert(args, 8, 30, 536870912)
}

///|
fn fn_dec2hex(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_decimal_convert(args, 16, 40, 549755813888L)
}

///|
fn w3_decimal_convert(
  args : Array[Thunk],
  base : Int32,
  bits : Int32,
  limit : Int64,
) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match w3_scalar(vals[0]) {
    Bool(_) => return Value::Err(XlError::Value)
    _ => ()
  }
  let d = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let places = match w3_places_arg(vals) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if !d.is_finite() ||
    d.trunc().to_int64() >= limit ||
    d.trunc().to_int64() < -limit {
    return Value::Err(XlError::Num)
  }
  let n = d.trunc().to_int64()
  match w3_format_from_signed(n, base, bits, places) {
    Ok(s) => Value::Text(s)
    Err(e) => Value::Err(e)
  }
}

///|
fn fn_base(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let n = match w3_number_arg(vals, 0) {
    Ok(d) => d.trunc()
    Err(e) => return Value::Err(e)
  }
  let radix = match w3_int(vals[1]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let places = match w3_optional_int(vals, 2, 0) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if !n.is_finite() ||
    n < 0.0 ||
    n > 9007199254740991.0 ||
    radix < 2 ||
    radix > 36 ||
    places < 0 ||
    places > 255 {
    return Value::Err(XlError::Num)
  }
  Value::Text(w3_pad_left(w3_base_digits(n.to_uint64(), radix), places))
}

///|
fn fn_decimal(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match w3_scalar(vals[0]) {
    Bool(_) => return Value::Err(XlError::Num)
    _ => ()
  }
  let s = match w3_radix_arg(vals, 0) {
    Ok(s) => s
    Err(_) => return Value::Err(XlError::Num)
  }
  let radix = match w3_int(vals[1]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if radix < 2 || radix > 36 || s.length() > 255 {
    return Value::Err(XlError::Num)
  }
  let mut result = 0.0
  for c in s.iter() {
    let d = w3_digit_value(c)
    if d < 0 || d >= radix {
      return Value::Err(XlError::Num)
    }
    result = result * radix.to_double() + d.to_double()
    if !result.is_finite() {
      return Value::Err(XlError::Num)
    }
  }
  Value::Num(@value.excel_precision(result))
}

///|
fn w3_bit_arg(v : Value, integer : Bool) -> Result[UInt64, XlError] {
  let d = match w3_number(v) {
    Ok(d) => d
    Err(e) => return Err(e)
  }
  if !d.is_finite() ||
    d < 0.0 ||
    d > 281474976710655.0 ||
    (integer && d.trunc() != d) {
    return Err(XlError::Num)
  }
  Ok(d.to_uint64())
}

///|
fn fn_bitand(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bit_binary(args, 0)
}

///|
fn fn_bitor(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bit_binary(args, 1)
}

///|
fn fn_bitxor(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bit_binary(args, 2)
}

///|
fn w3_bit_binary(args : Array[Thunk], mode : Int32) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = match w3_bit_arg(vals[0], true) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let b = match w3_bit_arg(vals[1], true) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let n = match mode {
    0 => a & b
    1 => a | b
    _ => a ^ b
  }
  Value::Num(n.to_double())
}

///|
fn fn_bitlshift(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bit_shift(args, false)
}

///|
fn fn_bitrshift(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bit_shift(args, true)
}

///|
fn w3_bit_shift(args : Array[Thunk], right : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let n = match w3_bit_arg(vals[0], true) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let raw = match w3_number_arg(vals, 1) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  if raw >= 53 || raw <= -53 {
    return Value::Num(0.0)
  }
  let out = if right {
    if raw >= 0 {
      n >> raw
    } else {
      n << -raw
    }
  } else if raw >= 0 {
    n << raw
  } else {
    n >> -raw
  }
  if out > 281474976710655UL {
    return Value::Err(XlError::Num)
  }
  Value::Num(out.to_double())
}

///|
fn fn_rand(ctx : Ctx, _args : Array[Thunk]) -> Value {
  Value::Num(ctx.random.double(min=0.0, max=1.0))
}

///|
fn fn_randbetween(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match w3_scalar(vals[0]) {
    Bool(_) => return Value::Err(XlError::Value)
    _ => ()
  }
  match w3_scalar(vals[1]) {
    Bool(_) => return Value::Err(XlError::Value)
    _ => ()
  }
  let lo = match w3_real_arg(vals, 0) {
    Ok(d) => d.ceil()
    Err(e) => return Value::Err(e)
  }
  let hi = match w3_real_arg(vals, 1) {
    Ok(d) => d.floor()
    Err(e) => return Value::Err(e)
  }
  if !lo.is_finite() || !hi.is_finite() || lo > hi {
    return Value::Err(XlError::Num)
  }
  if lo == hi {
    return Value::Num(lo)
  }
  let width = hi - lo + 1.0
  if width > 9007199254740992.0 {
    return Value::Err(XlError::Num)
  }
  let offset = ctx.random.uint64(limit=width.to_uint64()).to_double()
  w3_finite(lo + offset)
}

///|
fn fn_roman(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let n = match w3_number_arg(vals, 0) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  let form = match w3_optional_int(vals, 1, 0) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if n < 0 || n > 3999 || form < 0 || form > 4 {
    return Value::Err(XlError::Value)
  }
  let amounts = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
  let symbols = [
    "M", "CM", "D", "CD", "C", "XC", "L", "XL", "X", "IX", "V", "IV", "I",
  ]
  let mut rest = n
  let mut out = ""
  let mut i = 0
  while i < amounts.length() {
    while rest >= amounts[i] {
      out += symbols[i]
      rest -= amounts[i]
    }
    i += 1
  }
  Value::Text(out)
}

///|
fn fn_arabic(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match w3_scalar(vals[0]) {
    Bool(_) | Num(_) => return Value::Err(XlError::Value)
    _ => ()
  }
  let raw = match w3_text_arg(vals, 0) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let s = @value.ascii_upper(raw.trim().to_string())
  if s.length() == 0 {
    return Value::Num(0.0)
  }
  for c in s.iter() {
    match c {
      'I' | 'V' | 'X' | 'L' | 'C' | 'D' | 'M' => ()
      _ => return Value::Err(XlError::Value)
    }
  }
  if s == "VX" {
    return Value::Num(5.0)
  }
  let chars = Array::from_iter(s.iter())
  let mut total = 0
  let mut i = 0
  while i < chars.length() {
    let first = w3_roman_value(chars[i])
    if i + 1 < chars.length() {
      let second = w3_roman_value(chars[i + 1])
      if second > first {
        total += second - first
        i += 2
        continue
      }
    }
    total += first
    i += 1
  }
  Value::Num(total.to_double())
}

///|
fn w3_roman_value(c : Char) -> Int32 {
  match c {
    'I' => 1
    'V' => 5
    'X' => 10
    'L' => 50
    'C' => 100
    'D' => 500
    'M' => 1000
    _ => 0
  }
}

///|
fn w3_roman_pair(s : String) -> Int32? {
  match s {
    "IV" => Some(4)
    "IX" => Some(9)
    "XL" => Some(40)
    "XC" => Some(90)
    "CD" => Some(400)
    "CM" => Some(900)
    _ => None
  }
}

///|
fn fn_besseli(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bessel(args, 0)
}

///|
fn fn_besselj(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bessel(args, 1)
}

///|
fn fn_besselk(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bessel(args, 2)
}

///|
fn fn_bessely(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_bessel(args, 3)
}

///|
fn w3_bessel(args : Array[Thunk], kind : Int32) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let nu = match w3_real_arg(vals, 1) {
    Ok(d) => d.trunc()
    Err(e) => return Value::Err(e)
  }
  if !x.is_finite() || !nu.is_finite() || nu < 0.0 || nu > 10000000.0 {
    return Value::Err(XlError::Num)
  }
  if kind == 0 && w3_abs(x) > 709.7 {
    return Value::Err(XlError::Num)
  }
  if kind == 1 || kind == 3 {
    let phase = if nu == 0.0 { w3_pi / 4.0 } else { 3.0 * w3_pi / 4.0 }
    if w3_abs(x) - phase > 134217727.0 {
      return Value::Err(XlError::Num)
    }
  }
  if kind >= 2 && x <= 0.0 {
    return Value::Err(XlError::Num)
  }
  if x == 0.0 {
    if kind == 0 {
      return Value::Num(if nu == 0.0 { 1.0 } else { 0.0 })
    }
    if kind == 1 {
      return Value::Num(if nu == 0.0 { 1.0 } else { 0.0 })
    }
  }
  let out = if kind == 0 {
    w3_bessel_i(x, nu)
  } else if kind == 1 {
    w3_bessel_j(x, nu)
  } else if kind == 2 {
    w3_bessel_k(x, nu)
  } else {
    w3_bessel_y(x, nu)
  }
  if out.is_finite() {
    Value::Num(@value.excel_precision(out))
  } else {
    Value::Err(XlError::Num)
  }
}

// Clean-room Bessel kernels from public formulas only: DLMF 10.2.1 and
// 10.17.3 for J, DLMF 10.8.1 with the Neumann expansions for Y, DLMF 10.25.2
// for I, DLMF 10.31.1 / 10.40.2 for K.  No third-party coefficient tables are
// used; every constant below is a mathematical constant or a series factor
// derived from those references.

///|
let w3_pi_half_lo : Double = 6.123233995736766e-17

///|
let w3_euler_lo : Double = -4.942915152430645e-18

///|
let w3_half_sqrt2 : Double = 0.7071067811865476

// Double-double helpers (Knuth two-sum, Dekker two-product, Dekker division).
// Only the K series needs them: at x = 16 its leading terms cancel by 5e12.

///|
fn w3_dd_two_sum(a : Double, b : Double) -> (Double, Double) {
  let s = a + b
  let bb = s - a
  (s, (a - (s - bb)) + (b - bb))
}

///|
fn w3_dd_quick_two_sum(a : Double, b : Double) -> (Double, Double) {
  let s = a + b
  (s, b - (s - a))
}

///|
fn w3_dd_add(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  let (s, e) = w3_dd_two_sum(a.0, b.0)
  w3_dd_quick_two_sum(s, e + (a.1 + b.1))
}

///|
fn w3_dd_sub(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  w3_dd_add(a, (-b.0, -b.1))
}

///|
fn w3_dd_mul(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  let (p, e) = w3_two_product(a.0, b.0)
  w3_dd_quick_two_sum(p, e + (a.0 * b.1 + a.1 * b.0))
}

///|
fn w3_dd_div(a : (Double, Double), b : (Double, Double)) -> (Double, Double) {
  let q1 = a.0 / b.0
  let r1 = w3_dd_sub(a, w3_dd_mul((q1, 0.0), b))
  let q2 = r1.0 / b.0
  let r2 = w3_dd_sub(r1, w3_dd_mul((q2, 0.0), b))
  let q3 = r2.0 / b.0
  let (s, e) = w3_dd_quick_two_sum(q1, q2)
  w3_dd_add((s, e), (q3, 0.0))
}

///|
fn w3_dd_ln(x : Double) -> (Double, Double) {
  let mut m = x
  let mut k = 0
  while m > 1.5 {
    m /= 2.0
    k += 1
  }
  while m < 0.75 {
    m *= 2.0
    k -= 1
  }
  let mdd = (m, 0.0)
  let y = w3_dd_div(w3_dd_sub(mdd, (1.0, 0.0)), w3_dd_add(mdd, (1.0, 0.0)))
  let y2 = w3_dd_mul(y, y)
  let mut term = y
  let mut total = (0.0, 0.0)
  let mut j = 1
  while j < 400 {
    let c = w3_dd_div(term, (j.to_double(), 0.0))
    total = w3_dd_add(total, c)
    if w3_abs(c.0) <= 1.0e-35 * w3_max(w3_abs(total.0), 1.0e-300) {
      j = 400
    } else {
      term = w3_dd_mul(term, y2)
      j += 2
    }
  }
  let scaled = w3_dd_mul((2.0, 0.0), total)
  w3_dd_add(scaled, w3_dd_mul((k.to_double(), 0.0), (w3_ln2, w3_ln2_lo)))
}

// sin/cos with a double-double quadrant reduction.  w3_sin_cos cannot be used
// here: it carries Excel's deliberate quadrant residual, which the Bessel
// asymptotics would amplify to ~4e-15 at x = 100.

///|
fn w3_bessel_sin_cos(x : Double) -> (Double, Double) {
  let q = w3_round_nearest(x / (w3_pi / 2.0)).to_int()
  let qd = q.to_double()
  let product = w3_two_product(qd, w3_pi / 2.0)
  let (s, err) = w3_dd_two_sum(x, -product.0)
  let r = s + (err - product.1 - qd * w3_pi_half_lo)
  let r2 = r * r
  let mut sin_term = r
  let mut sin_sum = r
  let mut cos_term = 1.0
  let mut cos_sum = 1.0
  let mut sin_comp = 0.0
  let mut cos_comp = 0.0
  let mut n = 1
  while n < 60 {
    sin_term = -sin_term * r2 / (2 * n * (2 * n + 1)).to_double()
    cos_term = -cos_term * r2 / ((2 * n - 1) * (2 * n)).to_double()
    let sin_adj = sin_term - sin_comp
    let cos_adj = cos_term - cos_comp
    let sn = sin_sum + sin_adj
    let cn = cos_sum + cos_adj
    sin_comp = sn - sin_sum - sin_adj
    cos_comp = cn - cos_sum - cos_adj
    if sn == sin_sum && cn == cos_sum {
      n = 60
    } else {
      sin_sum = sn
      cos_sum = cn
      n += 1
    }
  }
  let quadrant = (q % 4 + 4) % 4
  if quadrant == 0 {
    (sin_sum, cos_sum)
  } else if quadrant == 1 {
    (cos_sum, -sin_sum)
  } else if quadrant == 2 {
    (-sin_sum, -cos_sum)
  } else {
    (-cos_sum, sin_sum)
  }
}

// DLMF 10.17.3 splits the asymptotic series into P (even) and Q (odd); the
// series is divergent, so it is truncated at its smallest term.

///|
fn w3_bessel_asym_pq(n : Int, z : Double) -> (Double, Double) {
  let nd = n.to_double()
  let four_n2 = 4.0 * nd * nd
  let mut a = 1.0
  let mut p = 1.0
  let mut q = 0.0
  let mut previous = 1.0
  let mut k = 1
  while k < 4000 {
    let odd = 2.0 * k.to_double() - 1.0
    a = a * (four_n2 - odd * odd) / (k.to_double() * 8.0 * z)
    let magnitude = w3_abs(a)
    if (magnitude > previous && k > 2) || magnitude < 1.0e-20 {
      k = 4000
    } else {
      previous = magnitude
      if k % 2 == 1 {
        q += (if (k - 1) / 2 % 2 == 1 { -1.0 } else { 1.0 }) * a
      } else {
        p += (if k / 2 % 2 == 1 { -1.0 } else { 1.0 }) * a
      }
      k += 1
    }
  }
  (p, q)
}

// cos and sin of omega = x - (2n+1)pi/4 by the addition formula, so the
// quadrant constants are exact and no precision is lost in the subtraction.

///|
fn w3_bessel_omega(x : Double, n : Int) -> (Double, Double) {
  let (sx, cx) = w3_bessel_sin_cos(x)
  let r = n % 4
  if r == 0 {
    ((cx + sx) * w3_half_sqrt2, (sx - cx) * w3_half_sqrt2)
  } else if r == 1 {
    ((sx - cx) * w3_half_sqrt2, -(sx + cx) * w3_half_sqrt2)
  } else if r == 2 {
    (-(cx + sx) * w3_half_sqrt2, (cx - sx) * w3_half_sqrt2)
  } else {
    ((cx - sx) * w3_half_sqrt2, (sx + cx) * w3_half_sqrt2)
  }
}

///|
fn w3_bessel_j_asym(n : Int, x : Double) -> Double {
  let (cw, sw) = w3_bessel_omega(x, n)
  let (p, q) = w3_bessel_asym_pq(n, x)
  (2.0 / (w3_pi * x)).sqrt() * (cw * p - sw * q)
}

///|
fn w3_bessel_y_asym(n : Int, x : Double) -> Double {
  let (cw, sw) = w3_bessel_omega(x, n)
  let (p, q) = w3_bessel_asym_pq(n, x)
  (2.0 / (w3_pi * x)).sqrt() * (sw * p + cw * q)
}

// DLMF 10.40.2 with the same optimal truncation.

///|
fn w3_bessel_k_asym(n : Int, x : Double) -> Double {
  let nd = n.to_double()
  let four_n2 = 4.0 * nd * nd
  let mut term = 1.0
  let mut sum = 1.0
  let mut previous = 1.0
  let mut k = 1
  while k < 4000 {
    let odd = 2.0 * k.to_double() - 1.0
    term = term * (four_n2 - odd * odd) / (k.to_double() * 8.0 * x)
    let magnitude = w3_abs(term)
    if (magnitude > previous && k > 2) || magnitude < 1.0e-20 {
      k = 4000
    } else {
      previous = magnitude
      sum += term
      k += 1
    }
  }
  (w3_pi / (2.0 * x)).sqrt() * w3_exp(-x) * sum
}

// DLMF 10.25.2: every term is positive, so compensated summation reaches full
// precision without any downward recurrence.

///|
fn w3_bessel_i_order(x : Double, n : Int) -> Double {
  let ax = w3_abs(x)
  if ax == 0.0 {
    return if n == 0 { 1.0 } else { 0.0 }
  }
  let h = ax / 2.0
  let mut t = 1.0
  let mut k = 1
  while k <= n {
    t = t * h / k.to_double()
    if t == 0.0 {
      return 0.0
    }
    k += 1
  }
  let h2 = h * h
  let mut sum = t
  let mut comp = 0.0
  let mut m = 0
  while m < 20000 {
    m += 1
    t = t * (h2 / (m.to_double() * (n + m).to_double()))
    let adj = t - comp
    let next = sum + adj
    comp = next - sum - adj
    sum = next
    if t == 0.0 || (m > n && t < 1.0e-20 * sum) {
      break
    }
  }
  if x < 0.0 && n % 2 == 1 {
    -sum
  } else {
    sum
  }
}

// DLMF 10.2.1 for the far-small-argument tail, where a downward recurrence
// would overflow before its first rescale.

///|
fn w3_bessel_j_small(ax : Double, n : Int) -> Double {
  let h = ax / 2.0
  let mut t = 1.0
  let mut k = 1
  while k <= n {
    t = t * h / k.to_double()
    if t == 0.0 {
      return 0.0
    }
    k += 1
  }
  let h2 = h * h
  let mut sum = t
  let mut m = 0
  while m < 64 {
    m += 1
    t = -t * (h2 / (m.to_double() * (n + m).to_double()))
    let next = sum + t
    if next == sum || t == 0.0 {
      break
    }
    sum = next
  }
  sum
}

///|
fn w3_bessel_y_small(ax : Double, n : Int) -> Double {
  let lg = w3_ln(ax / 2.0) + w3_euler
  let j0 = w3_bessel_j_small(ax, 0)
  if n == 0 {
    return (2.0 / w3_pi) * lg * j0
  }
  let j1 = w3_bessel_j_small(ax, 1)
  (2.0 / w3_pi) * (-j0 / ax + lg * j1)
}

// One downward Miller pass yielding J_0, J_1, J_n, and the two Neumann
// expansions that turn the same array into Y_0 and Y_1 (DLMF 10.8.1).  The
// normalization is J_0 + 2 sum_{j>=1} J_{2j} = 1; the starting order is
// calibrated against mpmath as max(n, |x|) + 100 + 20*sqrt(|x|).

///|
fn w3_bessel_miller(
  ax : Double,
  n : Int,
) -> (Double, Double, Double, Double, Double) {
  let mut m = (if n > ax.to_int() { n } else { ax.to_int() }) + 100 +
    (20.0 * ax.sqrt()).to_int()
  if m % 2 == 1 {
    m += 1
  }
  let tox = 2.0 / ax
  let mut f_next = 0.0
  let mut f_cur = 1.0
  let mut even_sum = 0.0
  let mut even_comp = 0.0
  let mut y0_sum = 0.0
  let mut y0_comp = 0.0
  let mut y1_sum = 0.0
  let mut y1_comp = 0.0
  let mut f0 = 0.0
  let mut f1 = 0.0
  let mut fn_target = 0.0
  let mut j = m
  while j > 0 {
    let mut f_prev = j.to_double() * tox * f_cur - f_next
    if w3_abs(f_prev) > 1.0e200 {
      f_prev *= 1.0e-200
      f_cur *= 1.0e-200
      f_next *= 1.0e-200
      even_sum *= 1.0e-200
      even_comp *= 1.0e-200
      y0_sum *= 1.0e-200
      y0_comp *= 1.0e-200
      y1_sum *= 1.0e-200
      y1_comp *= 1.0e-200
      f0 *= 1.0e-200
      f1 *= 1.0e-200
      fn_target *= 1.0e-200
    }
    if j % 2 == 0 {
      let k = j / 2
      let term = 2.0 * f_cur - even_comp
      let next = even_sum + term
      even_comp = next - even_sum - term
      even_sum = next
      let sign = if k % 2 == 1 { 1.0 } else { -1.0 }
      let term1 = sign * (f_prev - f_next) / k.to_double() - y1_comp
      let next1 = y1_sum + term1
      y1_comp = next1 - y1_sum - term1
      y1_sum = next1
    } else {
      let k = (j - 1) / 2
      if k >= 1 {
        let sign = if k % 2 == 1 { 1.0 } else { -1.0 }
        let term0 = 2.0 * sign * f_prev / k.to_double() - y0_comp
        let next0 = y0_sum + term0
        y0_comp = next0 - y0_sum - term0
        y0_sum = next0
      }
    }
    if j == 1 {
      f0 = f_prev
      let term = f_prev - even_comp
      let next = even_sum + term
      even_comp = next - even_sum - term
      even_sum = next
    }
    if j == 2 {
      f1 = f_prev
    }
    if j - 1 == n {
      fn_target = f_prev
    }
    f_next = f_cur
    f_cur = f_prev
    j -= 1
  }
  let norm = 1.0 / even_sum
  let lg = w3_ln(ax / 2.0) + w3_euler
  let y0 = (2.0 / w3_pi) * (lg * f0 * norm + y0_sum * norm)
  let y1 = (2.0 / w3_pi) *
    (-(1.0 / ax) * f0 * norm + lg * f1 * norm - y1_sum * norm)
  (f0 * norm, f1 * norm, fn_target * norm, y0, y1)
}

///|
fn w3_bessel_y01(x : Double) -> (Double, Double) {
  if x < 1.0e-8 {
    return (w3_bessel_y_small(x, 0), w3_bessel_y_small(x, 1))
  }
  if x > 30.0 {
    return (w3_bessel_y_asym(0, x), w3_bessel_y_asym(1, x))
  }
  let (_, _, _, y0, y1) = w3_bessel_miller(x, 1)
  (y0, y1)
}

// K_0 from DLMF 10.31.1 / A&S 9.6.11, accumulated in double-double because the
// harmonic and logarithmic pieces cancel by up to 5e12 on the series domain.

///|
fn w3_bessel_k0(x : Double) -> Double {
  if x > 17.0 {
    return w3_bessel_k_asym(0, x)
  }
  let c = w3_dd_add((w3_euler, w3_euler_lo), w3_dd_ln(x / 2.0))
  let (p, e) = w3_two_product(x, x)
  let q = (p / 4.0, e / 4.0)
  let mut t = (1.0, 0.0)
  let mut harmonic = (0.0, 0.0)
  let mut sum = (0.0, 0.0)
  let mut k = 0
  while k <= 8000 {
    let term = w3_dd_mul(w3_dd_sub(harmonic, c), t)
    sum = w3_dd_add(sum, term)
    if k > 4 && w3_abs(term.0) <= 1.0e-35 * w3_max(w3_abs(sum.0), 1.0e-300) {
      break
    }
    k += 1
    harmonic = w3_dd_add(harmonic, w3_dd_div((1.0, 0.0), (k.to_double(), 0.0)))
    t = w3_dd_div(
      w3_dd_mul(t, q),
      (k.to_double() * k.to_double(), 0.0),
    )
  }
  sum.0
}

// Wronskian I_0 K_1 + I_1 K_0 = 1/x (DLMF 10.28.2); its cancellation factor
// stays near 2, unlike the direct K_1 series.

///|
fn w3_bessel_k1(x : Double) -> Double {
  if x > 17.0 {
    return w3_bessel_k_asym(1, x)
  }
  let k0 = w3_bessel_k0(x)
  let i0 = w3_bessel_i_order(x, 0)
  let i1 = w3_bessel_i_order(x, 1)
  (1.0 / x - i1 * k0) / i0
}

///|
fn w3_bessel_i(x : Double, nu : Double) -> Double {
  w3_bessel_i_order(x, nu.trunc().to_int())
}

///|
fn w3_bessel_j(x : Double, nu : Double) -> Double {
  let n = nu.trunc().to_int()
  let ax = w3_abs(x)
  if ax == 0.0 {
    return if n == 0 { 1.0 } else { 0.0 }
  }
  let mut value = if ax < 1.0e-8 {
    w3_bessel_j_small(ax, n)
  } else if ax > 30.0 &&
    (4.0 * n.to_double() * n.to_double() - 1.0) / (8.0 * ax) <= 0.05 {
    w3_bessel_j_asym(n, ax)
  } else {
    let (_, _, jn, _, _) = w3_bessel_miller(ax, n)
    jn
  }
  if x < 0.0 && n % 2 == 1 {
    value = -value
  }
  value
}

///|
fn w3_bessel_k(x : Double, nu : Double) -> Double {
  let n = nu.trunc().to_int()
  if n == 0 {
    return w3_bessel_k0(x)
  }
  if n == 1 {
    return w3_bessel_k1(x)
  }
  // DLMF 10.29.2 upward recurrence, stable for K.
  let mut bkm = w3_bessel_k0(x)
  let mut bk = w3_bessel_k1(x)
  let tox = 2.0 / x
  let mut j = 1
  while j < n {
    let bkp = bkm + j.to_double() * tox * bk
    bkm = bk
    bk = bkp
    j += 1
  }
  bk
}

///|
fn w3_bessel_y(x : Double, nu : Double) -> Double {
  let n = nu.trunc().to_int()
  if n == 0 {
    return w3_bessel_y01(x).0
  }
  if n == 1 {
    return w3_bessel_y01(x).1
  }
  // DLMF 10.6.1 upward recurrence.
  let (y0, y1) = w3_bessel_y01(x)
  let mut bym = y0
  let mut by = y1
  let tox = 2.0 / x
  let mut j = 1
  while j < n {
    let byp = j.to_double() * tox * by - bym
    bym = by
    by = byp
    j += 1
  }
  by
}

// Regularized incomplete gamma P/Q at a=1/2 gives ERF/ERFC without a new
// package dependency.  Series is used near zero and Lentz CF above z=1.5.

///|
fn w3_erf_pair(x : Double) -> (Double, Double) {
  if x == 0.0 {
    return (0.0, 1.0)
  }
  let z = x * x
  if z < 1.5 {
    let mut term = 2.0 * x / 1.7724538509055160272981674833411451827975494561224
    let mut sum = term
    let mut n = 1.0
    while n < 500.0 {
      term *= -z / n * (2.0 * n - 1.0) / (2.0 * n + 1.0)
      let next = sum + term
      if next == sum {
        n = 500.0
      } else {
        sum = next
        n += 1.0
      }
    }
    (sum, 1.0 - sum)
  } else {
    // Q(1/2, z) = sqrt(z) e^-z / sqrt(pi) times the DLMF 8.9.2 continued
    // fraction.  Assembling the prefactor here rather than inside w6_gamma_q
    // keeps -z from cancelling against ln(z)/2, which costs ~1e-14 at z=100.
    let q0 = w3_exp(-z) * z.sqrt() /
      1.7724538509055160272981674833411451827975494561224 *
      w6_gamma_cf(0.5, z)
    let q = if x < 0.0 { 2.0 - q0 } else { q0 }
    (if x < 0.0 { -(1.0 - q0) } else { 1.0 - q0 }, q)
  }
}

///|
fn fn_erf(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_erf_function(args, false, false)
}

///|
fn fn_erf_precise(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_erf_function(args, false, true)
}

///|
fn fn_erfc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_erf_function(args, true, false)
}

///|
fn fn_erfc_precise(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_erf_function(args, true, true)
}

///|
fn w3_erf_function(
  args : Array[Thunk],
  complement : Bool,
  _precise : Bool,
) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let lower = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let upper = if vals.length() >= 2 {
    match w3_real_arg(vals, 1) {
      Ok(d) => d
      Err(e) => return Value::Err(e)
    }
  } else if complement {
    1.0 / 0.0
  } else {
    0.0
  }
  if !lower.is_finite() {
    if complement && lower == 1.0 / 0.0 {
      return Value::Num(0.0)
    }
    return Value::Err(XlError::Num)
  }
  let out = if complement {
    w3_erf_pair(lower).1
  } else if vals.length() >= 2 {
    w3_erf_pair(upper).0 - w3_erf_pair(lower).0
  } else {
    w3_erf_pair(lower).0
  }
  w3_finite(out)
}

///|
struct W3Complex {
  re : Double
  im : Double
  suffix : String
}

///|
fn w3_c(re : Double, im : Double, suffix : String) -> W3Complex {
  { re, im, suffix, }
}

///|
fn w3_parse_complex(v : Value) -> Result[W3Complex, XlError] {
  match w3_scalar(v) {
    Blank => Ok(w3_c(0.0, 0.0, ""))
    Num(d) =>
      if d.is_finite() {
        Ok(w3_c(d, 0.0, ""))
      } else {
        Err(XlError::Num)
      }
    Bool(_) => Err(XlError::Value)
    Err(e) => Err(e)
    Text(raw) => w3_parse_complex_text(raw)
    Range(_) => Err(XlError::Value)
    Callable(_) => Err(XlError::Value)
    Omitted => Err(XlError::Value)
  }
}

///|
fn w3_parse_complex_text(raw : String) -> Result[W3Complex, XlError] {
  let mut s = raw
  let mut suffix = ""
  if s.length() > 0 {
    let initial = Array::from_iter(s.iter())
    let last = initial[initial.length() - 1]
    if last == 'i' || last == 'j' {
      suffix = last.to_string()
      s = s.substring(start=0, end=s.length() - 1)
    } else if last == 'I' || last == 'J' {
      return Err(XlError::Num)
    }
  }
  if s.length() == 0 {
    if suffix == "" {
      return Err(XlError::Num)
    }
    return Ok(w3_c(0.0, 1.0, suffix))
  }
  for ch in s.iter() {
    if ch == ' ' || ch == '\t' || ch == '\n' || ch == '\r' {
      return Err(XlError::Num)
    }
  }
  let chars = Array::from_iter(s.iter())
  let mut split = -1
  let mut i = 1
  while i < chars.length() {
    if (chars[i] == '+' || chars[i] == '-') &&
      chars[i - 1] != 'e' &&
      chars[i - 1] != 'E' {
      split = i
      i = chars.length()
    } else {
      i += 1
    }
  }
  if split < 0 {
    if suffix == "" {
      let n = @string.parse_double(s[:]) catch { _ => return Err(XlError::Num) }
      if n.is_finite() {
        Ok(w3_c(n, 0.0, ""))
      } else {
        Err(XlError::Num)
      }
    } else {
      let coefficient = if s == "+" {
        1.0
      } else if s == "-" {
        -1.0
      } else {
        @string.parse_double(s[:]) catch {
          _ => return Err(XlError::Num)
        }
      }
      if coefficient.is_finite() {
        Ok(w3_c(0.0, coefficient, suffix))
      } else {
        Err(XlError::Num)
      }
    }
  } else {
    if suffix == "" {
      return Err(XlError::Num)
    }
    let left = s.substring(start=0, end=split)
    let right = s.substring(start=split)
    let re = if left == "" {
      0.0
    } else {
      @string.parse_double(left[:]) catch {
        _ => return Err(XlError::Num)
      }
    }
    let coefficient = if right == "+" {
      1.0
    } else if right == "-" {
      -1.0
    } else {
      @string.parse_double(right[:]) catch {
        _ => return Err(XlError::Num)
      }
    }
    if re.is_finite() && coefficient.is_finite() {
      Ok(w3_c(re, coefficient, suffix))
    } else {
      Err(XlError::Num)
    }
  }
}

///|
fn w3_cadd(a : W3Complex, b : W3Complex) -> W3Complex {
  w3_c(
    a.re + b.re,
    a.im + b.im,
    if a.suffix != "" {
      a.suffix
    } else {
      b.suffix
    },
  )
}

///|
fn w3_csub(a : W3Complex, b : W3Complex) -> W3Complex {
  w3_c(
    a.re - b.re,
    a.im - b.im,
    if a.suffix != "" {
      a.suffix
    } else {
      b.suffix
    },
  )
}

///|
fn w3_cmul(a : W3Complex, b : W3Complex) -> W3Complex {
  w3_c(
    a.re * b.re - a.im * b.im,
    a.re * b.im + a.im * b.re,
    if a.suffix != "" {
      a.suffix
    } else {
      b.suffix
    },
  )
}

///|
fn w3_cdiv(a : W3Complex, b : W3Complex) -> Result[W3Complex, XlError] {
  if b.re == 0.0 && b.im == 0.0 {
    return Err(XlError::Num)
  }
  let (re, im) = if b.re.abs() >= b.im.abs() {
    let ratio = b.im / b.re
    let denominator = b.re + b.im * ratio
    ((a.re + a.im * ratio) / denominator, (a.im - a.re * ratio) / denominator)
  } else {
    let ratio = b.re / b.im
    let denominator = b.im + b.re * ratio
    ((a.im + a.re * ratio) / denominator, (a.im * ratio - a.re) / denominator)
  }
  Ok(w3_c(re, im, if a.suffix != "" { a.suffix } else { b.suffix }))
}

///|
fn w3_cabs(z : W3Complex) -> Double {
  let scale = w3_max(z.re.abs(), z.im.abs())
  if scale == 0.0 {
    return 0.0
  }
  let re = z.re / scale
  let im = z.im / scale
  scale * (re * re + im * im).sqrt()
}

///|
fn w3_cexp(z : W3Complex) -> W3Complex {
  let e = w3_exp(z.re)
  w3_c(e * w3_cos(z.im), e * w3_sin(z.im), z.suffix)
}

///|
fn w3_cln(z : W3Complex) -> Result[W3Complex, XlError] {
  let r = w3_cabs(z)
  if r == 0.0 {
    return Err(XlError::Num)
  }
  Ok(w3_c(w3_ln(r), w3_atan2(z.im, z.re), z.suffix))
}

///|
fn w3_cpow(z : W3Complex, power : Double) -> Result[W3Complex, XlError] {
  let r = if z.re == 0.0 {
    z.im.abs()
  } else if z.im == 0.0 {
    z.re.abs()
  } else {
    (z.re * z.re + z.im * z.im).sqrt()
  }
  if r.is_nan() || !r.is_finite() {
    return Err(XlError::Num)
  }
  if r == 0.0 {
    if power <= 0.0 {
      return Err(XlError::Num)
    }
    return Ok(w3_c(0.0, 0.0, z.suffix))
  }
  let theta = w3_complex_argument(z)
  let mag = @math.pow(r, power)
  if mag.is_nan() || !mag.is_finite() {
    return Err(XlError::Num)
  }
  let angle = power * theta
  Ok(w3_c(mag * @math.cos(angle), mag * @math.sin(angle), z.suffix))
}

///|
fn w3_complex_argument(z : W3Complex) -> Double {
  if z.re > 0.0 {
    @math.atan(z.im / z.re)
  } else if z.re < 0.0 {
    @math.atan(z.im / z.re) + (if z.im >= 0.0 { w3_pi } else { -w3_pi })
  } else if z.im < 0.0 {
    -w3_pi / 2.0
  } else {
    w3_pi / 2.0
  }
}

///|
fn w3_csqrt(z : W3Complex) -> W3Complex {
  let r = w3_cabs(z)
  if r == 0.0 {
    return z
  }
  if z.re < 0.0 && z.im == 0.0 {
    return w3_c(w3_cos(w3_pi / 2.0), w3_sin(w3_pi / 2.0), z.suffix)
  }
  let (a, b) = if z.re >= 0.0 {
    let real = ((r + z.re) / 2.0).sqrt()
    (real, z.im / (2.0 * real))
  } else {
    let imaginary = if z.im >= 0.0 {
      ((r - z.re) / 2.0).sqrt()
    } else {
      -((r - z.re) / 2.0).sqrt()
    }
    (z.im / (2.0 * imaginary), imaginary)
  }
  w3_c(a, b, z.suffix)
}

///|
fn w3_csin(z : W3Complex) -> W3Complex {
  w3_c(w3_sin(z.re) * w3_cosh(z.im), w3_cos(z.re) * w3_sinh(z.im), z.suffix)
}

///|
fn w3_ccos(z : W3Complex) -> W3Complex {
  w3_c(w3_cos(z.re) * w3_cosh(z.im), -w3_sin(z.re) * w3_sinh(z.im), z.suffix)
}

///|
fn w3_two_cosh(y : Double) -> Double {
  let ay = y.abs()
  if ay > 20.0 {
    return @math.exp(ay)
  }
  if ay > 0.0001 {
    let e = @math.exp(y)
    return 1.0 / e + e
  }
  let y2 = y * y
  (y2 * y2) / 12.0 + (y2 + 2.0)
}

///|
fn w3_neg_two_sinh(y : Double) -> Double {
  let ay = y.abs()
  if ay > 20.0 {
    let e = @math.exp(ay)
    return if y > 0.0 { -e } else { e }
  }
  if ay > 0.01 {
    let e = @math.exp(y)
    return 1.0 / e - e
  }
  let ny = -y
  let y2 = ny * ny
  let mut sum = ny * 2.0
  let mut term = (y2 * ny) / 3.0
  sum = term + sum
  term = (term * y2) / 20.0
  term + sum
}

///|
fn w3_csinh(z : W3Complex) -> W3Complex {
  let neg_re = -z.re
  let sinh_term = w3_neg_two_sinh(neg_re)
  let cosh_term = w3_two_cosh(neg_re)
  w3_c(
    (@math.cos(z.im) / 2.0) * sinh_term,
    (@math.sin(z.im) / 2.0) * cosh_term,
    z.suffix,
  )
}

///|
fn w3_ccosh(z : W3Complex) -> W3Complex {
  let neg_re = -z.re
  let sinh_term = w3_neg_two_sinh(neg_re)
  let cosh_term = w3_two_cosh(neg_re)
  w3_c(
    (@math.cos(z.im) / 2.0) * cosh_term,
    (@math.sin(z.im) / 2.0) * sinh_term,
    z.suffix,
  )
}

///|
fn w3_csec(z : W3Complex) -> Result[W3Complex, XlError] {
  let cosine = w3_c(
    @math.cos(z.re) * @math.cosh(z.im),
    -@math.sin(z.re) * @math.sinh(z.im),
    z.suffix,
  )
  w3_cdiv(w3_c(1.0, 0.0, z.suffix), cosine)
}

///|
fn w3_csech(z : W3Complex) -> Result[W3Complex, XlError] {
  let cosine = w3_c(
    @math.cosh(z.re) * @math.cos(z.im),
    @math.sinh(z.re) * @math.sin(z.im),
    z.suffix,
  )
  w3_cdiv(w3_c(1.0, 0.0, z.suffix), cosine)
}

///|
fn w3_ctan(z : W3Complex) -> W3Complex {
  let d = w3_cos(2.0 * z.re) + w3_cosh(2.0 * z.im)
  w3_c(w3_sin(2.0 * z.re) / d, w3_sinh(2.0 * z.im) / d, z.suffix)
}

///|
fn w3_bigint_pow(base : @bigint.BigInt, exponent : Int32) -> @bigint.BigInt {
  let mut result = 1N
  let mut factor = base
  let mut remaining = exponent
  while remaining > 0 {
    if remaining % 2 == 1 {
      result = result * factor
    }
    factor = factor * factor
    remaining /= 2
  }
  result
}

///|
fn w3_cnum(d : Double) -> String {
  if d == 0.0 {
    return "0"
  }
  if d.abs() < 2.2250738585072014e-308 {
    return if d < 0.0 { "-0" } else { "0" }
  }
  let bits = d.reinterpret_as_uint64()
  let negative = (bits >> 63) != 0
  let raw_exponent = ((bits >> 52) & 0x7ffUL).to_int()
  let fraction = bits & 0xfffffffffffffUL
  let (mantissa, binary_exponent) = if raw_exponent == 0 {
    (fraction, -1074)
  } else {
    (fraction | (1UL << 52), raw_exponent - 1023 - 52)
  }
  let mut numerator = @bigint.BigInt::from_int64(mantissa.to_int64())
  let decimal_exponent = if binary_exponent >= 0 {
    numerator = numerator * w3_bigint_pow(2N, binary_exponent)
    0
  } else {
    numerator = numerator * w3_bigint_pow(5N, -binary_exponent)
    binary_exponent
  }
  let exact = numerator.to_string()
  let mut exponent = decimal_exponent + exact.length() - 1
  let mut digits = exact
  if digits.length() > 15 {
    let kept = @bigint.BigInt::from_string(digits.substring(start=0, end=15))
    let decision = digits[15].to_int() - '0'.to_int()
    let later_nonzero = digits.substring(start=16) != ""
    let last_odd = (digits[14].to_int() - '0'.to_int()) % 2 == 1
    let rounded_up = decision > 5 ||
      (decision == 5 && (later_nonzero || last_odd))
    let rounded = if rounded_up { kept + 1N } else { kept }
    let rounded_text = rounded.to_string()
    if rounded_text.length() > 15 {
      digits = "1"
      exponent += 1
    } else {
      digits = rounded_text
      while digits.length() < 15 {
        digits = "0" + digits
      }
    }
  }
  while digits.length() > 1 && digits.ends_with("0") {
    digits = digits.substring(start=0, end=digits.length() - 1)
  }
  let sign = if negative { "-" } else { "" }
  let point = if exponent >= 0 { exponent + 1 } else { 0 }
  let mut fixed = ""
  if exponent >= 0 {
    if point >= digits.length() {
      fixed = digits
      for _ in digits.length()..<point {
        fixed += "0"
      }
    } else {
      fixed = digits.substring(start=0, end=point) +
        "." + digits.substring(start=point)
    }
  } else {
    fixed = "0."
    for _ in 0..<(-exponent - 1) {
      fixed += "0"
    }
    fixed += digits
  }
  if fixed.length() <= 21 {
    return sign + fixed
  }
  let mut mantissa_text = digits.substring(start=0, end=1)
  if digits.length() > 1 {
    mantissa_text += "." + digits.substring(start=1)
  }
  let exponent_sign = if exponent < 0 { "-" } else { "+" }
  let mut exponent_text = (if exponent < 0 { -exponent } else { exponent }).to_string()
  if exponent_text.length() < 2 {
    exponent_text = "0" + exponent_text
  }
  sign + mantissa_text + "E" + exponent_sign + exponent_text
}

///|
fn w3_complex_text(z : W3Complex) -> Value {
  if !z.re.is_finite() || !z.im.is_finite() {
    return Value::Err(XlError::Num)
  }
  let suffix = if z.suffix == "" { "i" } else { z.suffix }
  if z.im == 0.0 {
    return Value::Text(w3_cnum(z.re))
  }
  let imag = if z.re == 0.0 {
    let magnitude = w3_cnum(w3_abs(z.im))
    (if w3_abs(z.im) == 1.0 { "" } else { magnitude }) + suffix
  } else {
    let op = if z.im < 0.0 { "-" } else { "+" }
    let magnitude = w3_cnum(w3_abs(z.im))
    (if w3_abs(z.im) == 1.0 { "" } else { magnitude }) + suffix
  }
  if z.re == 0.0 {
    Value::Text(if z.im < 0.0 { "-" + imag } else { imag })
  } else {
    Value::Text(
      w3_cnum(z.re) +
      (if z.im < 0.0 { "-" } else { "+" }) +
      (if w3_abs(z.im) == 1.0 { "" } else { w3_cnum(w3_abs(z.im)) }) +
      suffix,
    )
  }
}

///|
fn fn_complex(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let re = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let im = match w3_real_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let suffix = match w3_optional_text(vals, 2, "i") {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  if suffix != "i" && suffix != "j" {
    return Value::Err(XlError::Value)
  }
  w3_complex_text(w3_c(re, im, suffix))
}

///|
fn w3_optional_text(
  vals : Array[Value],
  i : Int32,
  default : String,
) -> Result[String, XlError] {
  if i < vals.length() {
    w3_text_arg(vals, i)
  } else {
    Ok(default)
  }
}

///|
fn fn_imabs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 0)
}

///|
fn fn_imreal(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 1)
}

///|
fn fn_imaginary(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 2)
}

///|
fn fn_imargument(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 3)
}

///|
fn fn_imconjugate(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 4)
}

///|
fn fn_imsin(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 5)
}

///|
fn fn_imcos(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 6)
}

///|
fn fn_imsinh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 7)
}

///|
fn fn_imcosh(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 8)
}

///|
fn fn_imtan(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 9)
}

///|
fn fn_imcsc(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 10)
}

///|
fn fn_imsec(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 11)
}

///|
fn fn_imcot(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 12)
}

///|
fn fn_imcsch(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 13)
}

///|
fn fn_imsech(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 14)
}

///|
fn fn_imexp(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 15)
}

///|
fn fn_imln(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 16)
}

///|
fn fn_imlog10(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 17)
}

///|
fn fn_imlog2(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 18)
}

///|
fn fn_imsqrt(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_unary(args, 19)
}

///|
fn w3_complex_unary(args : Array[Thunk], mode : Int32) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let z = match w3_parse_complex(vals[0]) {
    Ok(z) => z
    Err(e) => return Value::Err(e)
  }
  match mode {
    0 => w3_finite(w3_cabs(z))
    1 => w3_finite(z.re)
    2 => w3_finite(z.im)
    3 =>
      if z.re == 0.0 && z.im == 0.0 {
        Value::Err(XlError::Div0)
      } else {
        w3_finite(w3_atan2(z.im, z.re))
      }
    4 => w3_complex_text(w3_c(z.re, -z.im, z.suffix))
    5 => w3_complex_text(w3_csin(z))
    6 => w3_complex_text(w3_ccos(z))
    7 => w3_complex_text(w3_csinh(z))
    8 => w3_complex_text(w3_ccosh(z))
    9 => w3_complex_text(w3_ctan(z))
    10 =>
      match w3_cdiv(w3_c(1.0, 0.0, z.suffix), w3_csin(z)) {
        Ok(v) => w3_complex_text(v)
        Err(e) => Value::Err(e)
      }
    11 =>
      match w3_csec(z) {
        Ok(v) => w3_complex_text(v)
        Err(e) => Value::Err(e)
      }
    12 =>
      match w3_cdiv(w3_c(1.0, 0.0, z.suffix), w3_ctan(z)) {
        Ok(v) => w3_complex_text(v)
        Err(e) => Value::Err(e)
      }
    13 =>
      match w3_cdiv(w3_c(1.0, 0.0, z.suffix), w3_csinh(z)) {
        Ok(v) => w3_complex_text(v)
        Err(e) => Value::Err(e)
      }
    14 =>
      match w3_csech(z) {
        Ok(v) => w3_complex_text(v)
        Err(e) => Value::Err(e)
      }
    15 => w3_complex_text(w3_cexp(z))
    16 =>
      match w3_cln(z) {
        Ok(v) => w3_complex_text(v)
        Err(e) => Value::Err(e)
      }
    17 => {
      let r = w3_cabs(z)
      if r == 0.0 {
        Value::Err(XlError::Num)
      } else {
        w3_complex_text(
          w3_c(
            @math.log10(r),
            w3_complex_argument(z) / @math.ln(10.0),
            z.suffix,
          ),
        )
      }
    }
    18 =>
      match w3_cln(z) {
        Ok(v) => w3_complex_text(w3_c(v.re / w3_ln2, v.im / w3_ln2, v.suffix))
        Err(e) => Value::Err(e)
      }
    _ => w3_complex_text(w3_csqrt(z))
  }
}

///|
fn fn_imsub(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_binary(args, false)
}

///|
fn fn_imdiv(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_binary(args, true)
}

///|
fn w3_complex_binary(args : Array[Thunk], divide : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = match w3_parse_complex(vals[0]) {
    Ok(z) => z
    Err(e) => return Value::Err(e)
  }
  let b = match w3_parse_complex(vals[1]) {
    Ok(z) => z
    Err(e) => return Value::Err(e)
  }
  if a.suffix != "" && b.suffix != "" && a.suffix != b.suffix {
    return Value::Err(XlError::Num)
  }
  if divide {
    match w3_cdiv(a, b) {
      Ok(z) => w3_complex_text(z)
      Err(e) => Value::Err(e)
    }
  } else {
    w3_complex_text(w3_csub(a, b))
  }
}

///|
fn fn_impower(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let z = match w3_parse_complex(vals[0]) {
    Ok(z) => z
    Err(e) => return Value::Err(e)
  }
  let power = match w3_real_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  match w3_cpow(z, power) {
    Ok(v) => w3_complex_text(v)
    Err(e) => Value::Err(e)
  }
}

///|
fn fn_imsum(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_fold(args, false)
}

///|
fn fn_improduct(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_complex_fold(args, true)
}

///|
fn w3_complex_fold(args : Array[Thunk], product : Bool) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let mut result = if product { w3_c(1.0, 0.0, "") } else { w3_c(0.0, 0.0, "") }
  let cells : Array[Value] = []
  for v in vals {
    match v {
      Range(r) =>
        if r.is_union() {
          return Value::Err(XlError::Value)
        } else {
          for c in r.cells {
            cells.push(c)
          }
        }
      _ => cells.push(v)
    }
  }
  for v in cells {
    let z = match w3_parse_complex(v) {
      Ok(z) => z
      Err(e) => return Value::Err(e)
    }
    if result.suffix != "" && z.suffix != "" && result.suffix != z.suffix {
      return Value::Err(XlError::Value)
    }
    if result.suffix == "" {
      result = w3_c(result.re, result.im, z.suffix)
    }
    result = if product { w3_cmul(result, z) } else { w3_cadd(result, z) }
  }
  w3_complex_text(result)
}

///|
struct W3Matrix {
  rows : Int32
  cols : Int32
  data : Array[Double]
}

///|
fn w3_matrix_value(v : Value) -> Result[W3Matrix, XlError] {
  let r = as_range(v)
  if r.is_union() ||
    r.rows <= 0 ||
    r.cols <= 0 ||
    r.rows != r.cols ||
    r.rows > sequence_max_cells / r.cols ||
    r.cells.length() != r.rows * r.cols {
    return Err(XlError::Value)
  }
  let data : Array[Double] = []
  for c in r.cells {
    match c {
      Num(d) =>
        if d.is_finite() {
          data.push(d)
        } else {
          return Err(XlError::Num)
        }
      Err(e) => return Err(e)
      _ => return Err(XlError::Value)
    }
  }
  Ok({ rows: r.rows, cols: r.cols, data, })
}

///|
fn w3_rect_value(v : Value) -> Result[W3Matrix, XlError] {
  let r = as_range(v)
  if r.is_union() ||
    r.rows <= 0 ||
    r.cols <= 0 ||
    r.rows > sequence_max_cells / r.cols ||
    r.cells.length() != r.rows * r.cols {
    return Err(XlError::Value)
  }
  let data : Array[Double] = []
  for c in r.cells {
    match c {
      Num(d) =>
        if d.is_finite() {
          data.push(d)
        } else {
          return Err(XlError::Num)
        }
      Err(e) => return Err(e)
      _ => return Err(XlError::Value)
    }
  }
  Ok({ rows: r.rows, cols: r.cols, data, })
}

///|
fn w3_determinant(m : W3Matrix) -> (Double, Bool) {
  let n = m.rows
  let a = m.data
  let mut sign = 1.0
  let mut k = 0
  while k < n {
    let mut pivot = k
    let mut best = w3_abs(a[k * n + k])
    let mut i = k + 1
    while i < n {
      let candidate = w3_abs(a[i * n + k])
      if candidate > best {
        best = candidate
        pivot = i
      }
      i += 1
    }
    if best == 0.0 {
      return (0.0, true)
    }
    if pivot != k {
      let mut j = 0
      while j < n {
        let tmp = a[k * n + j]
        a[k * n + j] = a[pivot * n + j]
        a[pivot * n + j] = tmp
        j += 1
      }
      sign = -sign
    }
    let p = a[k * n + k]
    let mut i2 = k + 1
    while i2 < n {
      let factor = a[i2 * n + k] / p
      let mut j2 = k + 1
      while j2 < n {
        a[i2 * n + j2] -= factor * a[k * n + j2]
        j2 += 1
      }
      i2 += 1
    }
    k += 1
  }
  let mut det = sign
  let mut i = 0
  while i < n {
    det *= a[i * n + i]
    i += 1
  }
  (det, false)
}

///|
fn fn_mdeterm(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let m = match w3_matrix_value(vals[0]) {
    Ok(m) => m
    Err(e) => return Value::Err(e)
  }
  let (det, _singular) = w3_determinant(m)
  w3_finite(det)
}

///|
fn fn_minverse(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let m = match w3_matrix_value(vals[0]) {
    Ok(m) => m
    Err(e) => return Value::Err(e)
  }
  let n = m.rows
  let a : Array[Double] = []
  let mut i = 0
  while i < n {
    let mut j = 0
    while j < n {
      a.push(m.data[i * n + j])
      j += 1
    }
    j = 0
    while j < n {
      a.push(if i == j { 1.0 } else { 0.0 })
      j += 1
    }
    i += 1
  }
  let mut k = 0
  while k < n {
    let mut pivot = k
    let mut best = w3_abs(a[k * 2 * n + k])
    let mut r = k + 1
    while r < n {
      let candidate = w3_abs(a[r * 2 * n + k])
      if candidate > best {
        best = candidate
        pivot = r
      }
      r += 1
    }
    if best == 0.0 {
      return Value::Err(XlError::Num)
    }
    if pivot != k {
      let mut j = 0
      while j < 2 * n {
        let tmp = a[k * 2 * n + j]
        a[k * 2 * n + j] = a[pivot * 2 * n + j]
        a[pivot * 2 * n + j] = tmp
        j += 1
      }
    }
    let p = a[k * 2 * n + k]
    let mut j = 0
    while j < 2 * n {
      a[k * 2 * n + j] /= p
      j += 1
    }
    let mut r2 = 0
    while r2 < n {
      if r2 != k {
        let factor = a[r2 * 2 * n + k]
        let mut j2 = 0
        while j2 < 2 * n {
          a[r2 * 2 * n + j2] -= factor * a[k * 2 * n + j2]
          j2 += 1
        }
      }
      r2 += 1
    }
    k += 1
  }
  let cells : Array[Value] = []
  i = 0
  while i < n {
    let mut j = 0
    while j < n {
      cells.push(Value::Num(@value.excel_precision(a[i * 2 * n + n + j])))
      j += 1
    }
    i += 1
  }
  Value::Range(RangeValue::array(n, n, cells))
}

///|
fn fn_mmult(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = match w3_rect_value(vals[0]) {
    Ok(m) => m
    Err(e) => return Value::Err(e)
  }
  let b = match w3_rect_value(vals[1]) {
    Ok(m) => m
    Err(e) => return Value::Err(e)
  }
  if a.cols != b.rows || a.rows > sequence_max_cells / b.cols {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  let mut i = 0
  while i < a.rows {
    let mut j = 0
    while j < b.cols {
      let mut sum = 0.0
      let mut k = 0
      while k < a.cols {
        sum += a.data[i * a.cols + k] * b.data[k * b.cols + j]
        k += 1
      }
      if !sum.is_finite() {
        return Value::Err(XlError::Num)
      }
      cells.push(Value::Num(@value.excel_precision(sum)))
      j += 1
    }
    i += 1
  }
  Value::Range(RangeValue::array(a.rows, b.cols, cells))
}

///|
fn fn_munit(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let n = match w3_number(vals[0]) {
    Ok(d) => d.trunc().to_int()
    Err(e) => return Value::Err(e)
  }
  if n < 1 {
    return Value::Err(XlError::Value)
  }
  if n > 10000 || n > sequence_max_cells / n {
    return Value::Err(XlError::Value)
  }
  let cells : Array[Value] = []
  let mut i = 0
  while i < n {
    let mut j = 0
    while j < n {
      cells.push(Value::Num(if i == j { 1.0 } else { 0.0 }))
      j += 1
    }
    i += 1
  }
  Value::Range(RangeValue::array(n, n, cells))
}

///|
fn w3_cell_formula_is_subtotal(
  ctx : Ctx,
  sheet : String,
  row : Int32,
  col : Int32,
) -> Bool {
  let key = @value.sheet_key(sheet, {
    row,
    col,
    abs_row: false,
    abs_col: false,
  })
  match ctx.grid.cells.get(key) {
    Some(Formula(src)) => @value.ascii_upper(src).contains("SUBTOTAL(")
    _ => false
  }
}

///|
fn w3_aggregate_values(
  ctx : Ctx,
  vals : Array[Value],
  ignore_errors : Bool,
  skip_nested : Bool,
) -> Result[Array[Value], XlError] {
  let out : Array[Value] = []
  for v in vals {
    match v {
      Range(r) => {
        let mut i = 0
        while i < r.cells.length() {
          let nested = skip_nested &&
            r.is_ref &&
            !r.is_union() &&
            w3_cell_formula_is_subtotal(
              ctx,
              r.sheet,
              r.origin_row + i / r.cols,
              r.origin_col + i % r.cols,
            )
          if !nested {
            match r.cells[i] {
              Err(e) => if ignore_errors { () } else { return Err(e) }
              c => out.push(c)
            }
          }
          i += 1
        }
      }
      Err(e) => if ignore_errors { () } else { return Err(e) }
      c => out.push(c)
    }
  }
  Ok(out)
}

///|
fn w3_numeric_cells(cells : Array[Value]) -> Result[Array[Double], XlError] {
  let nums : Array[Double] = []
  for v in cells {
    match scalarize(v) {
      Num(d) => nums.push(d)
      Err(e) => return Err(e)
      Blank | Text(_) | Bool(_) | Callable(_) | Omitted => ()
      Range(_) => return Err(XlError::Value)
    }
  }
  Ok(nums)
}

///|
fn w3_mean(nums : Array[Double]) -> Double {
  let mut sum = 0.0
  for n in nums {
    sum += n
  }
  sum / nums.length().to_double()
}

///|
fn w3_variance(nums : Array[Double], sample : Bool) -> Result[Double, XlError] {
  let divisor = if sample { 1 } else { 0 }
  if nums.length() <= divisor {
    return Err(XlError::Div0)
  }
  let mean = w3_mean(nums)
  let mut sum = 0.0
  for n in nums {
    let d = n - mean
    sum += d * d
  }
  Ok(sum / (nums.length() - divisor).to_double())
}

///|
fn w3_percentile_sorted(
  nums : Array[Double],
  k : Double,
  exclusive : Bool,
) -> Result[Double, XlError] {
  if nums.length() == 0 || !k.is_finite() || k < 0.0 || k > 1.0 {
    return Err(XlError::Num)
  }
  let n = nums.length().to_double()
  let rank = if exclusive { k * (n + 1.0) } else { k * (n - 1.0) + 1.0 }
  if rank < 1.0 || rank > n {
    return Err(XlError::Num)
  }
  if rank <= 1.0 {
    return Ok(nums[0])
  }
  if rank >= n {
    return Ok(nums[nums.length() - 1])
  }
  let lo = rank.floor().to_int() - 1
  let frac = rank - rank.floor()
  Ok(nums[lo] + frac * (nums[lo + 1] - nums[lo]))
}

///|
fn w3_aggregate_apply(mode : Int32, cells : Array[Value], k : Double) -> Value {
  if mode == 3 {
    let mut count = 0.0
    for v in cells {
      match v {
        Blank => ()
        _ => count += 1.0
      }
    }
    return Value::Num(count)
  }
  let nums = match w3_numeric_cells(cells) {
    Ok(ns) => ns
    Err(e) => return Value::Err(e)
  }
  if mode == 2 {
    return Value::Num(nums.length().to_double())
  }
  if mode == 1 {
    if nums.length() == 0 {
      return Value::Err(XlError::Div0)
    }
    return Value::Num(@value.excel_precision(w3_mean(nums)))
  }
  if mode == 4 || mode == 5 {
    if nums.length() == 0 {
      return Value::Num(0.0)
    }
    let mut best = nums[0]
    for n in nums {
      if (mode == 4 && n > best) || (mode == 5 && n < best) {
        best = n
      }
    }
    return Value::Num(best)
  }
  if mode == 6 {
    if nums.length() == 0 {
      return Value::Num(0.0)
    }
    let mut product = 1.0
    for n in nums {
      product *= n
    }
    return w3_finite(product)
  }
  if mode == 7 || mode == 8 || mode == 10 || mode == 11 {
    let sample = mode == 7 || mode == 10
    let variance = match w3_variance(nums, sample) {
      Ok(v) => v
      Err(e) => return Value::Err(e)
    }
    return w3_finite(
      if mode == 7 || mode == 8 {
        variance.sqrt()
      } else {
        variance
      },
    )
  }
  if mode == 9 {
    let mut sum = 0.0
    for n in nums {
      sum += n
    }
    return w3_finite(sum)
  }
  if nums.length() == 0 {
    return Value::Err(XlError::Num)
  }
  nums.sort()
  if mode == 12 {
    let mid = nums.length() / 2
    if nums.length() % 2 == 1 {
      return Value::Num(nums[mid])
    }
    return Value::Num((nums[mid - 1] + nums[mid]) / 2.0)
  }
  if mode == 13 {
    let mut best = nums[0]
    let mut count = 1
    let mut run = 1
    let mut i = 1
    while i < nums.length() {
      if nums[i] == nums[i - 1] {
        run += 1
      } else {
        run = 1
      }
      if run > count {
        count = run
        best = nums[i]
      }
      i += 1
    }
    if count < 2 {
      return Value::Err(XlError::Num)
    }
    return Value::Num(best)
  }
  if mode == 14 || mode == 15 {
    let rank = k.trunc().to_int()
    if rank < 1 || rank > nums.length() {
      return Value::Err(XlError::Num)
    }
    let index = if mode == 14 { nums.length() - rank } else { rank - 1 }
    return Value::Num(nums[index])
  }
  if mode == 16 || mode == 17 || mode == 18 || mode == 19 {
    let exclusive = mode == 18 || mode == 19
    let percentile = if mode == 17 || mode == 19 { k / 4.0 } else { k }
    if (mode == 17 || mode == 19) && (k < 0.0 || k > 4.0) {
      return Value::Err(XlError::Num)
    }
    if mode == 18 && (k < 0.0 || k > 1.0) {
      return Value::Err(XlError::Num)
    }
    return match w3_percentile_sorted(nums, percentile, exclusive) {
      Ok(v) => Value::Num(v)
      Err(e) => Value::Err(e)
    }
  }
  Value::Err(XlError::Value)
}

///|
fn fn_aggregate(ctx : Ctx, args : Array[Thunk]) -> Value {
  let function = args[0]()
  let option_value = args[1]()
  if first_error([function, option_value]) is Some(e) {
    return Value::Err(e)
  }
  let mode = match w3_int(function) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let option = match w3_int(option_value) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  if (mode < 1 || mode > 19) || option < 0 || option > 7 {
    return Value::Err(XlError::Value)
  }
  let k = if mode >= 14 {
    if args.length() > 3 {
      match w3_real(args[3]()) {
        Ok(d) => d
        Err(e) => return Value::Err(e)
      }
    } else {
      0.0
    }
  } else {
    0.0
  }
  let refs = if mode >= 14 {
    if args.length() < 3 {
      return Value::Err(XlError::Value)
    }
    let saved_mode = ctx.mode
    ctx.mode = Array
    let data = args[2]()
    ctx.mode = saved_mode
    [data]
  } else {
    let values : Array[Value] = []
    let mut index = 2
    while index < args.length() {
      values.push(args[index]())
      index += 1
    }
    values
  }
  if mode >= 14 {
    if refs.length() != 1 {
      return Value::Err(XlError::Value)
    }
  }
  let ignore_errors = option == 2 ||
    option == 3 ||
    option == 5 ||
    option == 6 ||
    option == 7
  let skip_nested = option == 0 || option == 1 || option == 6 || option == 7
  if mode <= 13 {
    for v in refs {
      match v {
        Range(r) => if !r.is_ref { return Value::Err(XlError::Value) }
        _ => ()
      }
    }
  }
  let cells = match w3_aggregate_values(ctx, refs, ignore_errors, skip_nested) {
    Ok(c) => c
    Err(e) => return Value::Err(e)
  }
  let result = w3_aggregate_apply(mode, cells, k)
  result
}

///|
fn fn_subtotal(ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let code = match w3_int(vals[0]) {
    Ok(n) => n
    Err(e) => return Value::Err(e)
  }
  let mode = if code >= 100 { code - 100 } else { code }
  if (code < 1 || code > 11) && (code < 101 || code > 111) {
    return Value::Err(XlError::Value)
  }
  let cells = match w3_aggregate_values(ctx, w3_tail(vals, 1), false, true) {
    Ok(c) => c
    Err(e) => return Value::Err(e)
  }
  w3_aggregate_apply(mode, cells, 0.0)
}

///|
fn fn_sumifs(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  for v in vals {
    if reject_union(v) {
      return Value::Err(XlError::Value)
    }
  }
  let sum_range = as_range(vals[0])
  let criteria_ranges : Array[RangeValue] = []
  let criteria : Array[Criteria] = []
  let mut i = 1
  while i + 1 < vals.length() {
    let r = as_range(vals[i])
    if r.rows != sum_range.rows || r.cols != sum_range.cols {
      return Value::Err(XlError::Value)
    }
    criteria_ranges.push(r)
    criteria.push(parse_criteria(vals[i + 1]))
    i += 2
  }
  let mut total = 0.0
  let mut index = 0
  while index < sum_range.cells.length() {
    let mut matches = true
    let mut j = 0
    while j < criteria_ranges.length() {
      let r = criteria_ranges[j]
      if index >= r.cells.length() ||
        !criteria_match_typed(r.cells[index], criteria[j], false) {
        matches = false
      }
      j += 1
    }
    if matches {
      match sum_range.cells[index] {
        Num(d) => total += d
        Err(e) => return Value::Err(e)
        _ => ()
      }
    }
    index += 1
  }
  w3_finite(total)
}

///|
fn fn_sumsq(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match collect_numbers(vals, true) {
    Err(e) => Value::Err(e)
    Ok(nums) => {
      let mut total = 0.0
      for n in nums {
        total += n * n
      }
      w3_finite(total)
    }
  }
}

///|
fn fn_sumx2my2(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_sum_pair(args, 0)
}

///|
fn fn_sumx2py2(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_sum_pair(args, 1)
}

///|
fn fn_sumxmy2(_ctx : Ctx, args : Array[Thunk]) -> Value {
  w3_sum_pair(args, 2)
}

///|
fn w3_sum_pair(args : Array[Thunk], mode : Int32) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let a = as_range(vals[0])
  let b = as_range(vals[1])
  if a.rows != b.rows || a.cols != b.cols {
    return Value::Err(XlError::NA)
  }
  let mut total = 0.0
  let mut numeric_pairs = 0
  let mut i = 0
  while i < a.cells.length() {
    match (a.cells[i], b.cells[i]) {
      (Err(e), _) => return Value::Err(e)
      (_, Err(e)) => return Value::Err(e)
      (Blank, _) | (_, Blank) => ()
      (Num(x), Num(y)) => {
        numeric_pairs += 1
        total += match mode {
          0 => x * x - y * y
          1 => x * x + y * y
          _ => (x - y) * (x - y)
        }
      }
      _ => ()
    }
    i += 1
  }
  if numeric_pairs == 0 {
    return Value::Err(XlError::Div0)
  }
  w3_finite(total)
}

///|
fn fn_seriessum(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  let x = match w3_real_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let n = match w3_real_arg(vals, 1) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let m = match w3_real_arg(vals, 2) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  if x == 0.0 {
    return Value::Err(XlError::Num)
  }
  let r = as_range(vals[3])
  if r.is_union() {
    return Value::Err(XlError::Value)
  }
  let mut total = 0.0
  let mut i = 0
  while i < r.cells.length() {
    let coefficient = match r.cells[i] {
      Num(d) => d
      Err(e) => return Value::Err(e)
      _ => return Value::Err(XlError::Value)
    }
    let power = x.pow(n + m * i.to_double())
    total += coefficient * power
    if !total.is_finite() {
      return Value::Err(XlError::Num)
    }
    i += 1
  }
  w3_finite(total)
}

///|
fn w3_tail(vals : Array[Value], start : Int32) -> Array[Value] {
  let out : Array[Value] = []
  let mut i = start
  while i < vals.length() {
    out.push(vals[i])
    i += 1
  }
  out
}

///|
fn fn_convert(_ctx : Ctx, args : Array[Thunk]) -> Value {
  let vals = w3_values(args)
  if first_error(vals) is Some(e) {
    return Value::Err(e)
  }
  match w3_scalar(vals[0]) {
    Bool(_) => return Value::Err(XlError::Value)
    _ => ()
  }
  let number = match w3_number_arg(vals, 0) {
    Ok(d) => d
    Err(e) => return Value::Err(e)
  }
  let from = match w3_text_arg(vals, 1) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let to = match w3_text_arg(vals, 2) {
    Ok(s) => s
    Err(e) => return Value::Err(e)
  }
  let source = match w3_convert_factor(from) {
    Some(v) => v
    None => return Value::Err(XlError::NA)
  }
  let target = match w3_convert_factor(to) {
    Some(v) => v
    None => return Value::Err(XlError::NA)
  }
  if source.0 != target.0 {
    return Value::Err(XlError::NA)
  }
  if source.0 == "temperature" {
    let celsius = match from {
      "F" => (number - 32.0) * 5.0 / 9.0
      "K" => number - 273.15
      _ => number
    }
    let out = match to {
      "F" => celsius * 9.0 / 5.0 + 32.0
      "K" => celsius + 273.15
      _ => celsius
    }
    return w3_finite(out)
  }
  w3_finite(number * source.1 / target.1)
}

// Factors are exact Excel engineering definitions where available.  The
// category is part of the key: CONVERT never crosses dimensions.

///|
fn w3_convert_factor(unit : String) -> (String, Double)? {
  match unit {
    "m" => Some(("distance", 1.0))
    "km" => Some(("distance", 1000.0))
    "cm" => Some(("distance", 0.01))
    "mm" => Some(("distance", 0.001))
    "um" => Some(("distance", 0.000001))
    "nm" => Some(("distance", 0.000000001))
    "mi" => Some(("distance", 1609.344))
    "yd" => Some(("distance", 0.9144))
    "ft" => Some(("distance", 0.3048))
    "in" => Some(("distance", 0.0254))
    "Nmi" => Some(("distance", 1852.0))
    "Pica" => Some(("distance", 0.0254 / 72.0))
    "pica" => Some(("distance", 0.0254 / 72.0))
    "survey_ft" => Some(("distance", 1200.0 / 3937.0))
    "kg" => Some(("mass", 1.0))
    "g" => Some(("mass", 0.001))
    "mg" => Some(("mass", 0.000001))
    "lbm" => Some(("mass", 0.45359237))
    "ozm" => Some(("mass", 0.028349523125))
    "stone" => Some(("mass", 6.35029318))
    "ton" => Some(("mass", 907.18474))
    "gr" => Some(("mass", 0.00006479891))
    "u" => Some(("mass", 1.66053886e-27))
    "sec" => Some(("time", 1.0))
    "mn" => Some(("time", 60.0))
    "hr" => Some(("time", 3600.0))
    "day" => Some(("time", 86400.0))
    "yr" => Some(("time", 31557600.0))
    "Pa" => Some(("pressure", 1.0))
    "atm" => Some(("pressure", 101325.0))
    "mmHg" => Some(("pressure", 133.322))
    "psi" => Some(("pressure", 6894.757293168361))
    "Torr" => Some(("pressure", 133.32236842105263))
    "N" => Some(("force", 1.0))
    "dyn" => Some(("force", 0.00001))
    "lbf" => Some(("force", 4.4482216152605))
    "J" => Some(("energy", 1.0))
    "cal" => Some(("energy", 4.1868))
    "eV" => Some(("energy", 1.602176634e-19))
    "BTU" => Some(("energy", 1055.05585262))
    "kWh" => Some(("energy", 3600000.0))
    "W" => Some(("power", 1.0))
    "HP" => Some(("power", 745.6998715822702))
    "l" => Some(("volume", 0.001))
    "L" => Some(("volume", 0.001))
    "gal" => Some(("volume", 0.003785411784))
    "qt" => Some(("volume", 0.000946352946))
    "pt" => Some(("volume", 0.000473176473))
    "cup" => Some(("volume", 0.0002365882365))
    "oz" => Some(("volume", 0.0000295735295625))
    "tbs" => Some(("volume", 0.00001478676478125))
    "tsp" => Some(("volume", 0.00000492892159375))
    "m2" => Some(("area", 1.0))
    "ft2" => Some(("area", 0.09290304))
    "in2" => Some(("area", 0.00064516))
    "yd2" => Some(("area", 0.83612736))
    "mi2" => Some(("area", 2589988.110336))
    "ha" => Some(("area", 10000.0))
    "m/s" => Some(("speed", 1.0))
    "km/h" => Some(("speed", 1.0 / 3.6))
    "mph" => Some(("speed", 0.44704))
    "kn" => Some(("speed", 1852.0 / 3600.0))
    "bit" => Some(("information", 1.0))
    "byte" => Some(("information", 8.0))
    "T" => Some(("magnetic", 1.0))
    "ga" => Some(("magnetic", 0.0001))
    "C" => Some(("temperature", 1.0))
    "F" => Some(("temperature", 1.0))
    "K" => Some(("temperature", 1.0))
    _ => None
  }
}
